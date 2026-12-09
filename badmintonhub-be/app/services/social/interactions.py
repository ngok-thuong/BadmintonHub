"""ReactionService (UC-09-03) and CommentService (UC-09-04)."""

import uuid
from datetime import datetime

from redis.asyncio import Redis
from sqlalchemy import and_, delete, false, func, literal_column, or_, select, true, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.sql.elements import ColumnElement

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import PageParams, decode_cursor, encode_cursor
from app.core.redis import Limit, RateLimiter
from app.models import Comment, PlayerProfile, Post, Reaction
from app.models.enums import REACTION_KINDS
from app.schemas.feed import (
    CommentCreate,
    CommentOut,
    CommentPage,
    ReactionIn,
    ReactionState,
    ReactorOut,
    ReactorPage,
)
from app.services.rbac.audit import AuditActor, AuditService
from app.services.social import moderation
from app.services.social.posts import PostService, mentioned_ids, post_not_found, rate_limited
from app.services.social.views import Viewer, blocked_ids

COMMENT_MAX = 500  # BR-09-18
FIRST_REPLIES = 2  # UC-09-04 step 1


def comment_not_found() -> AppError:
    return AppError(404, "COMMENT_NOT_FOUND", "Không tìm thấy bình luận.")


async def _limit(redis: Redis | None, key: str, n: int, window_s: int, what: str) -> None:
    if redis is None:
        return
    res = await RateLimiter(redis).consume(Limit(key, n, window_s))
    if not res.allowed:
        raise rate_limited(what)


class ReactionService:
    def __init__(self, db: AsyncSession, redis: Redis | None = None) -> None:
        self.db = db
        self.redis = redis
        self.posts = PostService(db)

    async def _target(
        self, target_type: str, target_id: uuid.UUID, user_id: uuid.UUID
    ) -> tuple[Post, Comment | None]:
        if target_type == "comment":
            c = await self.db.get(Comment, target_id)
            if c is None or c.deleted_at is not None or c.status != "published":
                raise comment_not_found()
            post_id = c.post_id
        else:
            c, post_id = None, target_id
        p, ctx = await self.posts.visible(post_id, user_id)
        if p.status != "published":
            raise post_not_found()
        ctx.require("feed.react")  # A5: outsiders only read public posts
        return p, c

    async def _state(
        self, target_type: str, target_id: uuid.UUID, user_id: uuid.UUID
    ) -> ReactionState:
        counts = (await self.posts.views.reaction_counts(target_type, [target_id]))[target_id]
        mine = (await self.posts.views.my_reactions(user_id, target_type, [target_id])).get(
            target_id
        )
        return ReactionState(
            target_type=target_type,
            target_id=target_id,
            my_reaction=mine,
            reaction_count=sum(counts.values()),
            reactions=counts,
        )

    async def _bump(self, target_type: str, target_id: uuid.UUID, delta: int) -> None:
        model = Post if target_type == "post" else Comment
        await self.db.execute(
            update(model)
            .where(model.id == target_id)
            .values(reaction_count=func.greatest(model.reaction_count + delta, 0))
        )

    async def put(self, user_id: uuid.UUID, body: ReactionIn) -> ReactionState:
        if body.kind not in REACTION_KINDS:
            raise AppError(
                422,
                "REACTION_KIND_INVALID",
                "Cảm xúc không hợp lệ.",
                {"allowed": list(REACTION_KINDS)},
            )
        p, _c = await self._target(body.target_type, body.target_id, user_id)
        await _limit(self.redis, f"feed:react:{user_id}", 30, 60, "thả cảm xúc")
        # EC-04: upsert on the PK; xmax = 0 tells a fresh insert from an update
        inserted = await self.db.scalar(
            insert(Reaction)
            .values(
                user_id=user_id,
                target_type=body.target_type,
                target_id=body.target_id,
                kind=body.kind,
                created_at=utcnow(),
            )
            .on_conflict_do_update(
                index_elements=["user_id", "target_type", "target_id"],
                set_={"kind": body.kind},
            )
            .returning(literal_column("(xmax = 0)"))
        )
        if inserted:
            await self._bump(body.target_type, body.target_id, 1)
            if body.target_type == "post" and p.author_id != user_id:
                publish(
                    self.db,
                    "post.reacted",
                    "post",
                    p.id,
                    {
                        "club_id": str(p.club_id),
                        "author_id": str(p.author_id),
                        "by": str(user_id),
                        "kind": body.kind,
                    },
                )
        await self.db.flush()
        return await self._state(body.target_type, body.target_id, user_id)

    async def remove(
        self, user_id: uuid.UUID, target_type: str, target_id: uuid.UUID
    ) -> ReactionState:
        gone = await self.db.scalar(
            delete(Reaction)
            .where(
                Reaction.user_id == user_id,
                Reaction.target_type == target_type,
                Reaction.target_id == target_id,
            )
            .returning(Reaction.kind)
        )
        if gone:
            await self._bump(target_type, target_id, -1)
        await self.db.flush()
        return await self._state(target_type, target_id, user_id)

    async def reactors(
        self, post_id: uuid.UUID, user_id: uuid.UUID, kind: str | None, page: PageParams
    ) -> ReactorPage:
        p, ctx = await self.posts.visible(post_id, user_id)
        blocked = await blocked_ids(self.db, user_id)
        q = select(Reaction).where(Reaction.target_type == "post", Reaction.target_id == p.id)
        if kind:
            q = q.where(Reaction.kind == kind)
        if blocked:
            q = q.where(Reaction.user_id.notin_(blocked))
        if page.cursor:
            k, i = decode_cursor(page.cursor)
            at, uid = datetime.fromisoformat(k), uuid.UUID(i)
            q = q.where(
                or_(
                    Reaction.created_at < at,
                    and_(Reaction.created_at == at, Reaction.user_id < uid),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(Reaction.created_at.desc(), Reaction.user_id.desc()).limit(
                        page.limit + 1
                    )
                )
            ).all()
        )
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].user_id)
        authors, roles = await self.posts.views.authors([r.user_id for r in rows], [p.club_id])
        counts = (await self.posts.views.reaction_counts("post", [p.id]))[p.id]
        return ReactorPage(
            items=[
                ReactorOut(
                    user=self.posts.views.with_role(authors[r.user_id], p.club_id, roles),
                    kind=r.kind,
                    created_at=r.created_at,
                )
                for r in rows
            ],
            counts=counts,
            total=sum(counts.values()),
            next_cursor=nxt,
        )


