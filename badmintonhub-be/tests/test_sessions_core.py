"""F05: create / series / calendar / detail / edit / cancel / finish / expenses (§10)."""

from datetime import date, datetime, timedelta

from sqlalchemy import func, select

from app.core.db import utcnow
from app.models import AuditLog, Invite, Session, SessionRegistration, SessionSeries
from app.services.invites.codes import ALPHABET
from app.services.sessions.rules import VN_TZ, local_date
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import (
    TAN_PHONG,
    court_ids,
    fast_user,
    iso,
    new_session,
    register,
    seed_venues,
    set_session,
)

CANON_EXPENSES = [
    {"category": "court", "label": "Tiền sân 2 sân × 2 giờ", "amount": 480_000},
    {"category": "shuttle", "label": "Cầu Yonex AS40", "amount": 150_000},
    {"category": "water", "label": "Nước", "amount": 40_000},
]


async def _club(client, sm, *, bcm=True):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    bcm_u = await fast_user(sm, "Tuấn Kiệt", 1350)
    await add_to_club(sm, club_id, bcm_u["id"], role="pro_committee" if bcm else "member")
    return club_id, cn, bcm_u


async def test_create_session_defaults_and_auto_invite(client, sessionmaker):
    club_id, _, bcm = await _club(client, sessionmaker)
    start = utcnow() + timedelta(hours=10)
    j = await new_session(
        client,
        sessionmaker,
        bcm["h"],
        club_id,
        start=start,
        expenses=CANON_EXPENSES,
        fund_subsidy=150_000,
    )
    assert j["status"] == "open" and j["capacity"] == 8 and j["registered_count"] == 0
    assert j["venue"]["name"] == "Sân Cầu Lông Tân Phong"
    assert [c["name"] for c in j["courts"]] == ["Sân 3", "Sân 4"]
    # BR-05-05: closes 1 h before; BR-05-23 / UC-05-04: 670.000 − 150.000 over 8 = 65.000
    assert datetime.fromisoformat(j["registration_closes_at"]) == start - timedelta(hours=1)
    assert j["expenses_total"] == 670_000 and j["est_fee_per_head"] == 65_000
    assert j["cancel_free_hours"] == 4
    assert datetime.fromisoformat(j["cancel_free_until"]) == start - timedelta(hours=4)
    # F10 UC-10-01 AC1: exactly one session code, 6 chars of the alphabet, expires at closing
    async with sessionmaker() as s:
        invs = (await s.scalars(select(Invite).where(Invite.target_id == j["id"]))).all()
        assert len(invs) == 1
        inv = invs[0]
        assert inv.target_type == "session" and len(inv.code) == 6
        assert set(inv.code) <= set(ALPHABET)
        assert inv.expires_at == start - timedelta(hours=1)
        assert inv.occurrence_date == local_date(start)
        assert (
            await s.scalar(select(func.count()).where(AuditLog.action == "session.create"))
        ) == 1


async def test_create_validation(client, sessionmaker):
    club_id, _, bcm = await _club(client, sessionmaker)
    start = utcnow() + timedelta(hours=10)
    base = {
        "title": "Buổi",
        "venue_id": TAN_PHONG,
        "court_ids": await court_ids(sessionmaker),
        "start_at": iso(start),
        "end_at": iso(start + timedelta(hours=2)),
    }
    url = f"/api/v1/clubs/{club_id}/sessions"
    r = await client.post(url, headers=bcm["h"], json={**base, "end_at": iso(start)})
    assert r.status_code == 422 and r.json()["code"] == "INVALID_TIME_RANGE"
    r = await client.post(
        url, headers=bcm["h"], json={**base, "end_at": iso(start + timedelta(hours=7))}
    )
    assert r.json()["code"] == "INVALID_TIME_RANGE"
    # BR-05-03: 2 courts → at least 4 slots
    r = await client.post(url, headers=bcm["h"], json={**base, "capacity": 3})
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await client.post(url, headers=bcm["h"], json={**base, "court_ids": []})
    assert r.status_code == 422
    r = await client.post(url, headers=bcm["h"], json={**base, "rrule": "FREQ=DAILY"})
    assert r.status_code == 422 and r.json()["code"] == "RRULE_INVALID"
    r = await client.post(url, headers=bcm["h"], json={**base, "fund_subsidy": 10})
    assert r.status_code == 422 and r.json()["code"] == "INVALID_AMOUNT"


async def test_member_cannot_create(client, sessionmaker):
    club_id, _, member = await _club(client, sessionmaker, bcm=False)
    start = utcnow() + timedelta(hours=10)
    r = await client.post(
        f"/api/v1/clubs/{club_id}/sessions",
        headers=member["h"],
        json={
            "title": "x",
            "venue_id": TAN_PHONG,
            "court_ids": await court_ids(sessionmaker),
            "start_at": iso(start),
            "end_at": iso(start + timedelta(hours=2)),
        },
    )
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"


