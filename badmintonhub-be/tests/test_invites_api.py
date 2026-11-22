"""F10 invites / QR (§10 UC-10-01…04): session + club codes, settings write-through,
regenerate / revoke, public preview, accept, rate limits."""

import asyncio
import uuid
from datetime import datetime, timedelta

from sqlalchemy import func, select

from app.core.db import utcnow
from app.models import (
    AuditLog,
    ClubJoinRequest,
    ClubMember,
    Invite,
    InviteRedemption,
    Session,
    SessionRegistration,
)
from app.services.sessions.rules import VN_TZ, local_date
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

EXPENSES = [
    {"category": "court", "label": "Tiền sân", "amount": 480_000},
    {"category": "shuttle", "label": "Cầu", "amount": 150_000},
    {"category": "water", "label": "Nước", "amount": 40_000},
]


async def _setup(client, sm, **over):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    bcm = await fast_user(sm, "Tuấn Kiệt", 1350)
    await add_to_club(sm, club_id, bcm["id"], role="pro_committee")
    over.setdefault("audience", "members_and_guests")
    over.setdefault("elo_min", 1250)
    over.setdefault("elo_max", 1650)
    j = await new_session(
        client, sm, cn["h"], club_id, expenses=EXPENSES, fund_subsidy=150_000, **over
    )
    inv = (await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=cn["h"])).json()
    return club_id, cn, bcm, j, inv


async def _members(sm, club_id, n):
    out = []
    for i in range(n):
        u = await fast_user(sm, f"Người {i + 1}")
        await add_to_club(sm, club_id, u["id"])
        out.append(u)
    return out


async def _accept(client, h, code, body=None):
    return await client.post(f"/api/v1/invites/{code}/accept", headers=idem(h), json=body or {})


async def test_session_invite_permissions_and_shape(client, sessionmaker):
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    assert inv["status"] == "active" and inv["target_type"] == "session"
    assert inv["link"] == f"https://smashclub.app/s/{inv['code']}" == inv["qr_content"]
    assert inv["capacity"] == 8 and inv["slots_left"] == 8
    assert (inv["audience"], inv["elo_min"], inv["elo_max"]) == ("members_and_guests", 1250, 1650)
    # UC-10-01 AC3: a member who did not create the session
    hai_nam = (await _members(sessionmaker, club_id, 1))[0]
    r = await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=hai_nam["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # BCM sees every session code of the club
    r = await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=bcm["h"])
    assert r.status_code == 200 and r.json()["code"] == inv["code"]


async def test_series_day_codes(client, sessionmaker):
    """UC-10-01 AC2: each day of a series has its own code with occurrence_date."""
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"])
    today = local_date(utcnow())
    first = today + timedelta(days=(3 - today.weekday()) % 7 or 7)
    start = datetime.combine(first, datetime.min.time(), VN_TZ).replace(hour=19, minute=30)
    j = await new_session(
        client, sessionmaker, cn["h"], club_id, start=start, rrule="FREQ=WEEKLY;BYDAY=TH,SA"
    )
    sat = first + timedelta(days=2)
    a = (await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=cn["h"])).json()
    b = (
        await client.get(
            f"/api/v1/sessions/{j['id']}/invite", headers=cn["h"], params={"date": sat.isoformat()}
        )
    ).json()
    assert a["code"] != b["code"] and b["occurrence_date"] == sat.isoformat()
    assert a["occurrence_date"] == first.isoformat()


