"""Open sessions ("kèo mở", F07 UC-07-07, BR-07-20/21): public sessions with a free slot or
waitlist room, optionally within a radius and fitting my Elo."""

import uuid
from datetime import date, datetime, time, timedelta
from typing import Literal

from geoalchemy2 import Geography
from sqlalchemy import ColumnElement, Float, cast, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.models import Club, ClubMember, Session, Venue
from app.schemas.booking import OpenSessionOut
from app.services.rating.service import RatingService
from app.services.sessions.rules import VN_TZ
from app.services.sessions.service import SessionService
from app.services.venues.booking import local_day, venue_not_found
from app.services.venues.service import DEFAULT_RADIUS_M, MAX_RADIUS_M, MIN_RADIUS_M

When = Literal["any", "tonight", "tomorrow", "weekend"]


def _point(lat: float, lng: float) -> ColumnElement[object]:
    return cast(func.ST_SetSRID(func.ST_MakePoint(lng, lat), 4326), Geography(srid=4326))


def window(when: When, now: datetime) -> tuple[datetime, datetime | None]:
    today = local_day(now)

    def at(d: date, h: int) -> datetime:
        return datetime.combine(d, time(h), tzinfo=VN_TZ)

    if when == "tonight":
        return max(now, at(today, 17)), at(today + timedelta(days=1), 0)
    if when == "tomorrow":
        d = today + timedelta(days=1)
        return at(d, 0), at(d + timedelta(days=1), 0)
    if when == "weekend":
        sat = today + timedelta(days=(5 - today.weekday()) % 7)
        if today.weekday() == 6:  # Sunday: this weekend is today
            sat = today - timedelta(days=1)
        return max(now, at(sat, 0)), at(sat + timedelta(days=2), 0)
    return now, None


class OpenSessionService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def search(
        self,
        user_id: uuid.UUID,
        page: PageParams,
        *,
        near: tuple[float, float] | None = None,
        radius_m: int | None = None,
        when: When = "any",
        fits_my_elo: bool = False,
        venue_id: uuid.UUID | None = None,
    ) -> Page[OpenSessionOut]:
        now = utcnow()
        if radius_m is not None and near is None:
            raise AppError(422, "LOCATION_REQUIRED", "Cần vị trí để lọc theo bán kính.")
        if near is not None:
            r = radius_m or DEFAULT_RADIUS_M
            if not MIN_RADIUS_M <= r <= MAX_RADIUS_M:
                raise AppError(
                    422, "RADIUS_TOO_LARGE", "Bán kính tìm kiếm từ 1 đến 50 km.", {"max": 50_000}
                )
            radius_m = r
        if venue_id is not None:
            v = await self.db.get(Venue, venue_id)
            if v is None or v.status != "active":
                raise venue_not_found()
        lo, hi = window(when, now)
        my_clubs = select(ClubMember.club_id).where(
            ClubMember.user_id == user_id, ClubMember.status == "active"
        )
        conds: list[ColumnElement[bool]] = [
            Session.audience != "club_members",
            Session.status.in_(("open", "full")),
            Session.start_at > lo,
            # BR-07-20 A3: members_and_guests reaches outsiders only for a listed club
            or_(
                Session.audience == "public",
                Session.club_id.in_(my_clubs),
                Session.club_id.in_(select(Club.id).where(Club.listed.is_(True))),
            ),
        ]
        if hi is not None:
            conds.append(Session.start_at < hi)
        if venue_id is not None:
            conds.append(Session.venue_id == venue_id)
        pr = await RatingService(self.db).current_rating(user_id)
        my_elo = pr.rating if pr else None
        if fits_my_elo:
            if my_elo is None:
                conds += [Session.elo_min.is_(None), Session.elo_max.is_(None)]
            else:
                conds += [
                    or_(Session.elo_min.is_(None), Session.elo_min <= my_elo),
                    or_(Session.elo_max.is_(None), Session.elo_max >= my_elo),
                ]
        dist_col: ColumnElement[float] = cast(None, Float)
        joined = False
        if near is not None:
            pt = _point(*near)
            dist_col = cast(func.ST_Distance(Venue.location, pt), Float)
            conds.append(func.ST_DWithin(Venue.location, pt, radius_m))
            joined = True
        q = select(Session, dist_col.label("dist"))
        if joined:
            q = q.join(Venue, Venue.id == Session.venue_id)
        # BR-07-21: start time, then distance. The cursor is an offset into that order (the
        # filtered list is short: open public sessions in a window).
        offset = 0
        if page.cursor:
            k, _ = decode_cursor(page.cursor)
            if not k.isdigit():
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.")
            offset = int(k)
        rows = (
            await self.db.execute(
                q.where(*conds).order_by(Session.start_at, dist_col, Session.id).limit(500)
            )
        ).all()
        built = await SessionService(self.db).build([r[0] for r in rows], user_id)
        dist = {r[0].id: r[1] for r in rows}
        eligible: list[OpenSessionOut] = []
        for o in built:
            room = o.slots_left > 0 or (o.allow_waitlist and o.waitlist_count < o.waitlist_max)
            if o.status not in ("open", "full") or not room:
                continue
            fits = (o.elo_min is None or (my_elo is not None and my_elo >= o.elo_min)) and (
                o.elo_max is None or (my_elo is not None and my_elo <= o.elo_max)
            )
            d = dist.get(o.id)
            eligible.append(
                OpenSessionOut(
                    **o.model_dump(),
                    distance_m=int(round(d / 100) * 100) if d is not None else None,
                    fits_my_elo=fits,
                )
            )
        items = eligible[offset : offset + page.limit]
        end = offset + page.limit
        nxt = encode_cursor(end, "o") if end < len(eligible) else None
        return Page[OpenSessionOut](items=items, next_cursor=nxt)