async def test_weekly_series_materializes_four_weeks(client, sessionmaker):
    """UC-05-02 AC2: BYDAY=TH → 4 sessions, one per Thursday, each with its own code."""
    club_id, _, bcm = await _club(client, sessionmaker)
    today = local_date(utcnow())
    first = today + timedelta(days=(3 - today.weekday()) % 7 or 7)  # next Thursday
    start = datetime.combine(first, datetime.min.time(), VN_TZ).replace(hour=19, minute=30)
    j = await new_session(
        client, sessionmaker, bcm["h"], club_id, start=start, rrule="FREQ=WEEKLY;BYDAY=TH"
    )
    async with sessionmaker() as s:
        series = await s.get(SessionSeries, j["series_id"])
        assert series is not None and series.rrule == "FREQ=WEEKLY;BYDAY=TH"
        days = (
            await s.scalars(
                select(Session.occurrence_date)
                .where(Session.series_id == series.id)
                .order_by(Session.start_at)
            )
        ).all()
        assert days == [first + timedelta(weeks=i) for i in range(4)]
        codes = (
            await s.scalars(
                select(Invite.code).where(
                    Invite.target_id.in_(select(Session.id).where(Session.series_id == series.id))
                )
            )
        ).all()
        assert len(set(codes)) == 4


async def test_detail_privacy_and_members_only(client, sessionmaker):
    club_id, cn, bcm = await _club(client, sessionmaker)
    j = await new_session(client, sessionmaker, bcm["h"], club_id)
    outsider = await fast_user(sessionmaker, "Phúc An", 1385)
    r = await client.get(f"/api/v1/sessions/{j['id']}", headers=outsider["h"])
    assert r.status_code == 403 and r.json()["code"] == "SESSION_MEMBERS_ONLY"
    # open to guests: visible, roster without full names / phones (BR-05-14)
    await client.patch(
        f"/api/v1/sessions/{j['id']}", headers=bcm["h"], json={"audience": "members_and_guests"}
    )
    assert (await register(client, cn["h"], j["id"])).status_code == 201
    r = await client.get(f"/api/v1/sessions/{j['id']}/registrations", headers=outsider["h"])
    assert r.status_code == 200
    row = r.json()[0]
    assert row["display_name"] == "Hoàng" and row["full_name"] is None and "phone" not in row
    r = await client.get(f"/api/v1/sessions/{j['id']}/registrations", headers=bcm["h"])
    assert r.json()[0]["full_name"] == "Minh Hoàng"
    r = await client.get("/api/v1/sessions/0193a000-0000-7000-8000-0000000000ff", headers=cn["h"])
    assert r.status_code == 404 and r.json()["code"] == "SESSION_NOT_FOUND"


async def test_calendar_club_and_me(client, sessionmaker):
    club_id, cn, bcm = await _club(client, sessionmaker)
    j = await new_session(client, sessionmaker, bcm["h"], club_id)
    day = local_date(datetime.fromisoformat(j["start_at"]))
    q = {"from": day.isoformat(), "to": (day + timedelta(days=6)).isoformat()}
    r = await client.get(f"/api/v1/clubs/{club_id}/sessions", headers=cn["h"], params=q)
    assert r.status_code == 200 and [x["id"] for x in r.json()] == [j["id"]]
    r = await client.get("/api/v1/me/sessions", headers=cn["h"], params=q)
    assert [x["id"] for x in r.json()] == [j["id"]]
    r = await client.get(
        "/api/v1/me/sessions", headers=cn["h"], params={**q, "filter": "registered"}
    )
    assert r.json() == []
    await register(client, cn["h"], j["id"])
    r = await client.get(
        "/api/v1/me/sessions", headers=cn["h"], params={**q, "filter": "registered"}
    )
    assert [x["my_registration"]["slot_no"] for x in r.json()] == [1]
    # RANGE_TOO_LARGE above 93 days
    r = await client.get(
        "/api/v1/me/sessions",
        headers=cn["h"],
        params={"from": "2026-01-01", "to": "2026-06-01"},
    )
    assert r.status_code == 400 and r.json()["code"] == "RANGE_TOO_LARGE"