async def test_settings_write_through_and_validation(client, sessionmaker):
    """BR-10-09 + UC-10-03 AC3."""
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    url = f"/api/v1/invites/{inv['id']}"
    r = await client.patch(url, headers=cn["h"], json={"elo_min": 1700, "elo_max": 1250})
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await client.patch(url, headers=cn["h"], json={"elo_min": 1700})  # merged with 1650
    assert r.status_code == 422
    start = datetime.fromisoformat(j["start_at"])
    r = await client.patch(
        url, headers=cn["h"], json={"expires_at": (start + timedelta(minutes=1)).isoformat()}
    )
    assert r.status_code == 422  # E2
    new_close = start - timedelta(minutes=30)
    r = await client.patch(
        url,
        headers=cn["h"],
        json={
            "audience": "club_members",
            "elo_min": 1300,
            "expires_at": new_close.isoformat(),
            "allow_waitlist": False,
            "requires_approval": True,
        },
    )
    assert r.status_code == 200, r.text
    o = r.json()
    assert (o["audience"], o["elo_min"], o["requires_approval"]) == ("club_members", 1300, True)
    assert datetime.fromisoformat(o["expires_at"]) == new_close
    d = (await client.get(f"/api/v1/sessions/{j['id']}", headers=cn["h"])).json()
    assert d["audience"] == "club_members" and d["elo_min"] == 1300
    assert d["allow_waitlist"] is False and d["guests_need_approval"] is True
    assert datetime.fromisoformat(d["registration_closes_at"]) == new_close
    # and the other way round: PATCH /sessions writes into the code
    await client.patch(f"/api/v1/sessions/{j['id']}", headers=cn["h"], json={"elo_max": 1600})
    o = (await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=cn["h"])).json()
    assert o["elo_max"] == 1600
    async with sessionmaker() as s:
        n = await s.scalar(select(func.count()).where(AuditLog.action == "invite.settings.change"))
    assert n == 1


async def test_regenerate_keeps_registrations_and_old_code_410(client, sessionmaker):
    """UC-10-03 AC1/AC2."""
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    van_duc = (await _members(sessionmaker, club_id, 1))[0]
    r = await _accept(client, van_duc["h"], inv["code"])
    assert r.status_code == 200 and r.json()["result"] == "registered"
    r = await client.post(f"/api/v1/invites/{inv['id']}:regenerate", headers=cn["h"])
    assert r.status_code == 200, r.text
    new = r.json()
    assert new["code"] != inv["code"] and new["status"] == "active"
    assert (new["audience"], new["elo_min"], new["elo_max"], new["uses"]) == (
        inv["audience"],
        inv["elo_min"],
        inv["elo_max"],
        0,
    )
    r = await client.get(f"/api/v1/invites/{inv['code']}")
    assert r.status_code == 410 and r.json()["code"] == "INVITE_EXPIRED"
    assert r.json()["details"]["reason"] == "revoked"
    regs = (await client.get(f"/api/v1/sessions/{j['id']}/registrations", headers=cn["h"])).json()
    assert [x["status"] for x in regs] == ["registered"]
    r = await client.post(f"/api/v1/invites/{inv['id']}:regenerate", headers=cn["h"])
    assert r.status_code == 410
    async with sessionmaker() as s:
        row = await s.scalar(select(AuditLog).where(AuditLog.action == "invite.regenerate"))
    assert row is not None and row.before["code"] == inv["code"]
    assert row.after["code"] == new["code"]
    # revoke
    r = await client.delete(f"/api/v1/invites/{new['id']}", headers=cn["h"])
    assert r.status_code == 204
    r = await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=cn["h"])
    assert r.status_code == 404
    r = await client.post(f"/api/v1/sessions/{j['id']}/invites", headers=cn["h"], json={})
    assert r.status_code == 201 and r.json()["status"] == "active"


async def test_public_preview_minimal_and_scans(client, sessionmaker):
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    for u in await _members(sessionmaker, club_id, 7):
        await register(client, u["h"], j["id"])
    r = await client.get(f"/api/v1/invites/{inv['code'].lower()[:3]} {inv['code'][3:]}")
    assert r.status_code == 200, r.text  # BR-10-19 normalisation
    p = r.json()
    assert p["code"] == inv["code"] and p["target_type"] == "session" and p["me"] is None
    sp = p["session"]
    assert sp["club"] == "CLB Smashers Q7" and sp["slots_left"] == 1 and sp["capacity"] == 8
    assert sp["est_fee"] == 65_000 and sp["guest_elo"] == [1250, 1650]
    assert sp["venue"] == "Sân Tân Phong · sân 3 & 4"
    assert p["inviter"] == {"name": "Minh Hoàng", "role": "chairman"}
    assert "registrations" not in sp and "phone" not in str(p)
    # scans: once per IP per 10 minutes for anonymous, separately for a logged-in user
    await client.get(f"/api/v1/invites/{inv['code']}")
    guest = await fast_user(sessionmaker, "Gia Bảo", 1380)
    r = await client.get(f"/api/v1/invites/{inv['code']}", headers=guest["h"])
    assert r.json()["me"]["is_member"] is False and r.json()["me"]["rating"] == 1380
    async with sessionmaker() as s:
        i = await s.get(Invite, uuid.UUID(inv["id"]))
        assert i is not None and i.scans == 2
        n = await s.scalar(
            select(func.count()).where(
                InviteRedemption.invite_id == i.id, InviteRedemption.result == "scanned"
            )
        )
        assert n == 2
    r = await client.get("/api/v1/invites/ZZZZZZ")
    assert r.status_code == 404 and r.json()["code"] == "INVITE_NOT_FOUND"


