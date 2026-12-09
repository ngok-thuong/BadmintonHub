"""Shared helpers for the Sprint 3 tests (sessions, invites, venues). No tests here.

``fast_user`` creates an onboarded user straight in the DB (the OTP flow is rate limited to
10 logins per IP per hour, too few for roster tests) and mints an access token.
"""

import importlib.util
import secrets
import uuid
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

from sqlalchemy import select, text, update

from app.core import security
from app.core.db import utcnow
from app.models import ClubMember, Court, PlayerProfile, Session, User
from app.services.profile.service import ProfileService, default_display_name
from app.services.rating.service import RatingService

TAN_PHONG = "0193a000-0000-7000-8000-000000000001"
THAN_SON = "0193a000-0000-7000-8000-000000000002"
RACH_MIEU = "0193a000-0000-7000-8000-000000000003"
KY_HOA = "0193a000-0000-7000-8000-000000000004"

_mig = Path(__file__).resolve().parents[1] / "alembic" / "versions" / "0005_venues.py"
_spec = importlib.util.spec_from_file_location("_venues_seed", _mig)
assert _spec and _spec.loader
_venues_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_venues_mod)
VENUES: tuple[tuple[Any, ...], ...] = _venues_mod.VENUES

_mig19 = Path(__file__).resolve().parents[1] / "alembic" / "versions" / "0019_booking.py"
_spec19 = importlib.util.spec_from_file_location("_booking_seed", _mig19)
assert _spec19 and _spec19.loader
_booking_mod = importlib.util.module_from_spec(_spec19)
_spec19.loader.exec_module(_booking_mod)


async def seed_venues(sm) -> None:
    """The per-test truncate wipes the CANON venues seeded by migration 0005: put them back."""
    import json

    async with sm() as s:
        for vid, name, addr, district, lon, lat, n, regular, peak, rating, reviews, ph in VENUES:
            await s.execute(
                text(
                    "INSERT INTO venues (id, name, address, district_code, location, open_hours, "
                    "rating_avg, review_count, price_regular, price_peak, is_partner) VALUES "
                    "(CAST(:id AS uuid), :name, :addr, :district, "
                    "ST_SetSRID(ST_MakePoint(:lon, :lat), 4326)::geography, CAST(:hours AS jsonb), "
                    ":rating, :reviews, :regular, :peak, false) ON CONFLICT DO NOTHING"
                ).bindparams(
                    id=vid,
                    name=name,
                    addr=addr,
                    district=district,
                    lon=lon,
                    lat=lat,
                    hours=json.dumps({"daily": ["05:00", "23:00"], "peak": ph}),
                    rating=rating,
                    reviews=reviews,
                    regular=regular,
                    peak=peak,
                )
            )
            await s.execute(
                text(
                    "INSERT INTO courts (id, venue_id, name, surface, active) "
                    "SELECT gen_random_uuid(), CAST(:vid AS uuid), 'Sân ' || n, 'pvc', true "
                    "FROM generate_series(1, :n) n "
                    "WHERE NOT EXISTS (SELECT 1 FROM courts WHERE venue_id = CAST(:vid AS uuid))"
                ).bindparams(vid=vid, n=n)
            )
        # 0019: partners, pricing rules, imported ratings (skipped when already seeded)
        if not (await s.execute(text("SELECT 1 FROM pricing_rules LIMIT 1"))).first():
            for stmt in _booking_mod.seed_statements():
                await s.execute(stmt)
        await s.commit()


async def court_ids(sm, venue_id: str = TAN_PHONG, names=("Sân 3", "Sân 4")) -> list[str]:
    async with sm() as s:
        rows = (
            await s.execute(
                select(Court.name, Court.id).where(Court.venue_id == uuid.UUID(venue_id))
            )
        ).all()
    by = dict(rows)
    return [str(by[n]) for n in names]


async def fast_user(sm, name: str = "Người Chơi", rating: int = 1350) -> dict[str, Any]:
    async with sm() as s:
        u = User(phone_e164=f"+8490{secrets.randbelow(10**7):07d}", full_name=name, status="active")
        s.add(u)
        await s.flush()
        await ProfileService(s).init_user(u.id, name)
        p = await s.get(PlayerProfile, u.id)
        assert p is not None
        p.display_name = default_display_name(name)
        p.onboarded_at = utcnow()
        await RatingService(s).init_rating(u.id, rating)
        from app.models import AuthSession

        a = AuthSession(
            user_id=u.id,
            refresh_token_hash=secrets.token_hex(32),
            expires_at=utcnow() + timedelta(days=1),
        )
        s.add(a)
        await s.commit()
        token, _ = security.create_access_token(u.id, a.id)
    return {"id": str(u.id), "user": {"id": str(u.id)}, "h": {"Authorization": f"Bearer {token}"}}


def idem(h: dict[str, str], key: str | None = None) -> dict[str, str]:
    return {**h, "Idempotency-Key": key or str(uuid.uuid4())}


def iso(dt: datetime) -> str:
    return dt.isoformat()


async def new_session(client, sm, h, club_id, **over: Any) -> dict[str, Any]:
    """POST /clubs/{id}/sessions with CANON-like defaults (Tân Phong sân 3 & 4, 8 slots)."""
    start = over.pop("start", utcnow() + timedelta(hours=8))
    body: dict[str, Any] = {
        "title": "Giao lưu thường kỳ Thứ 5",
        "venue_id": TAN_PHONG,
        "court_ids": await court_ids(sm),
        "start_at": iso(start),
        "end_at": iso(start + timedelta(hours=2)),
        "capacity": 8,
    }
    body.update(over)
    r = await client.post(f"/api/v1/clubs/{club_id}/sessions", headers=h, json=body)
    assert r.status_code == 201, r.text
    return r.json()


async def set_session(sm, session_id, **fields: Any) -> None:
    """Time travel: move a session's clock fields directly in the DB."""
    async with sm() as s:
        await s.execute(
            update(Session).where(Session.id == uuid.UUID(str(session_id))).values(**fields)
        )
        await s.commit()


async def set_standing(sm, club_id, user_id, standing: str) -> None:
    async with sm() as s:
        await s.execute(
            update(ClubMember)
            .where(
                ClubMember.club_id == uuid.UUID(str(club_id)),
                ClubMember.user_id == uuid.UUID(str(user_id)),
            )
            .values(standing=standing)
        )
        await s.commit()


async def register(client, h, session_id, body: dict[str, Any] | None = None):
    return await client.post(
        f"/api/v1/sessions/{session_id}/registrations", headers=idem(h), json=body or {}
    )
