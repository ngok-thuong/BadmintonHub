"""Venue catalogue (F07 core, module M8): read-only search + detail. Booking is P1."""

import uuid
from typing import Any

from geoalchemy2 import Geography, Geometry
from sqlalchemy import ColumnElement, Float, and_, cast, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError, validation_error
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.models import Court, Venue
from app.schemas.venue import CourtOut, VenueDetailOut, VenueOut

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
    ) -> Page[VenueOut]:
        lat_c, lng_c, n_c = self._columns()
        conds: list[ColumnElement[bool]] = []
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
        items = [VenueOut(**self._out(v, la, ln, n, d)) for v, la, ln, n, d in rows]
        nxt = None
        if len(rows) > page.limit:
            items = items[: page.limit]
            last = rows[page.limit - 1]
            nxt = encode_cursor(repr(last[4]) if near is not None else last[0].name, last[0].id)
        return Page[VenueOut](items=items, next_cursor=nxt)

    async def get(self, venue_id: uuid.UUID) -> VenueDetailOut:
        lat_c, lng_c, n_c = self._columns()
        row = (
            await self.db.execute(select(Venue, lat_c, lng_c, n_c).where(Venue.id == venue_id))
        ).first()
        if row is None:
            raise venue_not_found()
        v, lat, lng, n = row
        courts = (
            await self.db.scalars(
                select(Court).where(Court.venue_id == v.id).order_by(Court.created_at, Court.name)
            )
        ).all()
        return VenueDetailOut(
            **self._out(v, lat, lng, n, None),
            courts=[
                CourtOut(id=c.id, name=c.name, surface=c.surface, active=c.active)
                for c in sorted(courts, key=lambda c: _court_key(c.name))
            ],
        )


def _court_key(name: str) -> tuple[int, str]:
    """'Sân 2' < 'Sân 10'."""
    digits = "".join(ch for ch in name if ch.isdigit())
    return (int(digits) if digits else 10_000, name)
