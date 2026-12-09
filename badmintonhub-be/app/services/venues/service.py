"""Venue catalogue (F07 UC-07-01/02, module M8): search with filters + detail (today's prices,
club fixed holds, bookmark)."""

import uuid
from datetime import date
from typing import Any

from geoalchemy2 import Geography, Geometry
from sqlalchemy import ColumnElement, Float, and_, cast, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.models import Club, ClubCourtHold, Court, Venue, VenueBookmark
from app.schemas.venue import ClubHoldBadge, CourtOut, PriceRuleOut, VenueDetailOut, VenueOut
from app.services.venues.booking import free_courts_tonight, local_day
from app.services.venues.pricing import price_book

DEFAULT_RADIUS_M = 10_000  # BR-07-01
MIN_RADIUS_M, MAX_RADIUS_M = 1_000, 50_000


def venue_not_found() -> AppError:
    return AppError(404, "VENUE_NOT_FOUND", "Không tìm thấy sân.")


def parse_near(raw: str) -> tuple[float, float]:
    """``near=lat,lng`` → (lat, lng)."""
    try:
        lat_s, lng_s = raw.split(",")
        lat, lng = float(lat_s), float(lng_s)
    except ValueError:
        raise validation_error("near", "Định dạng lat,lng") from None
    if not (-90 <= lat <= 90 and -180 <= lng <= 180):
        raise validation_error("near", "Toạ độ không hợp lệ")
    return lat, lng


def _point(lat: float, lng: float) -> ColumnElement[Any]:
    return cast(func.ST_SetSRID(func.ST_MakePoint(lng, lat), 4326), Geography(srid=4326))


