"""F07 booking (UC-07-03/04): availability grid, quote, holds with the EXCLUDE constraint, lazy
expiry, confirm / cancel, my bookings, session from a hold, jobs."""

import asyncio
import uuid
from datetime import date, datetime, timedelta

from sqlalchemy import select, update

from app.core.db import utcnow
from app.models import Booking, SessionCourt
from app.services.sessions.rules import VN_TZ
from app.workers.jobs.venues import expire_booking_holds
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import (
    KY_HOA,
    TAN_PHONG,
    court_ids,
    fast_user,
    idem,
    seed_venues,
    set_standing,
)

API = "/api/v1"


def day(offset: int = 1) -> date:
    return (utcnow().astimezone(VN_TZ) + timedelta(days=offset)).date()


def at(d: date, hhmm: str) -> str:
    h, m = hhmm.split(":")
    return datetime(d.year, d.month, d.day, int(h), int(m), tzinfo=VN_TZ).isoformat()


async def court(sm, name: str = "Sân 2", venue: str = TAN_PHONG) -> str:
    return (await court_ids(sm, venue, (name,)))[0]


def item(cid: str, d: date, a: str, b: str) -> dict[str, str]:
    return {"court_id": cid, "start_at": at(d, a), "end_at": at(d, b)}


async def hold(client, h, *items, **extra):
    return await client.post(
        f"{API}/bookings", headers=idem(h), json={"items": list(items), **extra}
    )


async def test_availability_grid_and_non_partner(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker, "Tuấn Kiệt")
    d = day()
    r = await client.get(
        f"{API}/venues/{TAN_PHONG}/availability",
        headers=u["h"],
        params={"date": d.isoformat(), "days": 2},
    )
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["hold_minutes"] == 10 and len(j["days"]) == 2
    day0 = j["days"][0]
    assert day0["open"] == "05:00" and day0["close"] == "23:00"
    assert [c["name"] for c in day0["courts"]] == [f"Sân {n}" for n in range(1, 7)]
    slots = day0["courts"][1]["slots"]
    assert len(slots) == 36 and all(s["status"] == "free" for s in slots)
    by = {
        datetime.fromisoformat(s["start_at"]).astimezone(VN_TZ).strftime("%H:%M"): s for s in slots
    }
    assert by["16:30"] == {**by["16:30"], "is_peak": False, "price": 45_000}
    assert by["20:00"]["is_peak"] and by["20:00"]["price"] == 60_000
    assert by["21:30"]["is_peak"]  # Tân Phong peak runs to 22:00 (CANON)
    assert not by["22:00"]["is_peak"] and by["22:00"]["price"] == 45_000
    assert day0["free_count"] == 6 * 36
    r = await client.get(f"{API}/venues/{KY_HOA}/availability", headers=u["h"])
    assert r.status_code == 409 and r.json()["code"] == "VENUE_NOT_BOOKABLE"
    r = await client.get(
        f"{API}/venues/{TAN_PHONG}/availability", headers=u["h"], params={"days": 8}
    )
    assert r.status_code == 422
    # venue detail: today's price table + free courts tonight
    j = (await client.get(f"{API}/venues/{TAN_PHONG}", headers=u["h"])).json()
    assert [
        (p["start_time"], p["end_time"], p["price_per_hour"], p["is_peak"])
        for p in j["pricing_today"]
    ] == [
        ("05:00", "17:00", 90_000, False),
        ("17:00", "22:00", 120_000, True),
        ("22:00", "23:00", 90_000, False),
    ]
    assert j["is_partner"] and j["bookmarked"] is False and j["rating_avg"] == 4.7


async def test_quote_examples_and_slot_errors(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker)
    d = day()
    c2, c5 = await court(sessionmaker, "Sân 2"), await court(sessionmaker, "Sân 5")
    c3, c4 = await court(sessionmaker, "Sân 3"), await court(sessionmaker, "Sân 4")

    async def q(*items):
        return await client.post(
            f"{API}/bookings/quote", headers=u["h"], json={"items": list(items)}
        )

    r = await q(item(c2, d, "20:00", "21:00"))
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["price_total"] == 120_000 and j["items"][0]["peak_minutes"] == 60
    assert (await q(item(c5, d, "16:00", "17:00"))).json()["price_total"] == 90_000
    assert (await q(item(c2, d, "16:30", "17:30"))).json()["price_total"] == 105_000
    assert (await q(item(c2, d, "21:30", "23:00"))).json()["price_total"] == 150_000
    two = await q(item(c3, d, "20:30", "22:30"), item(c4, d, "20:30", "22:30"))
    assert two.json()["price_total"] == 450_000
    r = await q(item(c2, d, "20:15", "21:00"))
    assert r.status_code == 422 and r.json()["code"] == "INVALID_SLOT"
    r = await q(item(c2, d, "04:30", "05:30"))
    assert r.status_code == 422 and r.json()["code"] == "SLOT_OUTSIDE_OPEN_HOURS"
    r = await q(item(c2, d, "22:30", "23:30"))
    assert r.json()["code"] == "SLOT_OUTSIDE_OPEN_HOURS"
    r = await q(item(c2, d, "17:00", "20:30"))
    assert r.status_code == 422 and r.json()["code"] == "BOOKING_TOO_LONG"
    r = await q(item(c2, d, "17:00", "18:00"), item(c2, d, "19:00", "20:00"))
    assert r.json()["code"] == "INVALID_SLOT"
    ky = await court(sessionmaker, "Sân 1", KY_HOA)
    r = await q(item(ky, d, "17:00", "18:00"))
    assert r.status_code == 409 and r.json()["code"] == "VENUE_NOT_BOOKABLE"


