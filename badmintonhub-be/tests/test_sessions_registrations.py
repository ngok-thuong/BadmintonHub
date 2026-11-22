"""F05 registrations: check order (BR-05-10), waitlist + promotion, cancel fees, approvals,
BCM roster, check-in (§10 UC-05-05…08, UC-05-12) and the I-04 concurrency guarantee."""

import asyncio
import uuid
from datetime import timedelta

from sqlalchemy import func, select

from app.core.db import utcnow
from app.models import AuditLog, SessionRegistration
from app.services.rbac.audit import AuditActor
from app.services.sessions.registrations import RegistrationService, qr_bucket, qr_token
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import (
    fast_user,
    idem,
    new_session,
    register,
    seed_venues,
    set_session,
    set_standing,
)


async def _setup(client, sm, **session_over):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    bcm = await fast_user(sm, "Tuấn Kiệt", 1350)
    await add_to_club(sm, club_id, bcm["id"], role="pro_committee")
    j = await new_session(client, sm, bcm["h"], club_id, **session_over)
    return club_id, cn, bcm, j


async def _members(sm, club_id, n, prefix="Người"):
    out = []
    for i in range(n):
        u = await fast_user(sm, f"{prefix} {i + 1}")
        await add_to_club(sm, club_id, u["id"])
        out.append(u)
    return out


async def test_register_lowest_slot_full_and_waitlist(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    users = await _members(sessionmaker, club_id, 13)
    slots = []
    for u in users[:8]:
        r = await register(client, u["h"], j["id"])
        assert r.status_code == 201, r.text
        slots.append(r.json()["slot_no"])
    assert slots == list(range(1, 9))
    d = (await client.get(f"/api/v1/sessions/{j['id']}", headers=cn["h"])).json()
    assert d["status"] == "full" and d["slots_left"] == 0  # BR-05-07
    for pos, u in enumerate(users[8:12], start=1):
        r = await register(client, u["h"], j["id"])
        assert r.json()["status"] == "waitlisted" and r.json()["waitlist_pos"] == pos
    # UC-05-06 AC1: 8/8 + 4/4 → WAITLIST_FULL
    r = await register(client, users[12]["h"], j["id"])
    assert r.status_code == 409 and r.json()["code"] == "WAITLIST_FULL"
    # duplicate → ALREADY_REGISTERED (E5)
    r = await register(client, users[0]["h"], j["id"])
    assert r.status_code == 409 and r.json()["code"] == "ALREADY_REGISTERED"


async def test_session_full_without_waitlist(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker, capacity=4, allow_waitlist=False)
    users = await _members(sessionmaker, club_id, 5)
    for u in users[:4]:
        assert (await register(client, u["h"], j["id"])).status_code == 201
    r = await register(client, users[4]["h"], j["id"])
    assert r.status_code == 409 and r.json()["code"] == "SESSION_FULL"
    assert r.json()["details"]["waitlist_available"] is False


async def test_check_order_closed_audience_elo_restricted(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    guest = await fast_user(sessionmaker, "Phúc An", 1385)
    # (3) members-only
    r = await register(client, guest["h"], j["id"])
    assert r.status_code == 403 and r.json()["code"] == "SESSION_MEMBERS_ONLY"
    await client.patch(
        f"/api/v1/sessions/{j['id']}",
        headers=bcm["h"],
        json={"audience": "members_and_guests", "elo_min": 1250, "elo_max": 1650},
    )
    # (4) Elo only for guests (UC-05-05 AC2)
    weak = await fast_user(sessionmaker, "Khách Yếu", 1000)
    r = await register(client, weak["h"], j["id"])
    assert r.status_code == 422 and r.json()["code"] == "ELO_OUT_OF_RANGE"
    assert r.json()["details"] == {"rating": 1000, "min": 1250, "max": 1650}
    weak_member = await fast_user(sessionmaker, "Thành Viên Yếu", 1000)
    await add_to_club(sessionmaker, club_id, weak_member["id"])
    assert (await register(client, weak_member["h"], j["id"])).status_code == 201  # BR-05-11
    assert (await register(client, guest["h"], j["id"])).json()["is_guest"] is True
    # (5) restricted member (UC-05-05 AC3)
    debtor = await fast_user(sessionmaker, "Lê Quốc Anh")
    await add_to_club(sessionmaker, club_id, debtor["id"])
    await set_standing(sessionmaker, club_id, debtor["id"], "restricted")
    r = await register(client, debtor["h"], j["id"])
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_RESTRICTED"
    # (2) after the deadline (UC-05-05 AC4) — checked before audience / Elo
    await set_session(sessionmaker, j["id"], registration_closes_at=utcnow() - timedelta(minutes=1))
    r = await register(client, weak["h"], j["id"])
    assert r.status_code == 409 and r.json()["code"] == "REGISTRATION_CLOSED"


async def test_guest_pending_approval_then_approve_reject(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(
        client, sessionmaker, audience="members_and_guests", guests_need_approval=True
    )
    g1 = await fast_user(sessionmaker, "Khách Một")
    g2 = await fast_user(sessionmaker, "Khách Hai")
    r1 = (await register(client, g1["h"], j["id"])).json()
    r2 = (await register(client, g2["h"], j["id"])).json()
    assert r1["status"] == "pending_approval" and r1["slot_no"] is None
    base = f"/api/v1/sessions/{j['id']}/registrations"
    member = (await _members(sessionmaker, club_id, 1))[0]
    r = await client.post(f"{base}/{r1['id']}/approve", headers=member["h"])
    assert r.status_code == 403
    r = await client.post(f"{base}/{r1['id']}/approve", headers=bcm["h"])
    assert r.status_code == 200 and r.json()["status"] == "registered" and r.json()["slot_no"] == 1
    r = await client.post(f"{base}/{r2['id']}/reject", headers=bcm["h"], json={"reason": "đủ"})
    assert r.json()["status"] == "cancelled"
    async with sessionmaker() as s:
        acts = set(
            (
                await s.scalars(
                    select(AuditLog.action).where(AuditLog.action.like("session.guest.%"))
                )
            ).all()
        )
    assert acts == {"session.guest.approve", "session.guest.reject"}


async def test_cancel_promotes_head_of_waitlist_and_compacts(client, sessionmaker):
    """UC-05-06 AC2: [A #1, B #2], slot #4 cancels → A gets #4, B becomes #1."""
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    users = await _members(sessionmaker, club_id, 10)
    for u in users:
        await register(client, u["h"], j["id"])
    a, b = users[8], users[9]
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[3]["h"])
    assert r.status_code == 200 and r.json()["status"] == "cancelled"
    assert r.json()["cancel_fee_waived"] is True  # 8 h before: free (UC-05-07 AC1)
    regs = {
        x["user_id"]: x
        for x in (
            await client.get(f"/api/v1/sessions/{j['id']}/registrations", headers=cn["h"])
        ).json()
    }
    assert regs[a["id"]]["status"] == "registered" and regs[a["id"]]["slot_no"] == 4
    assert regs[a["id"]]["promoted_at"] is not None
    assert regs[b["id"]]["status"] == "waitlisted" and regs[b["id"]]["waitlist_pos"] == 1
    d = (await client.get(f"/api/v1/sessions/{j['id']}", headers=cn["h"])).json()
    assert d["status"] == "full" and d["waitlist_count"] == 1
    # leaving the waitlist is free and compacts; not registered → NOT_REGISTERED
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=b["h"])
    assert r.json()["cancel_fee_waived"] is True
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=b["h"])
    assert r.status_code == 404 and r.json()["code"] == "NOT_REGISTERED"


