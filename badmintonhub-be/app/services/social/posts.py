"""PostService (MODULES M10): feeds (UC-09-01), create (UC-09-02), edit / delete / hide
(UC-09-06), pin (UC-09-05)."""

import re
import uuid
from datetime import datetime, timedelta

from sqlalchemy import and_, exists, false, func, not_, or_, select, true, update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker
from sqlalchemy.sql.elements import ColumnElement

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import PageParams, decode_cursor, encode_cursor
from app.models import (
    Club,
    ClubMember,
    Match,
    MatchParticipant,
    PlayerProfile,
    Post,
    PostMedia,
    PostTag,
    Report,
    Session,
    Venue,
)
from app.schemas.feed import FeedPage, HideIn, PinIn, PostCreate, PostOut, PostUpdate
from app.services.media.validate import MAX_IMAGES
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService
from app.services.social import moderation
from app.services.social.views import FeedViews, Viewer, blocked_ids

BODY_MAX = 1000  # BR-09-06
MAX_TAGS = 10  # BR-09-13
MAX_PINNED = 3  # BR-09-19
POSTS_PER_HOUR = 10  # BR-09-21
NOTIFY_PER_DAY = 3  # BR-09-14
FeedType = str  # all | moment | announcement | find_partner | qa


def post_not_found() -> AppError:
    return AppError(404, "POST_NOT_FOUND", "Không tìm thấy bài viết.")


def feed_forbidden() -> AppError:
    return AppError(403, "FEED_FORBIDDEN", "Bạn cần là thành viên CLB để xem bảng tin này.")


def rate_limited(what: str) -> AppError:
    return AppError(429, "RATE_LIMITED", f"Bạn {what} quá nhiều. Vui lòng thử lại sau.")


def _cursor(cursor: str | None) -> tuple[datetime, uuid.UUID] | None:
    if not cursor:
        return None
    try:
        k, i = decode_cursor(cursor)
        return datetime.fromisoformat(k), uuid.UUID(i)
    except (AppError, ValueError):
        raise AppError(400, "INVALID_CURSOR", "Cursor không hợp lệ.") from None


def mentioned_ids(body: str | None, names: dict[uuid.UUID, str | list[str]]) -> list[uuid.UUID]:
    """``@Tên`` of club members found in the text (display or full name, longest first)."""
    if not body:
        return []
    pairs = [
        (uid, n) for uid, ns in names.items() for n in ([ns] if isinstance(ns, str) else ns) if n
    ]
    found: list[uuid.UUID] = []
    text = body
    for uid, name in sorted(pairs, key=lambda kv: -len(kv[1])):
        rx = re.compile(r"@" + re.escape(name) + r"(?![\wÀ-ỹ])", re.I)
        if rx.search(text):
            if uid not in found:
                found.append(uid)
            text = rx.sub("", text)
    return found