async def test_me_sessions_open_games_by_elo(client, sessionmaker):
    """BR-05-01: open games of other clubs show up only when my Elo is in range."""
    club_id, _, bcm = await _club(client, sessionmaker)
    j = await new_session(
        client,
        sessionmaker,
        bcm["h"],
        club_id,
        audience="public",
        elo_min=1250,
        elo_max=1650,
    )
    day = local_date(datetime.fromisoformat(j["start_at"]))
    q = {"from": day.isoformat(), "to": day.isoformat()}
    inside = await fast_user(sessionmaker, "Gia Bảo", 1380)
    below = await fast_user(sessionmaker, "Khách Yếu", 1200)
    assert [
        x["id"]
        for x in (await client.get("/api/v1/me/sessions", headers=inside["h"], params=q)).json()
    ] == [j["id"]]
    assert (await client.get("/api/v1/me/sessions", headers=below["h"], params=q)).json() == []


async def test_patch_capacity_version_and_lock(client, sessionmaker):
    club_id, cn, bcm = await _club(client, sessionmaker)
    j = await new_session(client, sessionmaker, bcm["h"], club_id)
    users = [await fast_user(sessionmaker, f"Người {i}") for i in range(7)]
    for u in users:
        await add_to_club(sessionmaker, club_id, u["id"])
        assert (await register(client, u["h"], j["id"])).status_code == 201
    url = f"/api/v1/sessions/{j['id']}"
    # UC-05-03 AC2
    r = await client.patch(url, headers=bcm["h"], json={"capacity": 6})
    assert r.status_code == 409 and r.json()["code"] == "CAPACITY_BELOW_REGISTERED"
    r = await client.patch(url, headers={**bcm["h"], "If-Match": '"99"'}, json={"title": "x"})
    assert r.status_code == 409 and r.json()["code"] == "VERSION_CONFLICT"
    r = await client.patch(
        url, headers={**bcm["h"], "If-Match": f'"{j["version"]}"'}, json={"capacity": 10}
    )
    assert r.status_code == 200 and r.json()["capacity"] == 10 and r.json()["version"] == 2
    assert r.headers["ETag"] == '"2"'
    # a plain member may not edit someone else's session (◐)
    r = await client.patch(url, headers=users[0]["h"], json={"title": "Của tôi"})
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # once ongoing: SESSION_LOCKED
    await set_session(sessionmaker, j["id"], start_at=utcnow() - timedelta(minutes=5))
    r = await client.patch(url, headers=bcm["h"], json={"title": "Muộn"})
    assert r.status_code == 409 and r.json()["code"] == "SESSION_LOCKED"


async def test_cancel_session_cancels_registrations_and_revokes_code(client, sessionmaker):
    """UC-05-03 AC1."""
    club_id, cn, bcm = await _club(client, sessionmaker)
    j = await new_session(client, sessionmaker, bcm["h"], club_id)
    users = [await fast_user(sessionmaker, f"Người {i}") for i in range(7)]
    for u in users:
        await add_to_club(sessionmaker, club_id, u["id"])
        await register(client, u["h"], j["id"])
    r = await client.post(
        f"/api/v1/sessions/{j['id']}/cancel", headers=bcm["h"], json={"reason": "sân mất điện"}
    )
    assert r.status_code == 200 and r.json()["status"] == "cancelled"
    assert r.json()["cancel_reason"] == "sân mất điện"
    async with sessionmaker() as s:
        regs = (
            await s.scalars(
                select(SessionRegistration).where(SessionRegistration.session_id == j["id"])
            )
        ).all()
        assert len(regs) == 7
        assert all(x.status == "cancelled" and x.cancel_fee_waived for x in regs)
        inv = await s.scalar(select(Invite).where(Invite.target_id == j["id"]))
        assert inv is not None and inv.revoked_at is not None
        assert (
            await s.scalar(select(func.count()).where(AuditLog.action == "session.cancel"))
        ) == 1
    r = await client.post(
        f"/api/v1/sessions/{j['id']}/cancel", headers=bcm["h"], json={"reason": "lần hai"}
    )
    assert r.status_code == 409 and r.json()["code"] == "SESSION_LOCKED"


async def test_finish_marks_no_show(client, sessionmaker):
    club_id, cn, bcm = await _club(client, sessionmaker)
    j = await new_session(client, sessionmaker, bcm["h"], club_id)
    r = await client.post(f"/api/v1/sessions/{j['id']}/finish", headers=bcm["h"])
    assert r.status_code == 409 and r.json()["code"] == "SESSION_NOT_ONGOING"
    await register(client, cn["h"], j["id"])
    await set_session(sessionmaker, j["id"], start_at=utcnow() - timedelta(minutes=30))
    r = await client.post(f"/api/v1/sessions/{j['id']}/finish", headers=bcm["h"])
    assert r.status_code == 200 and r.json()["status"] == "finished"
    regs = (await client.get(f"/api/v1/sessions/{j['id']}/registrations", headers=cn["h"])).json()
    assert [x["status"] for x in regs] == ["no_show"]


