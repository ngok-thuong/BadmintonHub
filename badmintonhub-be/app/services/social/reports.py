"""ModerationService side of UC-09-07: reports, auto-hide (BR-09-24), queue and resolution."""

import uuid
from datetime import datetime, timedelta

from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import PageParams, decode_cursor, encode_cursor
from app.models import Comment, Post, PostMedia, Report, User
from app.schemas.feed import ReportIn, ReportOut, ReportPage, ReportTarget, ResolveIn
from app.services.rbac.audit import SYSTEM, AuditActor
from app.services.social.interactions import comment_not_found, hide_comment
from app.services.social.posts import PostService, post_not_found, rate_limited

REPORTS_PER_DAY = 20  # BR-09-21
AUTO_HIDE_REPORTERS = 3  # BR-09-24
SENSITIVE_SCORE = 0.5
OPEN = ("open", "reviewed")


def report_not_found() -> AppError:
    return AppError(404, "REPORT_NOT_FOUND", "Không tìm thấy báo cáo.")


class ReportService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.posts = PostService(db)

    async def _resolve_target(
        self, target_type: str, target_id: uuid.UUID, user_id: uuid.UUID
    ) -> tuple[uuid.UUID | None, uuid.UUID, Post | None, Comment | None]:
        """(club_id, author_id, post, comment) of what is reported; the reporter must see it."""
        if target_type == "user":
            u = await self.db.get(User, target_id)
            if u is None or u.status == "deleted":
                raise AppError(404, "USER_NOT_FOUND", "Không tìm thấy người dùng.")
            return None, u.id, None, None
        if target_type == "comment":
            c = await self.db.get(Comment, target_id)
            if c is None or c.deleted_at is not None:
                raise comment_not_found()
            p, _ = await self.posts.visible(c.post_id, user_id)
            return p.club_id, c.author_id, p, c
        p, _ = await self.posts.visible(target_id, user_id)
        return p.club_id, p.author_id, p, None

    async def create(self, user_id: uuid.UUID, body: ReportIn) -> ReportOut:
        club_id, author_id, post, comment = await self._resolve_target(
            body.target_type, body.target_id, user_id
        )
        if author_id == user_id:
            raise AppError(422, "REPORT_SELF", "Bạn không thể báo cáo nội dung của chính mình.")
        dup = await self.db.scalar(
            select(Report.id).where(
                Report.reporter_id == user_id,
                Report.target_type == body.target_type,
                Report.target_id == body.target_id,
            )
        )
        if dup:
            raise AppError(409, "REPORT_DUPLICATE", "Bạn đã báo cáo nội dung này rồi.")
        n = await self.db.scalar(
            select(func.count())
            .select_from(Report)
            .where(Report.reporter_id == user_id, Report.created_at > utcnow() - timedelta(days=1))
        )
        if (n or 0) >= REPORTS_PER_DAY:
            raise rate_limited("báo cáo")
        r = Report(
            reporter_id=user_id,
            club_id=club_id,
            target_type=body.target_type,
            target_id=body.target_id,
            reason=body.reason,
            note=(body.note or "").strip() or None,
        )
        try:
            async with self.db.begin_nested():
                self.db.add(r)
                await self.db.flush()
        except IntegrityError:
            raise AppError(409, "REPORT_DUPLICATE", "Bạn đã báo cáo nội dung này rồi.") from None
        publish(
            self.db,
            "report.created",
            "report",
            r.id,
            {
                "club_id": str(club_id) if club_id else None,
                "target_type": r.target_type,
                "target_id": str(r.target_id),
                "post_id": str(post.id) if post else None,
            },
        )
        await self._maybe_auto_hide(r, post, comment)
        out = (await self._out([r]))[0]
        # UC-09-07 step 3 / BR-09-25: the reporter learns nothing about other reporters.
        out.target.report_count = 0
        out.suggest_block_user_id = author_id
        return out

    async def _reporters(self, target_type: str, target_id: uuid.UUID) -> int:
        return int(
            await self.db.scalar(
                select(func.count(func.distinct(Report.reporter_id))).where(
                    Report.target_type == target_type,
                    Report.target_id == target_id,
                    Report.reporter_id.is_not(None),
                    Report.status.in_(OPEN),
                )
            )
            or 0
        )

    async def _media_score(self, post_id: uuid.UUID) -> float:
        s = await self.db.scalar(
            select(func.max(PostMedia.moderation_score)).where(PostMedia.post_id == post_id)
        )
        return float(s or 0)

    async def _maybe_auto_hide(self, r: Report, post: Post | None, comment: Comment | None) -> None:
        """BR-09-24: ≥ 3 distinct reporters, or a "sensitive" report on media scored ≥ 0,5."""
        if r.target_type not in ("post", "comment") or post is None:
            return
        many = await self._reporters(r.target_type, r.target_id) >= AUTO_HIDE_REPORTERS
        sensitive = (
            r.reason == "sensitive"
            and r.target_type == "post"
            and await self._media_score(post.id) >= SENSITIVE_SCORE
        )
        if not (many or sensitive):
            return
        if comment is not None:
            await hide_comment(
                self.db, comment, post, "auto_reports", None, SYSTEM, close_reports=False
            )
        elif post.status == "published":
            await self.posts.hide_post(post, "auto_reports", None, None, SYSTEM, auto=True)

    # ------------------------------------------------------------------ queue
    async def _out(self, rows: list[Report]) -> list[ReportOut]:
        post_ids = {r.target_id for r in rows if r.target_type == "post"}
        comment_ids = {r.target_id for r in rows if r.target_type == "comment"}
        posts = (
            {p.id: p for p in await self.db.scalars(select(Post).where(Post.id.in_(post_ids)))}
            if post_ids
            else {}
        )
        comments = (
            {
                c.id: c
                for c in await self.db.scalars(select(Comment).where(Comment.id.in_(comment_ids)))
            }
            if comment_ids
            else {}
        )
        people: set[uuid.UUID] = {p.author_id for p in posts.values()}
        people |= {c.author_id for c in comments.values()}
        people |= {r.target_id for r in rows if r.target_type == "user"}
        authors, _ = await self.posts.views.authors(people)
        counts = (
            dict(
                (
                    await self.db.execute(
                        select(Report.target_id, func.count(func.distinct(Report.reporter_id)))
                        .where(Report.target_id.in_({r.target_id for r in rows}))
                        .group_by(Report.target_id)
                    )
                ).all()
            )
            if rows
            else {}
        )
        out = []
        for r in rows:
            t = ReportTarget(
                type=r.target_type, id=r.target_id, report_count=int(counts.get(r.target_id, 0))
            )
            if r.target_type == "post" and (p := posts.get(r.target_id)):
                t.post_id, t.author = p.id, authors.get(p.author_id)
                t.excerpt = (p.body or "")[:160] or None
                t.status, t.auto_hidden = p.status, p.auto_hidden
            elif r.target_type == "comment" and (c := comments.get(r.target_id)):
                t.post_id, t.author = c.post_id, authors.get(c.author_id)
                t.excerpt = c.body[:160]
                t.status = "deleted" if c.deleted_at else c.status
                t.auto_hidden = c.hidden_reason == "auto_reports"
            elif r.target_type == "user":
                t.author = authors.get(r.target_id)
            out.append(
                ReportOut(
                    id=r.id,
                    club_id=r.club_id,
                    target=t,
                    reason=r.reason,
                    note=r.note,
                    status=r.status,
                    resolution=r.resolution,
                    created_at=r.created_at,
                    handled_at=r.handled_at,
                )
            )
        return out

    async def queue(
        self, club_id: uuid.UUID, user_id: uuid.UUID, status: str, page: PageParams
    ) -> ReportPage:
        (await self.posts.perms.context(club_id, user_id)).require("feed.moderate")
        q = select(Report).where(Report.club_id == club_id)
        if status == "open":
            q = q.where(Report.status.in_(OPEN))
        elif status != "all":
            q = q.where(Report.status == status)
        if page.cursor:
            k, i = decode_cursor(page.cursor)
            at, rid = datetime.fromisoformat(k), uuid.UUID(i)
            q = q.where(or_(Report.created_at < at, and_(Report.created_at == at, Report.id < rid)))
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(Report.created_at.desc(), Report.id.desc()).limit(page.limit + 1)
                )
            ).all()
        )
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
        return ReportPage(items=await self._out(rows), next_cursor=nxt)

    async def resolve(
        self, report_id: uuid.UUID, user_id: uuid.UUID, body: ResolveIn, actor: AuditActor
    ) -> ReportOut:
        r = await self.db.scalar(select(Report).where(Report.id == report_id).with_for_update())
        if r is None or r.club_id is None:
            raise report_not_found()
        (await self.posts.perms.context(r.club_id, user_id)).require("feed.moderate")
        if r.status not in OPEN:
            raise AppError(409, "REPORT_ALREADY_RESOLVED", "Báo cáo này đã được xử lý.")
        post: Post | None = None
        comment: Comment | None = None
        if r.target_type == "post":
            post = await self.db.get(Post, r.target_id)
        elif r.target_type == "comment":
            comment = await self.db.get(Comment, r.target_id)
            post = await self.db.get(Post, comment.post_id) if comment else None
        if body.action == "hide":
            reason = r.reason if r.reason != "auto" else "other"
            if comment is not None and post is not None:
                await hide_comment(self.db, comment, post, reason, user_id, actor)
            elif post is not None:
                if post.status == "deleted":
                    raise post_not_found()
                if post.status == "hidden":  # auto-hidden: confirm it
                    post.auto_hidden, post.hidden_by, post.hidden_reason = False, user_id, reason
                    await self.posts._close_reports("post", post.id, "actioned", user_id, "hide")
                else:
                    await self.posts.hide_post(post, reason, body.note, user_id, actor)
            status, resolution = "actioned", "hide"
        else:
            # "Giữ nguyên": everything open on that target is dismissed, auto-hides undone
            if (
                post is not None
                and comment is None
                and post.status == "hidden"
                and post.auto_hidden
            ):
                await self.posts.unhide_post(post, actor)
            if (
                comment is not None
                and comment.status == "hidden"
                and comment.hidden_reason == "auto_reports"
            ):
                comment.status, comment.hidden_reason = "published", None
            status, resolution = "dismissed", "dismiss"
        await self.db.execute(
            update(Report)
            .where(
                Report.target_type == r.target_type,
                Report.target_id == r.target_id,
                Report.status.in_(OPEN),
            )
            .values(status=status, resolution=resolution, handled_by=user_id, handled_at=utcnow())
        )
        await self.db.flush()
        await self.db.refresh(r)
        return (await self._out([r]))[0]
