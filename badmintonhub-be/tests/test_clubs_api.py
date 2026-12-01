"""F03 UC-03-01, 02, 04 (public page), 07, 10, 11 — club lifecycle API."""

import uuid
from datetime import timedelta

from sqlalchemy import func, select

from app.models import AuditLog, Club, ClubFinancePolicy, ClubMemberRole, Invite
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, SCHED, create_club


async def test_create_club_bootstraps_everything(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    c = await create_club(client, a["h"], description="Giao lưu tối T3 T5")
    assert c["join_mode"] == "approval" and c["listed"] is True
    assert c["slug"] == "clb-smashers-q7" and c["monogram"] == "SQ7"
    assert c["member_count"] == 1 and c["version"] == 1 and c["sessions_per_week"] == 2
    assert c["me"]["role"] == "chairman" and c["me"]["is_primary"] is True
    assert c["invite"]["requires_approval"] is True and len(c["invite"]["code"]) == 6
    cid = uuid.UUID(c["id"])
    async with sessionmaker() as s:
        inv = await s.scalar(select(Invite).where(Invite.target_id == cid))
        assert inv is not None and inv.target_type == "club"
        assert timedelta(days=6, hours=23) < inv.expires_at - inv.created_at <= timedelta(days=7)
        assert await s.get(ClubFinancePolicy, cid) is not None
        chairmen = await s.scalar(
            select(func.count()).where(
                ClubMemberRole.club_id == cid,
                ClubMemberRole.role == "chairman",
                ClubMemberRole.revoked_at.is_(None),
            )
        )
        assert chairmen == 1
        first = await s.scalar(
            select(AuditLog).where(AuditLog.club_id == cid).order_by(AuditLog.seq).limit(1)
        )
        assert first is not None and first.seq == 1 and first.action == "club.create"
    # BR-03-04: same name → suffixed slug
    c2 = await create_club(client, a["h"])
    assert c2["slug"] == "clb-smashers-q7-2"


async def test_create_validation_and_schedule_required(client, sms):
    a = await onboarded(client, sms, "+84901111111")
    r = await client.post(
        f"{API}/clubs", headers=a["h"], json={"name": "CLB Test", "schedules": []}
    )
    assert r.status_code == 422 and r.json()["code"] == "SCHEDULE_REQUIRED"
    bad = [
        {"name": "AB"},
        {"name": "x" * 41},
        {"name": "CLB Test", "join_questions": ["a", "b", "c"]},
        {"name": "CLB Test", "elo_min": 1600, "elo_max": 1200},
        {"name": "CLB Test", "monogram": "abc"},
        {"name": "CLB Test", "description": "d" * 161},
    ]
    for b in bad:
        r = await client.post(f"{API}/clubs", headers=a["h"], json={**b, "schedules": SCHED})
        assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR", b


async def test_create_is_idempotent(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    h = {**a["h"], "Idempotency-Key": str(uuid.uuid4())}
    body = {"name": "CLB Một Lần", "schedules": SCHED}
    r1 = await client.post(f"{API}/clubs", headers=h, json=body)
    r2 = await client.post(f"{API}/clubs", headers=h, json=body)
    assert r1.status_code == r2.status_code == 201
    assert r1.json()["id"] == r2.json()["id"]
    async with sessionmaker() as s:
        assert await s.scalar(select(func.count()).select_from(Club)) == 1
    r3 = await client.post(f"{API}/clubs", headers=h, json={**body, "name": "CLB Khác"})
    assert r3.status_code == 422 and r3.json()["code"] == "IDEMPOTENCY_MISMATCH"


async def test_club_limit_and_invite_only_unlisted(client, sms):
    a = await onboarded(client, sms, "+84901111111")
    c = await create_club(client, a["h"], name="CLB Kín", join_mode="invite_only", listed=True)
    assert c["listed"] is False and c["invite"]["requires_approval"] is True
    for i in range(4):
        await create_club(client, a["h"], name=f"CLB Số {i}")
    r = await client.post(
        f"{API}/clubs", headers=a["h"], json={"name": "CLB Thứ Sáu", "schedules": SCHED}
    )
    assert r.status_code == 409 and r.json()["code"] == "CLUB_LIMIT_REACHED"


async def test_requires_onboarding(client, sms):
    from tests.conftest import phone_login

    j = await phone_login(client, sms, "+84909999999")
    r = await client.get(f"{API}/me/clubs", headers=j["h"])
    assert r.status_code == 403 and r.json()["code"] == "ONBOARDING_REQUIRED"


async def test_my_clubs_groups_and_primary(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    b = await onboarded(client, sms, "+84902222222", "Tuấn Kiệt")
    empty = (await client.get(f"{API}/me/clubs", headers=b["h"])).json()
    assert empty["total"] == 0 and empty["items"] == [] and empty["primary_club_id"] is None
    c1 = await create_club(client, a["h"], name="CLB Smashers Q7")
    c2 = await create_club(client, a["h"], name="Hội Cầu Lông IT SG")
    await add_to_club(sessionmaker, c1["id"], b["user"]["id"], role="pro_committee")
    await add_to_club(sessionmaker, c2["id"], b["user"]["id"])
    mine = (await client.get(f"{API}/me/clubs", headers=b["h"])).json()
    assert mine["total"] == 2 and mine["managed"] == 1 and mine["joined"] == 1
    assert mine["primary_club_id"] == c1["id"]
    managed = (await client.get(f"{API}/me/clubs?group=managed", headers=b["h"])).json()
    assert [i["club_id"] for i in managed["items"]] == [c1["id"]]
    assert managed["items"][0]["can_invite"] is True
    assert managed["items"][0]["can_create_session"] is True  # BCM holds session.create
    assert managed["items"][0]["pending_join_requests"] is None  # BCM lacks members.approve
    chair = (await client.get(f"{API}/me/clubs", headers=a["h"])).json()
    assert all(i["pending_join_requests"] == 0 for i in chair["items"])
    joined = next(i for i in mine["items"] if i["club_id"] == c2["id"])
    assert joined["can_create_session"] is False and joined["can_invite"] is False
    # UC-03-10
    r = await client.put(f"{API}/me/primary-club", headers=b["h"], json={"club_id": c2["id"]})
    assert r.status_code == 200 and r.json()["primary_club_id"] == c2["id"]
    assert sum(i["is_primary"] for i in r.json()["items"]) == 1
    # leave c1, then it cannot become primary
    assert (
        await client.delete(f"{API}/clubs/{c1['id']}/members/me", headers=b["h"])
    ).status_code == 204
    r = await client.put(f"{API}/me/primary-club", headers=b["h"], json={"club_id": c1["id"]})
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"


async def test_club_detail_permissions(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    b = await onboarded(client, sms, "+84902222222")
    c = await onboarded(client, sms, "+84903333333")
    club = await create_club(client, a["h"])
    await add_to_club(sessionmaker, club["id"], b["user"]["id"])
    r = await client.get(f"{API}/clubs/{club['id']}", headers=b["h"])
    assert r.status_code == 200
    j = r.json()
    assert j["member_count"] == 2 and j["me"]["role"] == "member"
    assert "club.update" not in j["me"]["permissions"] and j["pending_join_requests"] is None
    r = await client.get(f"{API}/clubs/{club['id']}", headers=c["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    r = await client.get(f"{API}/clubs/{uuid.uuid4()}", headers=c["h"])
    assert r.status_code == 404 and r.json()["code"] == "CLUB_NOT_FOUND"


async def test_patch_club_if_match_and_invite_only(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    b = await onboarded(client, sms, "+84902222222")
    club = await create_club(client, a["h"])
    cid = club["id"]
    await add_to_club(sessionmaker, cid, b["user"]["id"], role="treasurer")
    url = f"{API}/clubs/{cid}"
    r = await client.patch(url, headers=a["h"], json={"description": "x"})
    assert r.status_code == 428 and r.json()["code"] == "PRECONDITION_REQUIRED"
    r = await client.patch(url, headers={**b["h"], "If-Match": "1"}, json={"description": "x"})
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.patch(
        url, headers={**a["h"], "If-Match": '"1"'}, json={"join_mode": "invite_only"}
    )
    assert r.status_code == 200, r.text
    assert r.json()["listed"] is False and r.json()["version"] == 2
    # second device still at version 1 → 412
    r = await client.patch(url, headers={**a["h"], "If-Match": "1"}, json={"name": "CLB Mới"})
    assert r.status_code == 412 and r.json()["code"] == "VERSION_CONFLICT"
    assert r.json()["details"]["current_version"] == 2
    r = await client.patch(url, headers={**a["h"], "If-Match": "2"}, json={"elo_min": 1700})
    assert r.status_code == 200
    r = await client.patch(url, headers={**a["h"], "If-Match": "3"}, json={"elo_max": 1500})
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    async with sessionmaker() as s:
        row = await s.scalar(
            select(AuditLog)
            .where(AuditLog.club_id == uuid.UUID(cid), AuditLog.action == "club.update")
            .order_by(AuditLog.seq)
            .limit(1)
        )
        assert row is not None
        assert row.before == {"join_mode": "approval", "listed": True}
        assert row.after == {"join_mode": "invite_only", "listed": False}


async def test_put_schedules(client, sms):
    a = await onboarded(client, sms, "+84901111111")
    club = await create_club(client, a["h"])
    url = f"{API}/clubs/{club['id']}/schedules"
    r = await client.put(url, headers=a["h"], json={"schedules": []})
    assert r.status_code == 422 and r.json()["code"] == "SCHEDULE_REQUIRED"
    new = [{"weekday": d, "start_time": "19:30", "end_time": "21:30"} for d in (2, 4, 6, 7)]
    r = await client.put(url, headers={**a["h"], "If-Match": "1"}, json={"schedules": new})
    assert r.status_code == 200
    assert r.json()["sessions_per_week"] == 4 and r.json()["version"] == 2
    assert [s["weekday"] for s in r.json()["schedules"]] == [2, 4, 6, 7]
    r = await client.put(url, headers={**a["h"], "If-Match": "1"}, json={"schedules": new})
    assert r.status_code == 412


async def test_public_page(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    b = await onboarded(client, sms, "+84902222222")
    listed = await create_club(client, a["h"], name="CLB Công Khai")
    hidden = await create_club(client, a["h"], name="CLB Ẩn", listed=False)
    closed = await create_club(client, a["h"], name="CLB Kín", join_mode="invite_only")
    r = await client.get(f"{API}/clubs/{listed['id']}/public")  # anonymous (UC-03-04 AC3)
    assert r.status_code == 200
    j = r.json()
    assert j["chairman_name"] == "Hoàng" and j["member_count"] == 1
    for leaked in ("members", "phone_e164", "fund", "balance", "version", "me"):
        assert leaked not in j
    r = await client.get(f"{API}/clubs/{hidden['id']}/public", headers=b["h"])
    assert r.status_code == 404
    r = await client.get(f"{API}/clubs/{hidden['id']}/public", headers=a["h"])
    assert r.status_code == 200 and r.json()["is_member"] is True
    r = await client.get(f"{API}/clubs/{closed['id']}/public")
    assert r.status_code == 403 and r.json()["code"] == "CLUB_INVITE_ONLY"
