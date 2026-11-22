"""F03 UC-03-04, 05, 06 — join requests and direct invitations."""

import asyncio
import uuid
from datetime import timedelta

from sqlalchemy import select, update

from app.core.db import utcnow
from app.models import AuditLog, ClubInvitation, ClubJoinRequest, User, UserSettings
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, create_club


async def _setup(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    tq = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    bcm = await onboarded(client, sms, "+84903333333", "Tuấn Kiệt")
    guest = await onboarded(client, sms, "+84904444444", "Phúc An", rating=1350)
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], tq["user"]["id"], role="treasurer")
    await add_to_club(sessionmaker, club["id"], bcm["user"]["id"], role="pro_committee")
    return cn, tq, bcm, guest, club


async def test_request_then_approve_once(client, sms, sessionmaker):
    cn, tq, bcm, guest, club = await _setup(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/join-requests"
    r = await client.post(url, headers=guest["h"], json={"message": "Em chơi ở Q7 được 1 năm"})
    assert r.status_code == 201, r.text
    j = r.json()
    assert j["result"] == "requested" and j["request"]["status"] == "pending"
    rid = j["request"]["id"]
    async with sessionmaker() as s:
        req = await s.get(ClubJoinRequest, uuid.UUID(rid))
        assert req is not None
        assert timedelta(days=13, hours=23) < req.expires_at - req.created_at <= timedelta(days=14)
    dup = await client.post(url, headers=guest["h"], json={})
    assert dup.status_code == 409 and dup.json()["code"] == "JOIN_REQUEST_EXISTS"
    # queue is visible to members.approve only
    q = await client.get(url, headers=tq["h"])
    assert q.status_code == 200 and [x["id"] for x in q.json()] == [rid]
    assert q.json()[0]["applicant"]["display_name"] == "An"
    assert (await client.get(url, headers=bcm["h"])).json()["code"] == "PERMISSION_DENIED"
    r = await client.post(f"{url}/{rid}:approve", headers=bcm["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(f"{url}/{rid}:approve", headers=tq["h"])
    assert r.status_code == 200, r.text
    assert r.json()["member_count"] == 4 and r.json()["request"]["status"] == "approved"
    r = await client.post(f"{url}/{rid}:approve", headers=cn["h"])
    assert r.status_code == 409 and r.json()["code"] == "JOIN_REQUEST_NOT_PENDING"
    async with sessionmaker() as s:
        row = await s.scalar(
            select(AuditLog).where(
                AuditLog.club_id == uuid.UUID(club["id"]),
                AuditLog.action == "member.request.approve",
            )
        )
        assert row is not None and str(row.actor_id) == tq["user"]["id"]
    mine = (await client.get(f"{API}/me/clubs", headers=guest["h"])).json()
    assert mine["items"][0]["club_id"] == club["id"] and mine["items"][0]["is_primary"]


async def test_concurrent_approvals_only_one_wins(client, sms, sessionmaker):
    cn, tq, _, guest, club = await _setup(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/join-requests"
    rid = (await client.post(url, headers=guest["h"], json={})).json()["request"]["id"]
    r1, r2 = await asyncio.gather(
        client.post(f"{url}/{rid}:approve", headers=tq["h"]),
        client.post(f"{url}/{rid}:approve", headers=cn["h"]),
    )
    assert sorted([r1.status_code, r2.status_code]) == [200, 409]
    loser = r1 if r1.status_code == 409 else r2
    assert loser.json()["code"] == "JOIN_REQUEST_NOT_PENDING"
    async with sessionmaker() as s:
        n = len(
            (
                await s.scalars(select(AuditLog).where(AuditLog.action == "member.request.approve"))
            ).all()
        )
        assert n == 1


async def test_reject_cooldown(client, sms, sessionmaker):
    _, tq, _, guest, club = await _setup(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/join-requests"
    rid = (await client.post(url, headers=guest["h"], json={})).json()["request"]["id"]
    r = await client.post(
        f"{url}/{rid}:reject", headers=tq["h"], json={"reason": "Đủ người", "share_reason": True}
    )
    assert r.status_code == 200 and r.json()["request"]["status"] == "rejected"
    r = await client.post(url, headers=guest["h"], json={})
    assert r.json()["code"] == "JOIN_REQUEST_COOLDOWN" and "retry_at" in r.json()["details"]
    async with sessionmaker() as s:  # 8 days later
        await s.execute(update(ClubJoinRequest).values(decided_at=utcnow() - timedelta(days=8)))
        await s.commit()
    assert (await client.post(url, headers=guest["h"], json={})).status_code == 201
    async with sessionmaker() as s:
        row = await s.scalar(select(AuditLog).where(AuditLog.action == "member.request.reject"))
        assert row is not None and row.after["reason"] == "Đủ người"


async def test_withdraw_and_expiry(client, sms, sessionmaker):
    _, tq, _, guest, club = await _setup(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/join-requests"
    rid = (await client.post(url, headers=guest["h"], json={})).json()["request"]["id"]
    reqs = (await client.get(f"{API}/me/club-requests", headers=guest["h"])).json()
    assert [x["request"]["id"] for x in reqs["join_requests"]] == [rid]
    assert reqs["join_requests"][0]["club"]["name"] == "CLB Smashers Q7"
    r = await client.post(f"{API}/join-requests/{rid}:withdraw", headers=tq["h"])
    assert r.status_code == 404  # only the applicant
    r = await client.post(f"{API}/join-requests/{rid}:withdraw", headers=guest["h"])
    assert r.status_code == 200 and r.json()["status"] == "withdrawn"
    assert (await client.get(f"{API}/me/club-requests", headers=guest["h"])).json()[
        "join_requests"
    ] == []
    r = await client.post(f"{API}/join-requests/{rid}:withdraw", headers=guest["h"])
    assert r.json()["code"] == "JOIN_REQUEST_NOT_PENDING"
    # withdrawing does not trigger the cooldown; an expired request answers 410
    rid2 = (await client.post(url, headers=guest["h"], json={})).json()["request"]["id"]
    async with sessionmaker() as s:
        await s.execute(
            update(ClubJoinRequest)
            .where(ClubJoinRequest.id == uuid.UUID(rid2))
            .values(expires_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    r = await client.post(f"{url}/{rid2}:approve", headers=tq["h"])
    assert r.status_code == 410 and r.json()["code"] == "JOIN_REQUEST_EXPIRED"
    async with sessionmaker() as s:
        assert (await s.get(ClubJoinRequest, uuid.UUID(rid2))).status == "expired"


async def test_open_and_invite_only_modes(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111")
    p = await onboarded(client, sms, "+84902222222", rating=1350)
    q = await onboarded(client, sms, "+84903333333", rating=1000)
    open_club = await create_club(
        client, cn["h"], name="CLB Mở", join_mode="open", elo_min=1250, elo_max=1650
    )
    closed = await create_club(client, cn["h"], name="CLB Kín", join_mode="invite_only")
    r = await client.post(f"{API}/clubs/{open_club['id']}/join-requests", headers=p["h"], json={})
    assert r.status_code == 201 and r.json()["result"] == "joined" and r.json()["member_id"]
    r = await client.post(f"{API}/clubs/{open_club['id']}/join-requests", headers=p["h"], json={})
    assert r.status_code == 409 and r.json()["code"] == "ALREADY_MEMBER"
    r = await client.post(f"{API}/clubs/{open_club['id']}/join-requests", headers=q["h"], json={})
    assert r.json()["result"] == "requested" and r.json()["elo_out_of_range"] is True
    r = await client.post(f"{API}/clubs/{closed['id']}/join-requests", headers=q["h"], json={})
    assert r.status_code == 403 and r.json()["code"] == "CLUB_INVITE_ONLY"
    async with sessionmaker() as s:
        row = await s.scalar(select(AuditLog).where(AuditLog.action == "member.join"))
        assert row is not None and str(row.actor_id) == p["user"]["id"]


async def test_member_limit_only_warns(client, sms, sessionmaker):
    cn, tq, _, guest, club = await _setup(client, sms, sessionmaker)
    async with sessionmaker() as s:
        ids = []
        for i in range(18):
            u = User(phone_e164=f"+8491000{i:04d}")
            s.add(u)
            await s.flush()
            ids.append(u.id)
        await s.commit()
    for uid in ids:
        await add_to_club(sessionmaker, club["id"], uid)  # 21 members now
    url = f"{API}/clubs/{club['id']}/join-requests"
    r = await client.post(url, headers=guest["h"], json={})
    assert r.status_code == 201 and r.json()["member_limit_warning"] is True
    r = await client.post(f"{url}/{r.json()['request']['id']}:approve", headers=tq["h"])
    assert r.status_code == 200 and r.json()["member_count"] == 22
    assert r.json()["member_limit_warning"] is True
    stats = (await client.get(f"{API}/clubs/{club['id']}/members/stats", headers=cn["h"])).json()
    assert stats["member_limit"] == {"plan": "free", "limit": 20, "count": 22, "exceeded": True}


async def test_direct_invitation_flow(client, sms, sessionmaker):
    cn, _, bcm, guest, club = await _setup(client, sms, sessionmaker)
    plain = await onboarded(client, sms, "+84905555555", "Hải Nam")
    await add_to_club(sessionmaker, club["id"], plain["user"]["id"])
    url = f"{API}/clubs/{club['id']}/invitations"
    body = {"invitee_id": guest["user"]["id"], "message": "Vào chơi cùng nhé"}
    r = await client.post(url, headers=plain["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # guest also has a pending request: accepting the invitation withdraws it
    rid = (
        await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=guest["h"], json={})
    ).json()["request"]["id"]
    r = await client.post(url, headers=bcm["h"], json=body)
    assert r.status_code == 201, r.text
    iid = r.json()["id"]
    r = await client.post(url, headers=bcm["h"], json=body)
    assert r.status_code == 409 and r.json()["code"] == "CLUB_INVITATION_EXISTS"
    reqs = (await client.get(f"{API}/me/club-requests", headers=guest["h"])).json()
    assert reqs["invitations"][0]["invitation"]["id"] == iid
    assert reqs["invitations"][0]["inviter"]["display_name"] == "Kiệt"
    r = await client.post(f"{API}/club-invitations/{iid}:accept", headers=cn["h"])
    assert r.status_code == 404
    r = await client.post(f"{API}/club-invitations/{iid}:accept", headers=guest["h"])
    assert r.status_code == 200 and r.json()["invitation"]["status"] == "accepted"
    async with sessionmaker() as s:
        assert (await s.get(ClubJoinRequest, uuid.UUID(rid))).status == "withdrawn"
        assert await s.scalar(
            select(AuditLog.id).where(AuditLog.action == "member.invitation.accept")
        )
        assert await s.scalar(
            select(AuditLog.id).where(AuditLog.action == "member.invitation.send")
        )
    r = await client.post(url, headers=bcm["h"], json=body)
    assert r.status_code == 409 and r.json()["code"] == "ALREADY_MEMBER"


async def test_invitation_policy_decline_and_expiry(client, sms, sessionmaker):
    cn, _, _, guest, club = await _setup(client, sms, sessionmaker)
    other = await onboarded(client, sms, "+84906666666")
    url = f"{API}/clubs/{club['id']}/invitations"
    async with sessionmaker() as s:
        await s.execute(
            update(UserSettings)
            .where(UserSettings.user_id == uuid.UUID(guest["user"]["id"]))
            .values(invite_policy="nobody")
        )
        await s.execute(
            update(UserSettings)
            .where(UserSettings.user_id == uuid.UUID(other["user"]["id"]))
            .values(invite_policy="club_members")
        )
        await s.commit()
    r = await client.post(url, headers=cn["h"], json={"invitee_id": guest["user"]["id"]})
    assert r.status_code == 403 and r.json()["code"] == "INVITE_POLICY_BLOCKED"
    r = await client.post(url, headers=cn["h"], json={"invitee_id": other["user"]["id"]})
    assert r.status_code == 403 and r.json()["code"] == "INVITE_POLICY_BLOCKED"
    r = await client.post(url, headers=cn["h"], json={"invitee_id": str(uuid.uuid4())})
    assert r.status_code == 404
    async with sessionmaker() as s:
        await s.execute(update(UserSettings).values(invite_policy="anyone"))
        await s.commit()
    iid = (
        await client.post(url, headers=cn["h"], json={"invitee_id": guest["user"]["id"]})
    ).json()["id"]
    r = await client.post(f"{API}/club-invitations/{iid}:decline", headers=guest["h"])
    assert r.status_code == 200 and r.json()["status"] == "declined"
    iid = (
        await client.post(url, headers=cn["h"], json={"invitee_id": other["user"]["id"]})
    ).json()["id"]
    async with sessionmaker() as s:
        await s.execute(update(ClubInvitation).values(expires_at=utcnow() - timedelta(minutes=1)))
        await s.commit()
    r = await client.post(f"{API}/club-invitations/{iid}:accept", headers=other["h"])
    assert r.status_code == 410 and r.json()["code"] == "CLUB_INVITATION_EXPIRED"
    async with sessionmaker() as s:
        assert (await s.get(ClubInvitation, uuid.UUID(iid))).status == "expired"