async def test_lookup_rate_limit_per_ip(client, sessionmaker):
    """UC-10-04 AC6: the 11th lookup in a minute from one IP → 429."""
    codes = [f"AB{n:04d}".replace("0", "A").replace("1", "B") for n in range(11)]
    statuses = [(await client.get(f"/api/v1/invites/{c}")).status_code for c in codes]
    assert statuses[:10] == [404] * 10
    assert statuses[10] == 429


async def test_lookup_lockout_after_20_misses(client, sessionmaker, redis):
    from app.core.redis import Limit, RateLimiter

    rl = RateLimiter(redis)
    for _ in range(19):
        await rl.hit(Limit("inv:miss:ip:127.0.0.1", 20, 3600))
    r = await client.get("/api/v1/invites/QQQQQQ")
    assert r.status_code == 404
    r = await client.get("/api/v1/invites/QQQQQQ")
    assert r.status_code == 429 and r.json()["code"] == "INVITE_LOOKUP_RATE_LIMITED"
    assert int(r.headers["Retry-After"]) > 0


async def test_accept_guest_registers_and_counts_use(client, sessionmaker):
    """UC-10-04 AC1: guest Elo 1.380 takes slot #8 via the code, uses +1, source invite."""
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    for u in await _members(sessionmaker, club_id, 7):
        await register(client, u["h"], j["id"])
    gia_bao = await fast_user(sessionmaker, "Gia Bảo", 1380)
    h = idem(gia_bao["h"], "same-key")
    r = await client.post(f"/api/v1/invites/{inv['code']}/accept", headers=h, json={})
    assert r.status_code == 200, r.text
    o = r.json()
    assert o["result"] == "registered" and o["registration"]["slot_no"] == 8
    assert o["registration"]["source"] == "invite" and o["registration"]["is_guest"] is True
    replay = await client.post(f"/api/v1/invites/{inv['code']}/accept", headers=h, json={})
    assert replay.json() == o  # BR-10-12
    again = await _accept(client, gia_bao["h"], inv["code"])
    assert again.json()["result"] == "already_registered"  # A3
    async with sessionmaker() as s:
        i = await s.get(Invite, uuid.UUID(inv["id"]))
        assert i is not None and i.uses == 1
        reg = await s.get(SessionRegistration, uuid.UUID(o["registration"]["id"]))
        assert reg is not None and reg.invite_id == i.id
    # UC-10-04 AC2: full → the 9th waits at #1
    ninth = await fast_user(sessionmaker, "Người Chín", 1400)
    r = await _accept(client, ninth["h"], inv["code"])
    assert r.json()["result"] == "waitlisted" and r.json()["registration"]["waitlist_pos"] == 1


