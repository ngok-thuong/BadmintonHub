"""Venue reviews (F07 UC-07-06, BR-07-18/19) and bookmarks (D-07-05)."""

import uuid
from collections import Counter
from datetime import datetime, timedelta

from sqlalchemy import and_, delete, func, or_, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import PageParams, decode_cursor, encode_cursor
from app.models import (
    PlayerProfile,
    Session,
    SessionRegistration,
    Venue,
    VenueBookmark,
    VenueReview,
)
from app.schemas.booking import (
    ReviewAuthor,
    ReviewIn,
    ReviewOut,
    ReviewPage,
    ReviewSavedOut,
    ReviewSummary,
    TagCount,
)
from app.services.rating.service import RatingService, tier_for
from app.services.venues.booking import venue_not_found

ELIGIBLE_DAYS = 180  # BR-07-18
MAX_TAG_LEN = 30


class ReviewService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def _venue(self, venue_id: uuid.UUID, *, lock: bool = False) -> Venue:
        q = select(Venue).where(Venue.id == venue_id)
        if lock:
            q = q.with_for_update()
        v = await self.db.scalar(q)
        if v is None or v.status != "active":
            raise venue_not_found()
        return v

    async def checkins(
        self, venue_id: uuid.UUID, user_ids: list[uuid.UUID], since: datetime | None = None
    ) -> dict[uuid.UUID, int]:
        if not user_ids:
            return {}
        q = (
            select(SessionRegistration.user_id, func.count())
            .join(Session, Session.id == SessionRegistration.session_id)
            .where(
                Session.venue_id == venue_id,
                SessionRegistration.user_id.in_(user_ids),
                SessionRegistration.status == "checked_in",
            )
            .group_by(SessionRegistration.user_id)
        )
        if since is not None:
            q = q.where(Session.start_at >= since)
        return {u: int(n) for u, n in (await self.db.execute(q)).all() if u is not None}

    async def eligible(self, venue_id: uuid.UUID, user_id: uuid.UUID) -> bool:
        since = utcnow() - timedelta(days=ELIGIBLE_DAYS)
        return bool((await self.checkins(venue_id, [user_id], since)).get(user_id))

    async def summary(self, v: Venue) -> ReviewSummary:
        dist = Counter({k: int(n) for k, n in (v.rating_base or {}).items()})
        for stars, n in (
            await self.db.execute(
                select(VenueReview.stars, func.count())
                .where(VenueReview.venue_id == v.id)
                .group_by(VenueReview.stars)
            )
        ).all():
            dist[str(stars)] += int(n)
        tags = (
            await self.db.execute(
                select(func.unnest(VenueReview.tags).label("t"), func.count())
                .where(VenueReview.venue_id == v.id)
                .group_by("t")
                .order_by(func.count().desc(), "t")
                .limit(8)
            )
        ).all()
        return ReviewSummary(
            rating_avg=float(v.rating_avg) if v.rating_avg is not None else None,
            review_count=v.review_count,
            distribution={str(k): dist.get(str(k), 0) for k in range(5, 0, -1)},
            tags=[TagCount(tag=t, count=int(n)) for t, n in tags],
        )

    async def recompute(self, v: Venue) -> None:
        """BR-07-19: AVG / COUNT over imported ratings + app reviews, same transaction."""
        base = {int(k): int(n) for k, n in (v.rating_base or {}).items()}
        n_app, sum_app = (
            await self.db.execute(
                select(func.count(), func.coalesce(func.sum(VenueReview.stars), 0)).where(
                    VenueReview.venue_id == v.id
                )
            )
        ).one()
        count = sum(base.values()) + int(n_app)
        total = sum(k * n for k, n in base.items()) + int(sum_app)
        v.review_count = count
        v.rating_avg = round(total / count, 1) if count else None
        await self.db.flush()

    async def _out(self, rows: list[VenueReview], venue_id: uuid.UUID) -> list[ReviewOut]:
        ids = [r.user_id for r in rows]
        profiles = (
            {
                p.user_id: p
                for p in (
                    await self.db.scalars(
                        select(PlayerProfile).where(PlayerProfile.user_id.in_(ids))
                    )
                )
            }
            if ids
            else {}
        )
        checkins = await self.checkins(venue_id, ids)
        rating_svc = RatingService(self.db)
        out = []
        for r in rows:
            p = profiles.get(r.user_id)
            pr = await rating_svc.current_rating(r.user_id)
            out.append(
                ReviewOut(
                    id=r.id,
                    venue_id=r.venue_id,
                    author=ReviewAuthor(
                        id=r.user_id,
                        display_name=(p.display_name or p.full_name) if p else None,
                        avatar_url=None,
                        rating=pr.rating if pr else None,
                        tier=tier_for(pr.rating).name if pr else None,
                    ),
                    stars=r.stars,
                    body=r.body,
                    tags=list(r.tags or []),
                    checkins_here=checkins.get(r.user_id, 0),
                    created_at=r.created_at,
                    updated_at=r.updated_at,
                )
            )
        return out

    async def page(self, venue_id: uuid.UUID, user_id: uuid.UUID, page: PageParams) -> ReviewPage:
        v = await self._venue(venue_id)
        q = select(VenueReview).where(VenueReview.venue_id == v.id)
        if page.cursor:
            k, id_ = decode_cursor(page.cursor)
            try:
                kt, kid = datetime.fromisoformat(k), uuid.UUID(id_)
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            q = q.where(
                or_(
                    VenueReview.created_at < kt,
                    and_(VenueReview.created_at == kt, VenueReview.id < kid),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(VenueReview.created_at.desc(), VenueReview.id.desc()).limit(
                        page.limit + 1
                    )
                )
            ).all()
        )
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
        mine_row = await self.db.scalar(
            select(VenueReview).where(VenueReview.venue_id == v.id, VenueReview.user_id == user_id)
        )
        return ReviewPage(
            items=await self._out(rows, v.id),
            next_cursor=nxt,
            summary=await self.summary(v),
            mine=(await self._out([mine_row], v.id))[0] if mine_row else None,
            can_review=mine_row is not None or await self.eligible(v.id, user_id),
        )

    async def put(
        self, venue_id: uuid.UUID, user_id: uuid.UUID, body: ReviewIn
    ) -> tuple[ReviewSavedOut, bool]:
        if not 1 <= body.stars <= 5:
            raise AppError(422, "INVALID_STARS", "Số sao từ 1 đến 5.", {"stars": body.stars})
        v = await self._venue(venue_id, lock=True)
        if not await self.eligible(v.id, user_id):
            raise AppError(
                403,
                "REVIEW_NOT_ELIGIBLE",
                "Chỉ người đã check-in tại sân mới viết được đánh giá.",
                {"days": ELIGIBLE_DAYS},
            )
        tags = []
        for t in body.tags:
            t = t.strip()[:MAX_TAG_LEN]
            if t and t not in tags:
                tags.append(t)
        text = (body.body or "").strip() or None
        r = await self.db.scalar(
            select(VenueReview).where(VenueReview.venue_id == v.id, VenueReview.user_id == user_id)
        )
        created = r is None
        if r is None:
            r = VenueReview(venue_id=v.id, user_id=user_id, stars=body.stars, body=text, tags=tags)
            self.db.add(r)
        else:
            r.stars, r.body, r.tags = body.stars, text, tags
            r.updated_at = utcnow()
        await self.db.flush()
        await self.recompute(v)
        publish(self.db, "venue.review.changed", "venue", v.id, {"user_id": str(user_id)})
        out = ReviewSavedOut(review=(await self._out([r], v.id))[0], summary=await self.summary(v))
        return out, created

    async def delete(self, venue_id: uuid.UUID, user_id: uuid.UUID) -> None:
        v = await self._venue(venue_id, lock=True)
        res = await self.db.execute(
            delete(VenueReview).where(VenueReview.venue_id == v.id, VenueReview.user_id == user_id)
        )
        if getattr(res, "rowcount", 0):
            await self.recompute(v)
            publish(self.db, "venue.review.changed", "venue", v.id, {"user_id": str(user_id)})


class BookmarkService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def add(self, venue_id: uuid.UUID, user_id: uuid.UUID) -> None:
        v = await self.db.get(Venue, venue_id)
        if v is None or v.status != "active":
            raise venue_not_found()
        await self.db.execute(
            insert(VenueBookmark)
            .values(user_id=user_id, venue_id=venue_id)
            .on_conflict_do_nothing()
        )

    async def remove(self, venue_id: uuid.UUID, user_id: uuid.UUID) -> None:
        await self.db.execute(
            delete(VenueBookmark).where(
                VenueBookmark.user_id == user_id, VenueBookmark.venue_id == venue_id
            )
        )

    async def ids(self, user_id: uuid.UUID) -> list[uuid.UUID]:
        return list(
            (
                await self.db.scalars(
                    select(VenueBookmark.venue_id)
                    .where(VenueBookmark.user_id == user_id)
                    .order_by(VenueBookmark.created_at.desc())
                )
            ).all()
        )

    async def has(self, venue_id: uuid.UUID, user_id: uuid.UUID) -> bool:
        return (
            await self.db.scalar(
                select(VenueBookmark.venue_id).where(
                    VenueBookmark.user_id == user_id, VenueBookmark.venue_id == venue_id
                )
            )
        ) is not None