async def test_late_cancel_fee_and_waiver_when_replaced(client, sessionmaker):
    """UC-05-07 AC2/AC3: late cancel without a replacement keeps the fee, with one it is
    waived (BR-05-16)."""
    club_id, cn, bcm, j = await _setup(client, sessionmaker, start=utcnow() + timedelta(hours=2))
    await set_session(sessionmaker, j["id"], registration_closes_at=utcnow() + timedelta(hours=2))
    users = await _members(sessionmaker, club_id, 9)
    for u in users[:8]:
        await register(client, u["h"], j["id"])
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[0]["h"])
    assert r.json()["cancel_fee_waived"] is False  # 2 h before, nobody waiting
    await register(client, users[0]["h"], j["id"])  # takes the free slot back
    await register(client, users[8]["h"], j["id"])  # waitlist #1
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[1]["h"])
    assert r.json()["cancel_fee_waived"] is True
    # BR-05-17: promoted late → free cancel within 30′
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[8]["h"])
    assert r.json()["cancel_fee_waived"] is True
    # after start → CANCEL_TOO_LATE
    await set_session(sessionmaker, j["id"], start_at=utcnow() - timedelta(minutes=1))
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[2]["h"])
    assert r.status_code == 409 and r.json()["code"] == "CANCEL_TOO_LATE"


async def test_no_promotion_in_last_30_minutes(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker, capacity=4)
    users = await _members(sessionmaker, club_id, 5)
    for u in users:
        await register(client, u["h"], j["id"])
    await set_session(sessionmaker, j["id"], start_at=utcnow() + timedelta(minutes=20))
    await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[0]["h"])
    regs = (await client.get(f"/api/v1/sessions/{j['id']}/registrations", headers=cn["h"])).json()
    assert [x["status"] for x in regs if x["user_id"] == users[4]["id"]] == ["waitlisted"]