async def test_accept_rejections_are_recorded(client, sessionmaker):
    """UC-10-04 AC3/AC4 + A4/E4."""
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    debtor = (await _members(sessionmaker, club_id, 1))[0]
    await set_standing(sessionmaker, club_id, debtor["id"], "restricted")
    r = await _accept(client, debtor["h"], inv["code"])
    assert r.status_code == 409 and r.json()["code"] == "MEMBER_HAS_DEBT"
    weak = await fast_user(sessionmaker, "Khách Yếu", 1200)
    r = await _accept(client, weak["h"], inv["code"])
    assert r.status_code == 422 and r.json()["code"] == "ELO_OUT_OF_RANGE"
    async with sessionmaker() as s:
        res = dict(
            (
                await s.execute(
                    select(InviteRedemption.result, func.count())
                    .where(InviteRedemption.invite_id == uuid.UUID(inv["id"]))
                    .group_by(InviteRedemption.result)
                )
            ).all()
        )
        i = await s.get(Invite, uuid.UUID(inv["id"]))
        assert i is not None and i.uses == 0
        assert (
            await s.scalar(
                select(func.count()).where(SessionRegistration.session_id == uuid.UUID(j["id"]))
            )
        ) == 0
    assert res == {"rejected_debt": 1, "rejected_elo": 1}
    # members-only session: guests get SESSION_MEMBERS_ONLY
    await client.patch(
        f"/api/v1/invites/{inv['id']}", headers=cn["h"], json={"audience": "club_members"}
    )
    g = await fast_user(sessionmaker, "Khách", 1400)
    r = await _accept(client, g["h"], inv["code"])
    assert r.status_code == 403 and r.json()["code"] == "SESSION_MEMBERS_ONLY"
    # closed session → 410 reason closed
    await set_session(sessionmaker, j["id"], registration_closes_at=utcnow() - timedelta(seconds=5))
    member = (await _members(sessionmaker, club_id, 1))[0]
    r = await _accept(client, member["h"], inv["code"])
    assert r.status_code == 410 and r.json()["details"]["reason"] in ("closed", "expired")


async def test_two_devices_accept_last_slot(client, sessionmaker):
    """UC-10-04 AC5."""
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    for u in await _members(sessionmaker, club_id, 7):
        await register(client, u["h"], j["id"])
    a = await fast_user(sessionmaker, "Khách A", 1400)
    b = await fast_user(sessionmaker, "Khách B", 1400)
    ra, rb = await asyncio.gather(
        _accept(client, a["h"], inv["code"]), _accept(client, b["h"], inv["code"])
    )
    assert sorted([ra.json()["result"], rb.json()["result"]]) == ["registered", "waitlisted"]
    async with sessionmaker() as s:
        n = await s.scalar(
            select(func.count()).where(
                SessionRegistration.session_id == uuid.UUID(j["id"]),
                SessionRegistration.status == "registered",
            )
        )
        i = await s.get(Invite, uuid.UUID(inv["id"]))
    assert n == 8 and i is not None and i.uses == 2


async def test_guest_needing_approval_is_requested(client, sessionmaker):
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker, guests_need_approval=True)
    g = await fast_user(sessionmaker, "Phúc An", 1385)
    r = await _accept(client, g["h"], inv["code"], {"message": "Cho mình đánh vãng lai"})
    assert r.json()["result"] == "requested"
    assert r.json()["registration"]["status"] == "pending_approval"


async def test_cancelled_session_code_gone(client, sessionmaker):
    club_id, cn, bcm, j, inv = await _setup(client, sessionmaker)
    await client.post(f"/api/v1/sessions/{j['id']}/cancel", headers=cn["h"], json={"reason": "mưa"})
    r = await client.get(f"/api/v1/invites/{inv['code']}")
    assert r.status_code == 410
    r = await client.get(f"/api/v1/sessions/{j['id']}/invite", headers=cn["h"])
    assert r.status_code == 410 and r.json()["details"]["reason"] == "closed"