class PostService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.views = FeedViews(db)

    # ------------------------------------------------------------- visibility
    async def viewer(self, user_id: uuid.UUID, club_ids: set[uuid.UUID]) -> Viewer:
        v = Viewer(user_id)
        for cid in club_ids:
            try:
                v.contexts[cid] = await self.perms.context(cid, user_id)
            except AppError:
                continue
        return v

    def _visible_to(
        self, user_id: uuid.UUID, moderator: bool, blocked: set[uuid.UUID]
    ) -> list[ColumnElement[bool]]:
        not_ready = exists().where(PostMedia.post_id == Post.id, PostMedia.status != "ready")
        own = Post.author_id == user_id
        conds: list[ColumnElement[bool]] = [
            Post.status != "deleted",
            or_(
                Post.status == "published",
                own,
                and_(true() if moderator else false(), Post.status == "hidden"),
            ),
            or_(own, not_(not_ready)),  # BR-09-12
        ]
        if blocked:
            conds.append(Post.author_id.notin_(blocked))  # BR-09-04
        return conds

    async def load(self, post_id: uuid.UUID, *, lock: bool = False) -> Post:
        q = select(Post).where(Post.id == post_id)
        if lock:
            q = q.with_for_update()
        p = await self.db.scalar(q)
        if p is None or p.status == "deleted":
            raise post_not_found()
        return p

    async def visible(
        self, post_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> tuple[Post, MemberContext]:
        """The post if ``user_id`` may see it (404 / 403 otherwise) + their club context."""
        p = await self.load(post_id, lock=lock)
        ctx = await self.perms.context(p.club_id, user_id)
        member = ctx.is_member and ctx.can("feed.view")
        if p.visibility != "public" and not member:
            raise feed_forbidden()
        own = p.author_id == user_id
        if p.status == "hidden" and not (own or ctx.can("feed.moderate")):
            raise post_not_found()
        if not own:
            if p.author_id in await blocked_ids(self.db, user_id):
                raise post_not_found()
            pending = await self.db.scalar(
                select(func.count())
                .select_from(PostMedia)
                .where(PostMedia.post_id == p.id, PostMedia.status != "ready")
            )
            if pending:
                raise post_not_found()
        return p, ctx

    # ------------------------------------------------------------------ feeds
    async def club_feed(
        self, club_id: uuid.UUID, user_id: uuid.UUID, type_: FeedType, page: PageParams
    ) -> FeedPage:
        ctx = await self.perms.context(club_id, user_id)
        if not (ctx.is_member and ctx.can("feed.view")):
            raise feed_forbidden()
        cur = _cursor(page.cursor)
        blocked = await blocked_ids(self.db, user_id)
        conds = [
            Post.club_id == club_id,
            *self._visible_to(user_id, ctx.can("feed.moderate"), blocked),
        ]
        if type_ != "all":
            conds.append(Post.type == type_)
        pinned: list[Post] = []
        if cur is None:
            pinned = list(
                (
                    await self.db.scalars(
                        select(Post)
                        .where(*conds, Post.pinned.is_(True), Post.status == "published")
                        .order_by(Post.pinned_at.desc())
                        .limit(MAX_PINNED)
                    )
                ).all()
            )
        q = select(Post).where(
            *conds, not_(and_(Post.pinned.is_(True), Post.status == "published"))
        )
        if cur is not None:
            q = q.where(
                or_(Post.created_at < cur[0], and_(Post.created_at == cur[0], Post.id < cur[1]))
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(Post.created_at.desc(), Post.id.desc()).limit(page.limit + 1)
                )
            ).all()
        )
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
        viewer = Viewer(user_id, {club_id: ctx})
        return FeedPage(items=await self.views.posts(pinned + rows, viewer), next_cursor=nxt)

    async def public_feed(
        self, user_id: uuid.UUID, club_id: uuid.UUID | None, page: PageParams
    ) -> FeedPage:
        cur = _cursor(page.cursor)
        blocked = await blocked_ids(self.db, user_id)
        q = (
            select(Post)
            .join(Club, Club.id == Post.club_id)
            .where(
                Post.visibility == "public",
                Post.status == "published",
                Club.deleted_at.is_(None),
                not_(exists().where(PostMedia.post_id == Post.id, PostMedia.status != "ready")),
            )
        )
        if blocked:
            q = q.where(Post.author_id.notin_(blocked))
        if club_id is not None:
            q = q.where(Post.club_id == club_id)
        if cur is not None:
            q = q.where(
                or_(Post.created_at < cur[0], and_(Post.created_at == cur[0], Post.id < cur[1]))
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(Post.created_at.desc(), Post.id.desc()).limit(page.limit + 1)
                )
            ).all()
        )
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
        viewer = await self.viewer(user_id, {p.club_id for p in rows})
        return FeedPage(items=await self.views.posts(rows, viewer), next_cursor=nxt)

    async def get(self, post_id: uuid.UUID, user_id: uuid.UUID) -> PostOut:
        p, ctx = await self.visible(post_id, user_id)
        return (await self.views.posts([p], Viewer(user_id, {p.club_id: ctx})))[0]

    async def out(self, p: Post, user_id: uuid.UUID) -> PostOut:
        ctx = await self.perms.context(p.club_id, user_id)
        return (await self.views.posts([p], Viewer(user_id, {p.club_id: ctx})))[0]

    # ----------------------------------------------------------------- create
    async def _member_names(self, club_id: uuid.UUID) -> dict[uuid.UUID, str | list[str]]:
        """Active members → [display name, full name] (mention matching, tag checks)."""
        rows = await self.db.execute(
            select(ClubMember.user_id, PlayerProfile.display_name, PlayerProfile.full_name)
            .join(PlayerProfile, PlayerProfile.user_id == ClubMember.user_id)
            .where(ClubMember.club_id == club_id, ClubMember.status == "active")
        )
        return {u: [n for n in (d, f) if n] for u, d, f in rows.all()}

    async def _check_tags(
        self, club_id: uuid.UUID, author_id: uuid.UUID, ids: list[uuid.UUID]
    ) -> list[uuid.UUID]:
        tags = list(dict.fromkeys(i for i in ids if i != author_id))
        if not tags:
            return []
        members = await self._member_names(club_id)
        blocked = await blocked_ids(self.db, author_id)
        bad = [t for t in tags if t not in members or t in blocked]
        if len(tags) > MAX_TAGS or bad:
            raise AppError(
                422,
                "TAG_INVALID",
                f"Chỉ gắn được tối đa {MAX_TAGS} thành viên cùng CLB.",
                {"user_ids": [str(b) for b in bad]},
            )
        return tags

    async def _check_match(self, match_id: uuid.UUID, author_id: uuid.UUID) -> None:
        m = await self.db.get(Match, match_id)
        played = await self.db.scalar(
            select(func.count())
            .select_from(MatchParticipant)
            .where(MatchParticipant.match_id == match_id, MatchParticipant.user_id == author_id)
        )
        if m is None or m.status != "confirmed" or not played:
            raise AppError(
                422,
                "MATCH_TAG_FORBIDDEN",
                "Chỉ gắn được trận đã xác nhận mà bạn tham gia.",
            )

    async def _attach_media(
        self, p: Post, author_id: uuid.UUID, media_ids: list[uuid.UUID]
    ) -> None:
        ids = list(dict.fromkeys(media_ids))
        if len(ids) > MAX_IMAGES:
            raise AppError(422, "MEDIA_TOO_MANY", f"Tối đa {MAX_IMAGES} ảnh mỗi bài.")
        if not ids:
            return
        rows = {
            m.id: m
            for m in await self.db.scalars(
                select(PostMedia).where(PostMedia.id.in_(ids)).with_for_update()
            )
        }
        media = [rows.get(i) for i in ids]
        if any(
            m is None
            or m.uploader_id != author_id
            or m.purpose != "post"
            or m.post_id is not None
            or (m.club_id is not None and m.club_id != p.club_id)
            for m in media
        ):
            raise AppError(422, "MEDIA_INVALID", "Tệp media không hợp lệ.")
        ok = [m for m in media if m is not None]
        kinds = {m.kind for m in ok}
        if len(kinds) > 1:
            raise AppError(422, "MEDIA_MIXED_NOT_ALLOWED", "Mỗi bài chỉ gồm ảnh hoặc một video.")
        if "video" in kinds and len(ok) > 1:
            raise AppError(422, "MEDIA_TOO_MANY", "Mỗi bài chỉ có một video.")
        if any(m.status == "uploading" for m in ok):  # EC-02
            raise AppError(409, "MEDIA_NOT_READY", "Tệp chưa tải lên xong.")
        if any(m.status == "failed" for m in ok):
            raise AppError(422, "MEDIA_FAILED", "Có tệp xử lý không thành công, hãy bỏ tệp đó.")
        for i, m in enumerate(ok):
            m.post_id, m.sort_order, m.club_id = p.id, i, p.club_id

    async def _rate(self, author_id: uuid.UUID) -> None:
        n = await self.db.scalar(
            select(func.count())
            .select_from(Post)
            .where(Post.author_id == author_id, Post.created_at > utcnow() - timedelta(hours=1))
        )
        if (n or 0) >= POSTS_PER_HOUR:
            raise rate_limited("đăng bài")

    async def create(self, club_id: uuid.UUID, author_id: uuid.UUID, body: PostCreate) -> PostOut:
        ctx = (await self.perms.context(club_id, author_id)).require("feed.post")
        if body.type == "announcement" and not ctx.can("feed.announce"):
            raise AppError(
                403,
                "POST_TYPE_FORBIDDEN",
                "Chỉ Chủ nhiệm và Ban chuyên môn đăng được bài thông báo.",
            )
        text = (body.body or "").strip() or None
        if text and len(text) > BODY_MAX:
            raise AppError(
                422, "POST_BODY_TOO_LONG", f"Nội dung tối đa {BODY_MAX} ký tự.", {"max": BODY_MAX}
            )
        if not text and not body.media_ids:
            raise AppError(422, "POST_EMPTY", "Bài viết cần có nội dung hoặc ảnh / video.")
        if len(set(body.media_ids)) > MAX_IMAGES:
            raise AppError(422, "MEDIA_TOO_MANY", f"Tối đa {MAX_IMAGES} ảnh mỗi bài.")
        await self._rate(author_id)
        verdict = moderation.ensure_allowed(text, public=body.visibility == "public")
        tags = await self._check_tags(club_id, author_id, body.tagged_user_ids)
        if body.match_id:
            await self._check_match(body.match_id, author_id)
        if body.venue_id and await self.db.get(Venue, body.venue_id) is None:
            raise AppError(422, "VENUE_INVALID", "Không tìm thấy sân.")
        if body.session_id:
            s = await self.db.get(Session, body.session_id)
            if s is None or s.club_id != club_id:
                raise AppError(422, "SESSION_INVALID", "Buổi không thuộc CLB này.")
        notify = body.notify_members and body.type == "announcement"
        if notify:
            since = utcnow() - timedelta(days=1)
            n = await self.db.scalar(
                select(func.count())
                .select_from(Post)
                .where(
                    Post.club_id == club_id,
                    Post.notify_members.is_(True),
                    Post.created_at > since,
                )
            )
            if (n or 0) >= NOTIFY_PER_DAY:
                raise rate_limited("gửi thông báo cho thành viên")
        p = Post(
            club_id=club_id,
            author_id=author_id,
            type=body.type,
            body=text,
            status="published",
            visibility=body.visibility,
            allow_comments=body.allow_comments,
            notify_members=notify,
            match_id=body.match_id,
            venue_id=body.venue_id,
            session_id=body.session_id,
        )
        self.db.add(p)
        await self.db.flush()
        await self._attach_media(p, author_id, body.media_ids)
        for t in tags:
            self.db.add(PostTag(post_id=p.id, user_id=t))
        names = await self._member_names(club_id)
        names.pop(author_id, None)
        mentions = [m for m in mentioned_ids(text, names) if m not in tags]
        if verdict.review:
            self.db.add(
                Report(
                    reporter_id=None,
                    club_id=club_id,
                    target_type="post",
                    target_id=p.id,
                    reason="auto",
                    note=", ".join(verdict.labels),
                    moderation_score=verdict.score,
                )
            )
        publish(
            self.db,
            "post.created",
            "post",
            p.id,
            {
                "club_id": str(club_id),
                "author_id": str(author_id),
                "type": p.type,
                "tagged": [str(t) for t in tags],
                "mentioned": [str(m) for m in mentions],
                "notify_members": notify,
                "excerpt": (text or "")[:80],
            },
        )
        await self.db.flush()
        return await self.out(p, author_id)

    # ------------------------------------------------------------ edit / delete
    async def update(self, post_id: uuid.UUID, user_id: uuid.UUID, body: PostUpdate) -> PostOut:
        p = await self.load(post_id, lock=True)
        ctx = await self.perms.context(p.club_id, user_id)
        if p.author_id != user_id or not ctx.is_member:  # A5: left the club → no edits
            raise AppError(403, "PERMISSION_DENIED", "Chỉ tác giả mới sửa được bài này.")
        fields = body.model_fields_set
        visibility = body.visibility if "visibility" in fields and body.visibility else p.visibility
        if "body" in fields:
            text = (body.body or "").strip() or None
            if text and len(text) > BODY_MAX:
                raise AppError(422, "POST_BODY_TOO_LONG", f"Nội dung tối đa {BODY_MAX} ký tự.")
            has_media = await self.db.scalar(
                select(func.count()).select_from(PostMedia).where(PostMedia.post_id == p.id)
            )
            if not text and not has_media:
                raise AppError(422, "POST_EMPTY", "Bài viết cần có nội dung hoặc ảnh / video.")
            moderation.ensure_allowed(text, public=visibility == "public")
            p.body = text
        elif "visibility" in fields:
            moderation.ensure_allowed(p.body, public=visibility == "public")
        if "tagged_user_ids" in fields and body.tagged_user_ids is not None:
            tags = await self._check_tags(p.club_id, user_id, body.tagged_user_ids)
            old = set(await self.db.scalars(select(PostTag.user_id).where(PostTag.post_id == p.id)))
            for t in old - set(tags):
                await self.db.delete(await self.db.get(PostTag, (p.id, t)))
            for t in [t for t in tags if t not in old]:
                self.db.add(PostTag(post_id=p.id, user_id=t))
        if "venue_id" in fields:
            if body.venue_id and await self.db.get(Venue, body.venue_id) is None:
                raise AppError(422, "VENUE_INVALID", "Không tìm thấy sân.")
            p.venue_id = body.venue_id
        if "allow_comments" in fields and body.allow_comments is not None:
            p.allow_comments = body.allow_comments
        p.visibility = visibility
        if fields:
            p.edited_at = utcnow()
        await self.db.flush()
        return await self.out(p, user_id)

    async def delete(self, post_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor) -> None:
        p = await self.load(post_id, lock=True)
        if p.author_id != user_id:
            ctx = await self.perms.context(p.club_id, user_id)
            if not ctx.can("feed.moderate"):
                raise AppError(403, "PERMISSION_DENIED", "Bạn không xoá được bài này.")
            await AuditService(self.db).record(
                p.club_id, actor, "post.delete", "post", p.id, {"status": p.status}, None
            )
        p.status, p.deleted_at = "deleted", utcnow()
        p.pinned, p.pinned_at, p.pinned_until = False, None, None
        await self._close_reports("post", p.id, "actioned", user_id, "hide")
        await self.db.flush()

    # ------------------------------------------------------------ hide / pin
    async def _close_reports(
        self,
        target_type: str,
        target_id: uuid.UUID,
        status: str,
        by: uuid.UUID | None,
        resolution: str,
    ) -> None:
        await self.db.execute(
            update(Report)
            .where(
                Report.target_type == target_type,
                Report.target_id == target_id,
                Report.status.in_(("open", "reviewed")),
            )
            .values(status=status, handled_by=by, handled_at=utcnow(), resolution=resolution)
        )

    async def hide(
        self, post_id: uuid.UUID, user_id: uuid.UUID, body: HideIn, actor: AuditActor
    ) -> PostOut:
        p = await self.load(post_id, lock=True)
        (await self.perms.context(p.club_id, user_id)).require("feed.moderate")
        reason = (body.reason_code or "").strip()
        if not reason:
            raise AppError(422, "REASON_REQUIRED", "Hãy chọn lý do ẩn bài.")
        await self.hide_post(p, reason, body.note, user_id, actor)
        return await self.out(p, user_id)

    async def hide_post(
        self,
        p: Post,
        reason: str,
        note: str | None,
        by: uuid.UUID | None,
        actor: AuditActor,
        *,
        auto: bool = False,
    ) -> None:
        if p.status == "hidden":
            return
        before = {"status": p.status, "pinned": p.pinned}
        p.status, p.hidden_reason, p.hidden_note = "hidden", reason, note
        p.hidden_by, p.hidden_at, p.auto_hidden = by, utcnow(), auto
        p.pinned, p.pinned_at, p.pinned_until = False, None, None
        if not auto:
            await self._close_reports("post", p.id, "actioned", by, "hide")
        await AuditService(self.db).record(
            p.club_id,
            actor,
            "post.hide",
            "post",
            p.id,
            before,
            {"status": "hidden", "reason": reason, "auto": auto},
        )
        publish(
            self.db,
            "post.hidden",
            "post",
            p.id,
            {"club_id": str(p.club_id), "author_id": str(p.author_id), "reason": reason},
        )
        await self.db.flush()

    async def unhide(self, post_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor) -> PostOut:
        p = await self.load(post_id, lock=True)
        (await self.perms.context(p.club_id, user_id)).require("feed.moderate")
        await self.unhide_post(p, actor)
        return await self.out(p, user_id)

    async def unhide_post(self, p: Post, actor: AuditActor) -> None:
        if p.status != "hidden":
            return
        p.status = "published"
        p.hidden_reason = p.hidden_note = None
        p.hidden_by, p.hidden_at, p.auto_hidden = None, None, False
        await AuditService(self.db).record(
            p.club_id,
            actor,
            "post.unhide",
            "post",
            p.id,
            {"status": "hidden"},
            {"status": "published"},
        )
        await self.db.flush()

    async def pin(
        self, post_id: uuid.UUID, user_id: uuid.UUID, body: PinIn, actor: AuditActor
    ) -> PostOut:
        p = await self.load(post_id, lock=True)
        (await self.perms.context(p.club_id, user_id)).require("feed.pin")
        if p.status == "hidden":
            raise AppError(409, "POST_HIDDEN", "Bài đang bị ẩn, không ghim được.")
        if body.pinned_until is not None and body.pinned_until <= utcnow():
            raise AppError(422, "PIN_UNTIL_INVALID", "Thời hạn ghim phải ở tương lai.")
        await self.db.execute(
            select(func.pg_advisory_xact_lock(func.hashtext(f"feed-pin:{p.club_id}")))
        )
        if not p.pinned:
            n = await self.db.scalar(
                select(func.count())
                .select_from(Post)
                .where(Post.club_id == p.club_id, Post.pinned.is_(True), Post.status == "published")
            )
            if (n or 0) >= MAX_PINNED:
                oldest = await self.db.scalar(
                    select(Post.id)
                    .where(Post.club_id == p.club_id, Post.pinned.is_(True))
                    .order_by(Post.pinned_at)
                    .limit(1)
                )
                raise AppError(
                    409,
                    "PIN_LIMIT_REACHED",
                    f"CLB đã có {MAX_PINNED} bài ghim. Hãy bỏ ghim bớt một bài.",
                    {"oldest_pinned_id": str(oldest) if oldest else None},
                )
            p.pinned, p.pinned_at, p.pinned_by = True, utcnow(), user_id
            if p.author_id != user_id:
                publish(
                    self.db,
                    "post.pinned",
                    "post",
                    p.id,
                    {"club_id": str(p.club_id), "author_id": str(p.author_id), "by": str(user_id)},
                )
        p.pinned_until = body.pinned_until
        await AuditService(self.db).record(
            p.club_id, actor, "post.pin", "post", p.id, None, {"pinned_until": p.pinned_until}
        )
        await self.db.flush()
        return await self.out(p, user_id)

    async def unpin(self, post_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor) -> PostOut:
        p = await self.load(post_id, lock=True)
        (await self.perms.context(p.club_id, user_id)).require("feed.pin")
        if p.pinned:
            p.pinned, p.pinned_at, p.pinned_until, p.pinned_by = False, None, None, None
            await AuditService(self.db).record(p.club_id, actor, "post.unpin", "post", p.id)
        await self.db.flush()
        return await self.out(p, user_id)


async def expire_pins(sm: async_sessionmaker[AsyncSession]) -> int:
    """UC-09-05 step 4 / KB2: ``pinned_until`` reached → unpinned."""
    async with sm() as db:
        res = await db.execute(
            update(Post)
            .where(
                Post.pinned.is_(True), Post.pinned_until.is_not(None), Post.pinned_until <= utcnow()
            )
            .values(pinned=False, pinned_at=None, pinned_until=None, pinned_by=None)
            .returning(Post.id)
        )
        n = len(res.all())
        await db.commit()
        return n
