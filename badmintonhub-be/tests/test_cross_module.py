"""Cross-module rules: leaving a club drops upcoming registrations; a time/venue change opens
a 24 h free-cancel window (BR-05-15)."""

from datetime import timedelta

from sqlalchemy import select

from app.core.db import utcnow
from app.models import SessionRegistration
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import (
    court_ids,
    fast_user,
    new_session,
    register,
    seed_venues,
    set_session,
)


async def test_leaving_club_cancels_upcoming_registrations_and_promotes(client, sessionmaker):
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    a = await fast_user(sessionmaker, "Tuấn Kiệt")
    b = await fast_user(sessionmaker, "Hải Nam")
    club = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club, a["id"])
    await add_to_club(sessionmaker, club, b["id"])
    one_court = await court_ids(sessionmaker, names=("Sân 1",))
    s = await new_session(client, sessionmaker, cn["h"], club, capacity=2, court_ids=one_court)
    assert (await register(client, cn["h"], s["id"])).status_code in (200, 201)
    assert (await register(client, a["h"], s["id"])).status_code in (200, 201)
    w = await register(client, b["h"], s["id"])
    assert w.json()["status"] == "waitlisted"

    r = await client.delete(f"/api/v1/clubs/{club}/members/me", headers=a["h"])
    assert r.status_code in (200, 204), r.text
    async with sessionmaker() as db:
        rows = {str(x.user_id): x for x in (await db.scalars(select(SessionRegistration))).all()}
    assert rows[a["id"]].status == "cancelled" and rows[a["id"]].cancel_fee_waived
    assert rows[b["id"]].status == "registered"  # promoted from the waitlist


async def test_time_change_opens_free_cancel_window(client, sessionmaker):
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    a = await fast_user(sessionmaker, "Tuấn Kiệt")
    club = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club, a["id"])
    start = utcnow() + timedelta(hours=2)  # inside the 4-hour paid zone
    s = await new_session(client, sessionmaker, cn["h"], club, start=start)
    assert (await register(client, a["h"], s["id"])).status_code in (200, 201)
    got = await client.get(f"/api/v1/sessions/{s['id']}", headers=cn["h"])
    etag = got.headers.get("etag") or str(got.json().get("version", 1))
    new_start = start + timedelta(minutes=30)
    r = await client.patch(
        f"/api/v1/sessions/{s['id']}",
        headers={**cn["h"], "If-Match": etag},
        json={
            "start_at": new_start.isoformat(),
            "end_at": (new_start + timedelta(hours=2)).isoformat(),
        },
    )
    assert r.status_code == 200, r.text
    c = await client.delete(f"/api/v1/sessions/{s['id']}/registrations/me", headers=a["h"])
    assert c.status_code == 200, c.text
    async with sessionmaker() as db:
        reg = (await db.scalars(select(SessionRegistration))).one()
    assert reg.cancel_fee_waived is True


async def test_late_cancel_without_change_is_charged(client, sessionmaker):
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    a = await fast_user(sessionmaker, "Tuấn Kiệt")
    club = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club, a["id"])
    s = await new_session(client, sessionmaker, cn["h"], club, start=utcnow() + timedelta(hours=8))
    assert (await register(client, a["h"], s["id"])).status_code in (200, 201)
    await set_session(
        sessionmaker,
        s["id"],
        start_at=utcnow() + timedelta(hours=2),
        end_at=utcnow() + timedelta(hours=4),
    )
    c = await client.delete(f"/api/v1/sessions/{s['id']}/registrations/me", headers=a["h"])
    assert c.status_code == 200, c.text
    async with sessionmaker() as db:
        assert (await db.scalars(select(SessionRegistration))).one().cancel_fee_waived is False