async def test_hold_conflict_touching_and_lazy_expiry(client, sessionmaker):
    """AC UC-07-03: hold 120.000 for 10 min; overlap → 409; lapsed hold frees the slot."""
    await seed_venues(sessionmaker)
    a = await fast_user(sessionmaker, "Tuấn Kiệt")
    b = await fast_user(sessionmaker, "Bích Phương")
    d = day()
    c2 = await court(sessionmaker)
    r = await hold(client, a["h"], item(c2, d, "20:00", "21:00"))
    assert r.status_code == 201, r.text
    g = r.json()
    assert g["status"] == "held" and g["price_total"] == 120_000
    left = datetime.fromisoformat(g["hold_expires_at"]) - datetime.fromisoformat(g["server_now"])
    assert timedelta(minutes=9) < left <= timedelta(minutes=10)
    bid = g["items"][0]["id"]
    r = await hold(client, b["h"], item(c2, d, "20:30", "21:30"))
    assert r.status_code == 409 and r.json()["code"] == "COURT_UNAVAILABLE"
    det = r.json()["details"]
    assert det["court_id"] == c2 and len(det["conflicts"]) == 1
    assert datetime.fromisoformat(det["conflicts"][0]["start_at"]) == datetime.fromisoformat(
        at(d, "20:00")
    )
    # half open: 21:00 touching 21:00 is fine
    assert (await hold(client, b["h"], item(c2, d, "21:00", "22:00"))).status_code == 201
    # the grid shows A's slot as booked for B and as mine for A
    grid = (
        await client.get(
            f"{API}/venues/{TAN_PHONG}/availability", headers=a["h"], params={"date": d.isoformat()}
        )
    ).json()["days"][0]["courts"][1]["slots"]
    s20 = next(
        s
        for s in grid
        if datetime.fromisoformat(s["start_at"]) == datetime.fromisoformat(at(d, "20:00"))
    )
    assert s20["status"] == "booked" and s20["mine"] and s20["booking_id"] == bid
    grid_b = (
        await client.get(
            f"{API}/venues/{TAN_PHONG}/availability", headers=b["h"], params={"date": d.isoformat()}
        )
    ).json()["days"][0]["courts"][1]["slots"]
    s20b = next(s for s in grid_b if s["start_at"] == s20["start_at"])
    assert s20b["status"] == "booked" and not s20b["mine"] and s20b["booking_id"] is None
    # A's hold lapsed 1 minute ago, the job did not run: B takes the exact slot
    async with sessionmaker() as s:
        await s.execute(
            update(Booking)
            .where(Booking.id == uuid.UUID(bid))
            .values(hold_expires_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    r = await hold(client, b["h"], item(c2, d, "20:00", "21:00"))
    assert r.status_code == 201, r.text
    async with sessionmaker() as s:
        assert (await s.get(Booking, uuid.UUID(bid))).status == "expired"


async def test_idempotency_hold_limit_and_past(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker)
    d = day()
    c = [await court(sessionmaker, f"Sân {n}") for n in range(1, 6)]
    h = idem(u["h"], "key-1")
    body = {"items": [item(c[0], d, "08:00", "09:00")]}
    r1 = await client.post(f"{API}/bookings", headers=h, json=body)
    r2 = await client.post(f"{API}/bookings", headers=h, json=body)
    assert (
        r1.status_code == r2.status_code == 201 and r1.json()["group_id"] == r2.json()["group_id"]
    )
    r = await client.post(f"{API}/bookings", headers=u["h"], json=body)
    assert r.status_code == 422 and r.json()["code"] == "IDEMPOTENCY_KEY_REQUIRED"
    # one hold of two courts counts once (BR-07-10 is per hold)
    assert (
        await hold(client, u["h"], item(c[1], d, "08:00", "09:00"), item(c[2], d, "08:00", "09:00"))
    ).status_code == 201
    assert (await hold(client, u["h"], item(c[3], d, "08:00", "09:00"))).status_code == 201
    r = await hold(client, u["h"], item(c[4], d, "08:00", "09:00"))
    assert r.status_code == 429 and r.json()["code"] == "HOLD_LIMIT_REACHED"
    r = await hold(client, u["h"], item(c[4], day(-1), "08:00", "09:00"))
    assert r.status_code == 422 and r.json()["code"] == "BOOKING_IN_PAST"
    # PRICE_CHANGED when the quoted total differs
    v = await fast_user(sessionmaker)
    r = await hold(client, v["h"], item(c[4], d, "10:00", "11:00"), expected_total=1)
    assert r.status_code == 409 and r.json()["code"] == "PRICE_CHANGED"
    assert r.json()["details"]["price_total"] == 90_000


async def test_concurrent_holds_only_one_wins(client, sessionmaker):
    """§9: parallel requests on one slot → exactly one ``held``."""
    await seed_venues(sessionmaker)
    users = [await fast_user(sessionmaker, f"P{i}") for i in range(8)]
    d = day()
    c = await court(sessionmaker, "Sân 6")
    rs = await asyncio.gather(*(hold(client, u["h"], item(c, d, "19:00", "20:00")) for u in users))
    codes = sorted(r.status_code for r in rs)
    assert codes.count(201) == 1 and codes.count(409) == 7, [r.text for r in rs]
    async with sessionmaker() as s:
        live = (
            await s.scalars(select(Booking).where(Booking.status.in_(("held", "confirmed"))))
        ).all()
        assert len(live) == 1


async def test_confirm_cancel_and_my_bookings(client, sessionmaker):
    await seed_venues(sessionmaker)
    a = await fast_user(sessionmaker, "Tuấn Kiệt")
    b = await fast_user(sessionmaker, "Người Khác")
    d = day()
    c1, c2 = await court(sessionmaker, "Sân 1"), await court(sessionmaker, "Sân 2")
    g = (
        await hold(client, a["h"], item(c1, d, "18:00", "19:00"), item(c2, d, "18:00", "19:00"))
    ).json()
    bid = g["items"][0]["id"]
    r = await client.post(f"{API}/bookings/{bid}/confirm", headers=b["h"])
    assert r.status_code == 403
    r = await client.post(f"{API}/bookings/{bid}/confirm", headers=a["h"])
    assert r.status_code == 200 and r.json()["status"] == "confirmed"
    assert all(
        i["status"] == "confirmed" and i["hold_expires_at"] is None for i in r.json()["items"]
    )
    # second confirm is a no-op
    assert (await client.post(f"{API}/bookings/{bid}/confirm", headers=a["h"])).status_code == 200
    # expired hold → 410
    g2 = (await hold(client, a["h"], item(c1, d, "06:00", "07:00"))).json()
    async with sessionmaker() as s:
        await s.execute(
            update(Booking)
            .where(Booking.group_id == uuid.UUID(g2["group_id"]))
            .values(hold_expires_at=utcnow() - timedelta(seconds=1))
        )
        await s.commit()
    r = await client.post(f"{API}/bookings/{g2['items'][0]['id']}/confirm", headers=a["h"])
    assert r.status_code == 410 and r.json()["code"] == "BOOKING_EXPIRED"
    # cancel the confirmed pair → slots free again
    assert (await client.delete(f"{API}/bookings/{bid}", headers=b["h"])).status_code == 403
    r = await client.delete(f"{API}/bookings/{bid}", headers=a["h"])
    assert r.status_code == 200 and r.json()["status"] == "cancelled"
    assert (await hold(client, b["h"], item(c1, d, "18:00", "19:00"))).status_code == 201
    mine = (await client.get(f"{API}/me/bookings", headers=a["h"])).json()
    assert sorted(m["status"] for m in mine) == ["cancelled", "cancelled", "expired"]
    assert mine[0]["venue_name"] == "Sân Cầu Lông Tân Phong"
    up = (
        await client.get(f"{API}/me/bookings", headers=b["h"], params={"status": "upcoming"})
    ).json()
    assert len(up) == 1 and up[0]["court_name"] == "Sân 1" and up[0]["price_total"] == 120_000
    r = await client.get(f"{API}/bookings/{up[0]['id']}", headers=a["h"])
    assert r.status_code == 404


async def test_club_booking_permissions(client, sessionmaker):
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    bcm = await fast_user(sessionmaker, "Tuấn Kiệt")
    tv = await fast_user(sessionmaker, "Thu Hà")
    await add_to_club(sessionmaker, club_id, bcm["id"], role="pro_committee")
    await add_to_club(sessionmaker, club_id, tv["id"])
    d = day()
    c = await court(sessionmaker, "Sân 3")
    r = await hold(client, tv["h"], item(c, d, "19:00", "20:00"), club_id=str(club_id))
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    await set_standing(sessionmaker, club_id, bcm["id"], "restricted")
    r = await hold(client, bcm["h"], item(c, d, "19:00", "20:00"), club_id=str(club_id))
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_RESTRICTED"
    await set_standing(sessionmaker, club_id, bcm["id"], "good")
    r = await hold(client, bcm["h"], item(c, d, "19:00", "20:00"), club_id=str(club_id))
    assert r.status_code == 201 and r.json()["items"][0]["club_name"] == "CLB Smashers Q7"
    # the chairman (also booking.create in the club) may cancel the club's hold
    r = await client.delete(f"{API}/bookings/{r.json()['items'][0]['id']}", headers=cn["h"])
    assert r.status_code == 200 and r.json()["status"] == "cancelled"


async def test_session_from_hold(client, sessionmaker):
    """AC UC-07-04: booking confirmed + session_courts.booking_id; expired → 410, no session."""
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    bcm = await fast_user(sessionmaker, "Tuấn Kiệt")
    await add_to_club(sessionmaker, club_id, bcm["id"], role="pro_committee")
    d = day()
    c2 = await court(sessionmaker)
    g = (await hold(client, bcm["h"], item(c2, d, "20:00", "21:00"), club_id=str(club_id))).json()
    bid = g["items"][0]["id"]
    body = {
        "title": "Giao lưu tối",
        "venue_id": TAN_PHONG,
        "court_ids": [c2],
        "start_at": at(d, "20:00"),
        "end_at": at(d, "21:00"),
        "capacity": 4,
        "booking_ids": [bid],
        "expenses": [{"category": "court", "label": "Tiền sân", "amount": g["price_total"]}],
    }
    other = await fast_user(sessionmaker, "Lạ")
    await add_to_club(sessionmaker, club_id, other["id"], role="pro_committee")
    r = await client.post(f"{API}/clubs/{club_id}/sessions", headers=other["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(f"{API}/clubs/{club_id}/sessions", headers=bcm["h"], json=body)
    assert r.status_code == 201, r.text
    sid = r.json()["id"]
    async with sessionmaker() as s:
        b = await s.get(Booking, uuid.UUID(bid))
        assert b.status == "confirmed" and str(b.session_id) == sid and b.hold_expires_at is None
        sc = await s.scalar(select(SessionCourt).where(SessionCourt.session_id == uuid.UUID(sid)))
        assert str(sc.booking_id) == bid
    r = await client.delete(f"{API}/bookings/{bid}", headers=bcm["h"])
    assert r.status_code == 409 and r.json()["code"] == "BOOKING_LINKED_TO_SESSION"
    r = await client.post(f"{API}/sessions/{sid}/cancel", headers=bcm["h"], json={"reason": "Mưa"})
    assert r.status_code == 200, r.text
    async with sessionmaker() as s:
        b = await s.get(Booking, uuid.UUID(bid))
        assert b.status == "cancelled" and b.session_id is None
    # expired hold
    g = (await hold(client, bcm["h"], item(c2, d, "18:00", "19:00"), club_id=str(club_id))).json()
    async with sessionmaker() as s:
        await s.execute(
            update(Booking)
            .where(Booking.group_id == uuid.UUID(g["group_id"]))
            .values(hold_expires_at=utcnow() - timedelta(seconds=5))
        )
        await s.commit()
    body2 = {
        **body,
        "start_at": at(d, "18:00"),
        "end_at": at(d, "19:00"),
        "booking_ids": [g["items"][0]["id"]],
    }
    r = await client.post(f"{API}/clubs/{club_id}/sessions", headers=bcm["h"], json=body2)
    assert r.status_code == 410 and r.json()["code"] == "BOOKING_EXPIRED"
    sessions = (await client.get(f"{API}/clubs/{club_id}/sessions", headers=bcm["h"])).json()
    assert [x["id"] for x in sessions] == [sid]


async def test_expiry_job(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker)
    d = day()
    c = await court(sessionmaker)
    g = (await hold(client, u["h"], item(c, d, "09:00", "10:00"))).json()
    assert await expire_booking_holds(sessionmaker) == 0
    n = await expire_booking_holds(sessionmaker, now=utcnow() + timedelta(minutes=11))
    assert n == 1
    async with sessionmaker() as s:
        b = await s.get(Booking, uuid.UUID(g["items"][0]["id"]))
        assert b.status == "expired"