async def test_expenses_and_settlement_preview_canon(client, sessionmaker):
    """UC-05-09 AC1/AC2 + BR-05-23 table."""
    club_id, cn, bcm = await _club(client, sessionmaker)
    j = await new_session(client, sessionmaker, bcm["h"], club_id)
    url = f"/api/v1/sessions/{j['id']}"
    r = await client.put(
        f"{url}/expenses",
        headers=bcm["h"],
        json={"items": CANON_EXPENSES, "fund_subsidy": 150_000, "version": j["version"]},
    )
    assert r.status_code == 200, r.text
    p = r.json()
    assert (p["total"], p["subsidy"], p["net"]) == (670_000, 150_000, 520_000)
    assert p["basis"] == "capacity_estimate" and p["estimated"] is True
    assert (p["chargeable_count"], p["per_head"], p["remainder_to_fund"]) == (8, 65_000, 0)
    # stale version → VERSION_CONFLICT; negative / too much subsidy rejected
    r = await client.put(
        f"{url}/expenses",
        headers=bcm["h"],
        json={"items": CANON_EXPENSES, "fund_subsidy": 0, "version": j["version"]},
    )
    assert r.status_code == 409 and r.json()["code"] == "VERSION_CONFLICT"
    r = await client.put(
        f"{url}/expenses", headers=bcm["h"], json={"items": CANON_EXPENSES, "fund_subsidy": 700_000}
    )
    assert r.status_code == 422 and r.json()["code"] == "INVALID_AMOUNT"
    r = await client.put(
        f"{url}/expenses",
        headers=bcm["h"],
        json={"items": [{"category": "court", "label": "x", "amount": -1}]},
    )
    assert r.status_code == 422
    # a member may not edit costs
    r = await client.put(f"{url}/expenses", headers=cn["h"], json={"items": []})
    assert r.status_code == 200  # chairman can
    member = await fast_user(sessionmaker, "Hải Nam")
    await add_to_club(sessionmaker, club_id, member["id"])
    r = await client.put(f"{url}/expenses", headers=member["h"], json={"items": []})
    assert r.status_code == 403
    await client.put(
        f"{url}/expenses", headers=bcm["h"], json={"items": CANON_EXPENSES, "fund_subsidy": 150_000}
    )
    # 7 people check in → 75.000, collected 525.000, surplus 5.000 (UC-05-09 AC2)
    users = [await fast_user(sessionmaker, f"Người {i}") for i in range(7)]
    regs = []
    for u in users:
        await add_to_club(sessionmaker, club_id, u["id"])
        regs.append((await register(client, u["h"], j["id"])).json())
    await set_session(
        sessionmaker,
        j["id"],
        start_at=utcnow() + timedelta(minutes=20),
        end_at=utcnow() + timedelta(hours=2),
        registration_closes_at=utcnow(),
    )
    for reg in regs:
        r = await client.post(f"{url}/registrations/{reg['id']}/check-in", headers=bcm["h"])
        assert r.status_code == 200, r.text
    p = (await client.get(f"{url}/settlement/preview", headers=users[0]["h"])).json()
    assert p["basis"] == "checked_in" and p["chargeable_count"] == 7
    assert (p["per_head"], p["collected"], p["remainder_to_fund"]) == (75_000, 525_000, 5_000)
    assert p["fund_covers"] == 145_000
    # the 8th person checks in → back to 65.000, no surplus (UC-05-09 AC1)
    late = await fast_user(sessionmaker, "Người 8")
    await add_to_club(sessionmaker, club_id, late["id"])
    reg8 = (await register(client, bcm["h"], j["id"], {"user_id": late["id"]})).json()
    await client.post(f"{url}/registrations/{reg8['id']}/check-in", headers=bcm["h"])
    p = (await client.get(f"{url}/settlement/preview", headers=late["h"])).json()
    assert (p["chargeable_count"], p["per_head"], p["remainder_to_fund"]) == (8, 65_000, 0)


async def test_estimate_from_venue_prices_without_expenses(client, sessionmaker):
    """No expenses yet: estimate from CANON prices (peak 17–22h at Tân Phong 120.000/h)."""
    club_id, _, bcm = await _club(client, sessionmaker)
    d = local_date(utcnow()) + timedelta(days=2)
    start = datetime.combine(d, datetime.min.time(), VN_TZ).replace(hour=19, minute=30)
    j = await new_session(client, sessionmaker, bcm["h"], club_id, start=start)
    # 2 courts × (2 h × 120.000) = 480.000 / 8 = 60.000
    assert j["est_fee_per_head"] == 60_000
    assert isinstance(date.fromisoformat(j["occurrence_date"]), date)