# ------------------------------------------------------------------- club codes
async def test_club_invite_defaults_and_free_plan(client, sessionmaker):
    """UC-10-02 AC2 (approval club → requires_approval, 7 days) + BR-10-17 replacement."""
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"])
    r = await client.get(f"/api/v1/clubs/{club_id}/invite", headers=cn["h"])
    assert r.status_code == 200, r.text
    a = r.json()
    assert a["target_type"] == "club" and a["requires_approval"] is True
    assert a["link"].startswith("https://smashclub.app/c/")
    exp = datetime.fromisoformat(a["expires_at"])
    assert timedelta(days=6, hours=23) < exp - utcnow() <= timedelta(days=7)
    assert (await client.get(f"/api/v1/clubs/{club_id}/invite", headers=cn["h"])).json()[
        "code"
    ] == a["code"]
    r = await client.post(
        f"/api/v1/clubs/{club_id}/invites", headers=cn["h"], json={"requires_approval": False}
    )
    assert r.status_code == 422  # approval clubs cannot waive approval (BR-10-07)
    r = await client.post(
        f"/api/v1/clubs/{club_id}/invites",
        headers=cn["h"],
        json={"expires_in": "never", "max_uses": 10},
    )
    assert r.status_code == 201
    b = r.json()
    assert b["expires_at"] is None and b["max_uses"] == 10
    async with sessionmaker() as s:
        old = await s.get(Invite, uuid.UUID(a["id"]))
        assert old is not None and old.revoked_at is not None
    member = (await _members(sessionmaker, club_id, 1))[0]
    r = await client.get(f"/api/v1/clubs/{club_id}/invite", headers=member["h"])
    assert r.status_code == 403
    # E3: max_uses below uses
    async with sessionmaker() as s:
        inv = await s.get(Invite, uuid.UUID(b["id"]))
        assert inv is not None
        inv.uses = 5
        await s.commit()
    r = await client.patch(f"/api/v1/invites/{b['id']}", headers=cn["h"], json={"max_uses": 3})
    assert r.status_code == 422


async def test_club_code_accept_join_request_and_banned(client, sessionmaker):
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"])
    inv = (await client.get(f"/api/v1/clubs/{club_id}/invite", headers=cn["h"])).json()
    trang = await fast_user(sessionmaker, "Lê Mai Trang", 1350)
    r = await client.get(f"/api/v1/invites/{inv['code']}", headers=trang["h"])
    assert r.status_code == 200
    cp = r.json()["club"]
    assert cp["name"] == "CLB Smashers Q7" and cp["member_count"] == 1 and cp["elo_avg"] == 1500
    r = await _accept(client, trang["h"], inv["code"], {"message": "Cho em vào với"})
    assert r.status_code == 200 and r.json()["result"] == "requested"
    async with sessionmaker() as s:
        req = await s.get(ClubJoinRequest, uuid.UUID(r.json()["join_request_id"]))
        assert req is not None and req.invite_id == uuid.UUID(inv["id"])
    r = await _accept(client, trang["h"], inv["code"])
    assert r.status_code == 409 and r.json()["code"] == "JOIN_REQUEST_EXISTS"
    # member already → ALREADY_MEMBER, recorded, uses untouched
    r = await _accept(client, cn["h"], inv["code"])
    assert r.status_code == 409 and r.json()["code"] == "ALREADY_MEMBER"
    # banned → MEMBER_BANNED
    bad = await fast_user(sessionmaker, "Bị Cấm")
    await add_to_club(sessionmaker, club_id, bad["id"])
    async with sessionmaker() as s:
        m = await s.scalar(select(ClubMember).where(ClubMember.user_id == uuid.UUID(bad["id"])))
        assert m is not None
        m.status = "banned"
        await s.commit()
    r = await _accept(client, bad["h"], inv["code"])
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_BANNED"
    async with sessionmaker() as s:
        i = await s.get(Invite, uuid.UUID(inv["id"]))
        assert i is not None and i.uses == 1


async def test_invite_only_club_without_approval_joins(client, sessionmaker):
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"], join_mode="invite_only")
    r = await client.post(
        f"/api/v1/clubs/{club_id}/invites",
        headers=cn["h"],
        json={"requires_approval": False, "max_uses": 1},
    )
    inv = r.json()
    u = await fast_user(sessionmaker, "Hải Nam")
    r = await _accept(client, u["h"], inv["code"])
    assert r.status_code == 200 and r.json()["result"] == "joined"
    u2 = await fast_user(sessionmaker, "Người Hai")
    r = await _accept(client, u2["h"], inv["code"])
    assert r.status_code == 409 and r.json()["code"] == "INVITE_MAX_USES"
    async with sessionmaker() as s:
        assert (
            await s.scalar(
                select(func.count()).where(
                    ClubMember.club_id == club_id, ClubMember.status == "active"
                )
            )
        ) == 2
        assert await s.scalar(select(func.count()).select_from(Session)) == 0