class VenueService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    def _columns(self) -> tuple[ColumnElement[float], ColumnElement[float], ColumnElement[int]]:
        geom = cast(Venue.location, Geometry(srid=4326))
        courts = (
            select(func.count())
            .select_from(Court)
            .where(Court.venue_id == Venue.id, Court.active.is_(True))
            .correlate(Venue)
            .scalar_subquery()
        )
        return (
            func.ST_Y(geom).label("lat"),
            func.ST_X(geom).label("lng"),
            courts.label("court_count"),
        )

    @staticmethod
    def _out(v: Venue, lat: float, lng: float, n: int, dist: float | None) -> dict[str, Any]:
        return {
            "id": v.id,
            "name": v.name,
            "address": v.address,
            "district_code": v.district_code,
            "lat": lat,
            "lng": lng,
            "open_hours": v.open_hours,
            "amenities": list(v.amenities or []),
            "phone": v.phone,
            "rating_avg": float(v.rating_avg) if v.rating_avg is not None else None,
            "review_count": v.review_count,
            "is_partner": v.is_partner,
            "price_regular": v.price_regular,
            "price_peak": v.price_peak,
            "court_count": int(n or 0),
            "distance_m": int(round(dist / 100) * 100) if dist is not None else None,
        }

    async def search(
        self,
        page: PageParams,
        *,
        near: tuple[float, float] | None = None,
        radius_m: int | None = None,
        q: str | None = None,
        max_price: int | None = None,
        min_rating: float | None = None,
        amenities: list[str] | None = None,
        available_tonight: bool = False,
        sort: str | None = None,
        ids: list[uuid.UUID] | None = None,
    ) -> Page[VenueOut]:
        lat_c, lng_c, n_c = self._columns()
        conds: list[ColumnElement[bool]] = [Venue.status == "active"]
        if sort == "distance" and near is None:
            raise AppError(422, "LOCATION_REQUIRED", "Cần vị trí để sắp theo khoảng cách.")
        if ids is not None:
            conds.append(Venue.id.in_(ids))
        if max_price is not None:  # F07 open question 3: compared with the regular price
            conds.append(Venue.price_regular <= max_price)
        if min_rating is not None:
            conds.append(Venue.rating_avg >= min_rating)
        for a in amenities or []:
            conds.append(func.array_to_string(Venue.amenities, "|").ilike(f"%{a.strip()}%"))
        if q:
            like = f"%{q.strip()}%"
            conds.append(or_(Venue.name.ilike(like), Venue.address.ilike(like)))
        if near is not None:
            radius = radius_m or DEFAULT_RADIUS_M
            if not MIN_RADIUS_M <= radius <= MAX_RADIUS_M:
                raise AppError(
                    422, "RADIUS_TOO_LARGE", "Bán kính tìm kiếm từ 1 đến 50 km.", {"max": 50_000}
                )
            pt = _point(*near)
            dist: ColumnElement[float] = cast(func.ST_Distance(Venue.location, pt), Float)
            conds.append(func.ST_DWithin(Venue.location, pt, radius))
            stmt = select(Venue, lat_c, lng_c, n_c, dist.label("dist"))
            if page.cursor:
                k, id_ = decode_cursor(page.cursor)
                try:
                    kf, kid = float(k), uuid.UUID(id_)
                except ValueError:
                    raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
                conds.append(or_(dist > kf, and_(dist == kf, Venue.id > kid)))
            stmt = stmt.where(*conds).order_by(dist, Venue.id)
        else:
            stmt = select(Venue, lat_c, lng_c, n_c, cast(None, Float).label("dist"))
            if page.cursor:
                k, id_ = decode_cursor(page.cursor)
                try:
                    kid = uuid.UUID(id_)
                except ValueError:
                    raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
                conds.append(or_(Venue.name > k, and_(Venue.name == k, Venue.id > kid)))
            stmt = stmt.where(*conds).order_by(Venue.name, Venue.id)
        rows = (await self.db.execute(stmt.limit(page.limit + 1))).all()
        nxt = None
        if len(rows) > page.limit:
            rows = rows[: page.limit]
            last = rows[-1]
            nxt = encode_cursor(repr(last[4]) if near is not None else last[0].name, last[0].id)
        free = await free_courts_tonight(self.db, [r[0] for r in rows])
        items = [
            VenueOut(**self._out(v, la, ln, n, d), free_courts_tonight=free.get(v.id))
            for v, la, ln, n, d in rows
        ]
        if available_tonight:  # BR-07-03 (a filter applied to the page, partners only)
            items = [i for i in items if (i.free_courts_tonight or 0) > 0]
        return Page[VenueOut](items=items, next_cursor=nxt)

    async def get(self, venue_id: uuid.UUID, user_id: uuid.UUID | None = None) -> VenueDetailOut:
        lat_c, lng_c, n_c = self._columns()
        row = (
            await self.db.execute(select(Venue, lat_c, lng_c, n_c).where(Venue.id == venue_id))
        ).first()
        if row is None or row[0].status != "active":
            raise venue_not_found()
        v, lat, lng, n = row
        courts = (
            await self.db.scalars(
                select(Court).where(Court.venue_id == v.id).order_by(Court.created_at, Court.name)
            )
        ).all()
        today = local_day(utcnow())
        book = await price_book(self.db, v, today, today)
        free = await free_courts_tonight(self.db, [v])
        bookmarked = (
            user_id is not None
            and (
                await self.db.scalar(
                    select(VenueBookmark.venue_id).where(
                        VenueBookmark.user_id == user_id, VenueBookmark.venue_id == v.id
                    )
                )
            )
            is not None
        )
        return VenueDetailOut(
            **self._out(v, lat, lng, n, None),
            free_courts_tonight=free.get(v.id),
            pricing_today=[
                PriceRuleOut(
                    start_time=r.start_time.strftime("%H:%M"),
                    end_time=r.end_time.strftime("%H:%M"),
                    price_per_hour=int(r.price_per_hour),
                    is_peak=r.is_peak,
                )
                for r in book.today_table(today)
            ],
            club_holds=await self._hold_badges(v.id, today),
            bookmarked=bookmarked,
            courts=[
                CourtOut(id=c.id, name=c.name, surface=c.surface, active=c.active)
                for c in sorted(courts, key=lambda c: court_key(c.name))
            ],
        )

    async def _hold_badges(self, venue_id: uuid.UUID, today: date) -> list[ClubHoldBadge]:
        """ "Smashers Q7 giữ sân 3 & 4, 19:30–21:30" (UC-07-02 step 1)."""
        rows = (
            await self.db.execute(
                select(ClubCourtHold, Club.name, Court.name)
                .join(Club, Club.id == ClubCourtHold.club_id)
                .join(Court, Court.id == ClubCourtHold.court_id)
                .where(
                    ClubCourtHold.venue_id == venue_id,
                    ClubCourtHold.status == "active",
                    ClubCourtHold.valid_to >= today,
                )
            )
        ).all()
        groups: dict[tuple[uuid.UUID, str, str], dict[str, Any]] = {}
        for h, club_name, court_name in rows:
            key = (h.club_id, h.start_time.strftime("%H:%M"), h.end_time.strftime("%H:%M"))
            g = groups.setdefault(key, {"name": club_name, "courts": set(), "weekdays": set()})
            g["courts"].add(court_name)
            g["weekdays"].add(h.weekday)
        return [
            ClubHoldBadge(
                club_id=k[0],
                club_name=g["name"],
                courts=sorted(g["courts"], key=court_key),
                weekdays=sorted(g["weekdays"]),
                start_time=k[1],
                end_time=k[2],
            )
            for k, g in groups.items()
        ]


def court_key(name: str) -> tuple[int, str]:
    """'Sân 2' < 'Sân 10'."""
    digits = "".join(ch for ch in name if ch.isdigit())
    return (int(digits) if digits else 10_000, name)