class CommentService:
    def __init__(self, db: AsyncSession, redis: Redis | None = None) -> None:
        self.db = db
        self.redis = redis
        self.posts = PostService(db)

    def _shown(
        self, user_id: uuid.UUID, moderator: bool, blocked: set[uuid.UUID]
    ) -> list[ColumnElement[bool]]:
        conds: list[ColumnElement[bool]] = [
            # A3: a deleted comment with replies leaves "Bình luận đã bị xoá"
            or_(Comment.deleted_at.is_(None), Comment.reply_count > 0),
            or_(
                Comment.status == "published",
                Comment.author_id == user_id,
                true() if moderator else false(),
            ),
        ]
        if blocked:
            conds.append(Comment.author_id.notin_(blocked))  # BR-09-04
        return conds

    async def page(
        self, post_id: uuid.UUID, user_id: uuid.UUID, sort: str, page: PageParams
    ) -> CommentPage:
        p, ctx = await self.posts.visible(post_id, user_id)
        blocked = await blocked_ids(self.db, user_id)
        conds = self._shown(user_id, ctx.can("feed.moderate"), blocked)
        offset = 0
        if page.cursor:
            try:
                k, _ = decode_cursor(page.cursor)
                offset = max(0, int(k))
            except (AppError, ValueError):
                raise AppError(400, "INVALID_CURSOR", "Cursor không hợp lệ.") from None
        q = select(Comment).where(Comment.post_id == p.id, Comment.parent_id.is_(None), *conds)
        if sort == "new":
            q = q.order_by(Comment.created_at.desc(), Comment.id.desc())
        else:  # "Nổi bật": reactions, replies, then recency
            q = q.order_by(
                (Comment.reaction_count + 2 * Comment.reply_count).desc(),
                Comment.created_at.desc(),
                Comment.id.desc(),
            )
        roots = list((await self.db.scalars(q.offset(offset).limit(page.limit + 1))).all())
        nxt = None
        if len(roots) > page.limit:
            roots = roots[: page.limit]
            nxt = encode_cursor(offset + page.limit, "o")
        replies: dict[uuid.UUID, list[Comment]] = {}
        if roots:
            ranked = (
                select(
                    Comment.id,
                    func.row_number()
                    .over(partition_by=Comment.parent_id, order_by=(Comment.created_at, Comment.id))
                    .label("rn"),
                )
                .where(Comment.parent_id.in_([r.id for r in roots]), *conds)
                .subquery()
            )
            rows = await self.db.scalars(
                select(Comment)
                .join(ranked, ranked.c.id == Comment.id)
                .where(ranked.c.rn <= FIRST_REPLIES)
                .order_by(Comment.created_at, Comment.id)
            )
            for r in rows:
                assert r.parent_id is not None
                replies.setdefault(r.parent_id, []).append(r)
        viewer = Viewer(user_id, {p.club_id: ctx})
        items = await self.posts.views.comments(roots, p, viewer, replies)
        return CommentPage(items=items, next_cursor=nxt, total=p.comment_count)

    async def replies(
        self, comment_id: uuid.UUID, user_id: uuid.UUID, page: PageParams
    ) -> CommentPage:
        root = await self.db.get(Comment, comment_id)
        if root is None or root.parent_id is not None:
            raise comment_not_found()
        p, ctx = await self.posts.visible(root.post_id, user_id)
        blocked = await blocked_ids(self.db, user_id)
        q = select(Comment).where(
            Comment.parent_id == root.id, *self._shown(user_id, ctx.can("feed.moderate"), blocked)
        )
        if page.cursor:
            k, i = decode_cursor(page.cursor)
            at, cid = datetime.fromisoformat(k), uuid.UUID(i)
            q = q.where(
                or_(Comment.created_at > at, and_(Comment.created_at == at, Comment.id > cid))
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(Comment.created_at, Comment.id).limit(page.limit + 1)
                )
            ).all()
        )
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
        viewer = Viewer(user_id, {p.club_id: ctx})
        items = await self.posts.views.comments(rows, p, viewer)
        return CommentPage(items=items, next_cursor=nxt, total=root.reply_count)

    @staticmethod
    def _body(raw: str) -> str:
        text = raw.strip()
        if not text or len(text) > COMMENT_MAX:
            raise AppError(
                422,
                "COMMENT_BODY_INVALID",
                f"Bình luận cần có nội dung, tối đa {COMMENT_MAX} ký tự.",
                {"max": COMMENT_MAX},
            )
        return text

    async def _name(self, user_id: uuid.UUID) -> str:
        p = await self.db.get(PlayerProfile, user_id)
        return ((p.display_name or p.full_name) if p else None) or "bạn"

    async def create(
        self, post_id: uuid.UUID, user_id: uuid.UUID, body: CommentCreate
    ) -> CommentOut:
        p, ctx = await self.posts.visible(post_id, user_id, lock=True)
        if p.status != "published":
            raise post_not_found()
        ctx.require("feed.comment")
        if not p.allow_comments:
            raise AppError(403, "COMMENTS_DISABLED", "Bài viết này đã tắt bình luận.")
        text = self._body(body.body)
        parent: Comment | None = None
        replied_to: Comment | None = None
        if body.parent_id is not None:
            parent = await self.db.get(Comment, body.parent_id)
            if parent is None or parent.post_id != p.id:
                raise AppError(422, "COMMENT_PARENT_INVALID", "Bình luận gốc không hợp lệ.")
            replied_to = parent
            if parent.parent_id is not None:  # A1 / BR-09-17: never a third level
                name = await self._name(parent.author_id)
                if not text.startswith(f"@{name}"):
                    text = self._body(f"@{name} {text}")
                parent = await self.db.get(Comment, parent.parent_id)
                assert parent is not None
        moderation.ensure_allowed(text, public=p.visibility == "public")
        await _limit(self.redis, f"feed:comment:{user_id}", 20, 60, "bình luận")
        c = Comment(
            post_id=p.id, parent_id=parent.id if parent else None, author_id=user_id, body=text
        )
        self.db.add(c)
        p.comment_count += 1
        if parent is not None:
            await self.db.execute(
                update(Comment)
                .where(Comment.id == parent.id)
                .values(reply_count=Comment.reply_count + 1)
            )
        await self.db.flush()
        names = await self.posts._member_names(p.club_id)
        names.pop(user_id, None)
        publish(
            self.db,
            "comment.created",
            "comment",
            c.id,
            {
                "post_id": str(p.id),
                "club_id": str(p.club_id),
                "post_author_id": str(p.author_id),
                "author_id": str(user_id),
                "parent_author_id": str(replied_to.author_id) if replied_to else None,
                "mentioned": [str(m) for m in mentioned_ids(text, names)],
                "excerpt": text[:80],
            },
        )
        await self.db.refresh(c)
        viewer = Viewer(user_id, {p.club_id: ctx})
        return (await self.posts.views.comments([c], p, viewer))[0]

    async def _own_or_mod(
        self, comment_id: uuid.UUID, user_id: uuid.UUID
    ) -> tuple[Comment, Post, Viewer, bool]:
        c = await self.db.scalar(select(Comment).where(Comment.id == comment_id).with_for_update())
        if c is None or c.deleted_at is not None:
            raise comment_not_found()
        p = await self.posts.load(c.post_id)
        ctx = await self.posts.perms.context(p.club_id, user_id)
        return c, p, Viewer(user_id, {p.club_id: ctx}), ctx.can("feed.moderate")

    async def update(self, comment_id: uuid.UUID, user_id: uuid.UUID, raw: str) -> CommentOut:
        c, p, viewer, _ = await self._own_or_mod(comment_id, user_id)
        if c.author_id != user_id or not viewer.can(p.club_id, "feed.comment"):
            raise AppError(403, "PERMISSION_DENIED", "Chỉ tác giả mới sửa được bình luận.")
        text = self._body(raw)
        moderation.ensure_allowed(text, public=p.visibility == "public")
        c.body, c.edited_at = text, utcnow()
        await self.db.flush()
        return (await self.posts.views.comments([c], p, viewer))[0]

    async def delete(self, comment_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor) -> None:
        c, p, _viewer, moderator = await self._own_or_mod(comment_id, user_id)
        if c.author_id != user_id:
            if not moderator:
                raise AppError(403, "PERMISSION_DENIED", "Bạn không xoá được bình luận này.")
            await AuditService(self.db).record(
                p.club_id, actor, "comment.delete", "comment", c.id, {"post_id": str(p.id)}
            )
        c.deleted_at = utcnow()
        await self.db.execute(
            update(Post)
            .where(Post.id == p.id)
            .values(comment_count=func.greatest(Post.comment_count - 1, 0))
        )
        if c.parent_id is not None:
            await self.db.execute(
                update(Comment)
                .where(Comment.id == c.parent_id)
                .values(reply_count=func.greatest(Comment.reply_count - 1, 0))
            )
        await self.db.flush()

    async def hide(
        self,
        comment_id: uuid.UUID,
        user_id: uuid.UUID,
        reason: str | None,
        actor: AuditActor,
    ) -> CommentOut:
        c, p, viewer, moderator = await self._own_or_mod(comment_id, user_id)
        if not moderator:
            raise AppError(403, "PERMISSION_DENIED", "Bạn không có quyền ẩn bình luận.")
        reason = (reason or "").strip()
        if not reason:
            raise AppError(422, "REASON_REQUIRED", "Hãy chọn lý do ẩn bình luận.")
        await hide_comment(self.db, c, p, reason, user_id, actor)
        return (await self.posts.views.comments([c], p, viewer))[0]


async def hide_comment(
    db: AsyncSession,
    c: Comment,
    p: Post,
    reason: str,
    by: uuid.UUID | None,
    actor: AuditActor,
    *,
    close_reports: bool = True,
) -> None:
    if c.status == "hidden":
        return
    c.status, c.hidden_reason, c.hidden_by = "hidden", reason, by
    if close_reports:
        await PostService(db)._close_reports("comment", c.id, "actioned", by, "hide")
    await AuditService(db).record(
        p.club_id, actor, "comment.hide", "comment", c.id, None, {"reason": reason}
    )
    await db.flush()