async def test_promotion_skips_restricted_member(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker, capacity=4)
    users = await _members(sessionmaker, club_id, 6)
    for u in users:
        await register(client, u["h"], j["id"])
    await set_standing(sessionmaker, club_id, users[4]["id"], "restricted")
    await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=users[0]["h"])
    async with sessionmaker() as s:
        rows = {
            str(r.user_id): r
            for r in (
                await s.scalars(
                    select(SessionRegistration).where(SessionRegistration.session_id == j["id"])
                )
            ).all()
        }
    assert rows[users[4]["id"]].status == "cancelled" and rows[users[4]["id"]].cancel_reason
    assert rows[users[5]["id"]].status == "registered" and rows[users[5]["id"]].slot_no == 1


async def test_bcm_roster_add_guest_remove_and_mark(client, sessionmaker):
    """UC-05-12 AC1/AC2 + BR-05-29 audit."""
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    users = await _members(sessionmaker, club_id, 8)
    for u in users[:7]:
        await register(client, u["h"], j["id"])
    member = users[7]
    r = await register(client, member["h"], j["id"], {"guest_name": "Anh Tú"})
    assert r.status_code == 403  # members cannot add others
    r = await register(client, bcm["h"], j["id"], {"guest_name": "Anh Tú"})
    assert r.status_code == 201, r.text
    g = r.json()
    assert (g["source"], g["slot_no"], g["is_guest"], g["user_id"]) == ("admin", 8, True, None)
    r = await register(client, bcm["h"], j["id"], {"user_id": member["id"]})
    assert r.status_code == 409 and r.json()["code"] == "SESSION_FULL"
    base = f"/api/v1/sessions/{j['id']}/registrations"
    r = await client.request(
        "DELETE", f"{base}/{g['id']}", headers=bcm["h"], json={"reason": "không đến"}
    )
    assert r.status_code == 200 and r.json()["cancel_fee_waived"] is True
    # restricted member: only with override_reason
    await set_standing(sessionmaker, club_id, member["id"], "restricted")
    r = await register(client, bcm["h"], j["id"], {"user_id": member["id"]})
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_RESTRICTED"
    r = await register(
        client, bcm["h"], j["id"], {"user_id": member["id"], "override_reason": "đã hứa trả"}
    )
    assert r.status_code == 201
    rid = r.json()["id"]
    r = await client.patch(f"{base}/{rid}", headers=bcm["h"], json={"status": "no_show"})
    assert r.status_code == 200 and r.json()["status"] == "no_show"
    async with sessionmaker() as s:
        acts = (
            await s.scalars(
                select(AuditLog.action)
                .where(AuditLog.action.like("session.roster.%"))
                .order_by(AuditLog.seq)
            )
        ).all()
    assert acts == [
        "session.roster.add",
        "session.roster.remove",
        "session.roster.add",
        "session.roster.mark",
    ]


async def test_check_in_window_qr_and_idempotent(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker, start=utcnow() + timedelta(hours=3))
    await register(client, cn["h"], j["id"])
    url = f"/api/v1/sessions/{j['id']}/check-in"
    r = await client.post(url, headers=cn["h"], json={"method": "manual"})
    assert r.status_code == 409 and r.json()["code"] == "CHECKIN_TOO_EARLY"  # UC-05-08 AC2
    await set_session(sessionmaker, j["id"], start_at=utcnow() + timedelta(minutes=30))
    r = await client.post(url, headers=cn["h"], json={"method": "qr", "token": "deadbeef"})
    assert r.status_code == 422 and r.json()["code"] == "CHECKIN_QR_INVALID"
    member = (await _members(sessionmaker, club_id, 1))[0]
    r = await client.get(f"/api/v1/sessions/{j['id']}/check-in-qr", headers=member["h"])
    assert r.status_code == 403
    qr = (await client.get(f"/api/v1/sessions/{j['id']}/check-in-qr", headers=bcm["h"])).json()
    assert qr["rotate_s"] == 30 and qr["payload"].endswith(qr["token"])
    r = await client.post(url, headers=cn["h"], json={"method": "qr", "token": qr["token"]})
    assert r.status_code == 200 and r.json()["already"] is False
    assert r.json()["registration"]["check_in_method"] == "qr"
    r = await client.post(url, headers=cn["h"], json={"method": "qr", "token": qr["token"]})
    assert r.status_code == 200 and r.json()["already"] is True  # E5
    # previous 30 s window still accepted, older ones not
    sid = uuid.UUID(j["id"])
    from app.services.sessions.registrations import qr_valid

    assert qr_valid(sid, qr_token(sid, qr_bucket() - 1))
    assert not qr_valid(sid, qr_token(sid, qr_bucket() - 2))
    # after end → CHECKIN_CLOSED
    other = (await _members(sessionmaker, club_id, 1, "Muộn"))[0]
    await register(client, other["h"], j["id"])
    await set_session(
        sessionmaker,
        j["id"],
        start_at=utcnow() - timedelta(hours=2),
        end_at=utcnow() - timedelta(minutes=1),
    )
    r = await client.post(url, headers=other["h"], json={"method": "manual"})
    assert r.status_code == 409 and r.json()["code"] == "CHECKIN_CLOSED"


async def test_geo_check_in(client, sessionmaker):
    """UC-05-08 AC1/AC3 at Tân Phong (10.7380, 106.7192); no coordinates stored."""
    club_id, cn, bcm, j = await _setup(client, sessionmaker, start=utcnow() + timedelta(minutes=20))
    await set_session(
        sessionmaker, j["id"], registration_closes_at=utcnow() + timedelta(minutes=10)
    )
    far = (await _members(sessionmaker, club_id, 1, "Xa"))[0]
    await register(client, cn["h"], j["id"])
    await register(client, far["h"], j["id"])
    url = f"/api/v1/sessions/{j['id']}/check-in"
    r = await client.post(
        url,
        headers=far["h"],
        json={"method": "geo", "lat": 10.7380, "lng": 106.7305, "accuracy_m": 20},
    )
    assert r.status_code == 422 and r.json()["code"] == "CHECKIN_OUT_OF_RANGE"
    assert 1100 < r.json()["details"]["distance_m"] < 1400
    r = await client.post(
        url,
        headers=cn["h"],
        json={"method": "geo", "lat": 10.73815, "lng": 106.7192, "accuracy_m": 15},
    )
    assert r.status_code == 200 and r.json()["distance_m"] < 50
    assert r.json()["registration"]["check_in_method"] == "geo"


async def test_idempotency_key_replays_registration(client, sessionmaker):
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    h = idem(cn["h"], "k-1")
    r1 = await client.post(f"/api/v1/sessions/{j['id']}/registrations", headers=h, json={})
    r2 = await client.post(f"/api/v1/sessions/{j['id']}/registrations", headers=h, json={})
    assert r1.status_code == r2.status_code == 201 and r1.json() == r2.json()
    r = await client.post(f"/api/v1/sessions/{j['id']}/registrations", headers=cn["h"], json={})
    assert r.status_code == 422 and r.json()["code"] == "IDEMPOTENCY_KEY_REQUIRED"


async def test_concurrent_registrations_never_exceed_capacity(client, sessionmaker):
    """I-04 / UC-05-05 AC1: 24 people hit an 8-slot session (waitlist 4) at once."""
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    users = await _members(sessionmaker, club_id, 24)
    sid = uuid.UUID(j["id"])

    async def one(u):
        async with sessionmaker() as s:
            try:
                res = await RegistrationService(s).register(
                    sid, uuid.UUID(u["id"]), AuditActor(uuid.UUID(u["id"]))
                )
                await s.commit()
                return res.registration.status
            except Exception as e:  # noqa: BLE001
                await s.rollback()
                return getattr(e, "code", repr(e))

    results = await asyncio.gather(*(one(u) for u in users))
    assert results.count("registered") == 8
    assert results.count("waitlisted") == 4
    assert results.count("WAITLIST_FULL") == 12
    async with sessionmaker() as s:
        slots = (
            await s.scalars(
                select(SessionRegistration.slot_no).where(
                    SessionRegistration.session_id == sid,
                    SessionRegistration.status == "registered",
                )
            )
        ).all()
        assert sorted(slots) == list(range(1, 9))
        pos = (
            await s.scalars(
                select(SessionRegistration.waitlist_pos).where(
                    SessionRegistration.session_id == sid,
                    SessionRegistration.status == "waitlisted",
                )
            )
        ).all()
        assert sorted(pos) == [1, 2, 3, 4]


async def test_concurrent_http_registrations_last_slot(client, sessionmaker):
    """Two requests for the last slot through the API: one registered #8, one waitlisted #1."""
    club_id, cn, bcm, j = await _setup(client, sessionmaker)
    users = await _members(sessionmaker, club_id, 9)
    for u in users[:7]:
        await register(client, u["h"], j["id"])
    a, b = await asyncio.gather(
        register(client, users[7]["h"], j["id"]), register(client, users[8]["h"], j["id"])
    )
    got = sorted(
        [
            (a.json()["status"], a.json()["slot_no"] or a.json()["waitlist_pos"]),
            (b.json()["status"], b.json()["slot_no"] or b.json()["waitlist_pos"]),
        ]
    )
    assert got == [("registered", 8), ("waitlisted", 1)]
    async with sessionmaker() as s:
        n = await s.scalar(
            select(func.count()).where(
                SessionRegistration.session_id == j["id"],
                SessionRegistration.status == "registered",
            )
        )
    assert n == 8
