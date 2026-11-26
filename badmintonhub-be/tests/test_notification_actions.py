"""F11 UC-11-03: actions inside a notification (BR-11-22..25, BR-11-28).

Expiry is forced by writing a past ``expires_at`` on the entity, so nothing depends on the
wall clock."""

import uuid
from datetime import timedelta

import pytest
from sqlalchemy import select, update

from app.core import realtime
from app.core.db import utcnow
from app.models import (
    ClubInvitation,
    ClubJoinRequest,
    ClubMember,
    ClubMemberRole,
    Notification,
)
from app.workers.jobs.platform import relay_outbox
from tests.conftest import add_to_club, onboarded
from tests.match_helpers import finished_2_0, world
from tests.test_clubs_helpers import API, create_club

N = f"{API}/me/notifications"


async def _setup(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    tq = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    guest = await onboarded(client, sms, "+84904444444", "Phúc An")
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], tq["user"]["id"], role="treasurer")
    return cn, tq, guest, club


async def _find(sessionmaker, user_id, type_) -> Notification:
    async with sessionmaker() as s:
        rows = await s.scalars(
            select(Notification).where(
                Notification.user_id == uuid.UUID(str(user_id)), Notification.type == type_
            )
        )
        (n,) = rows.all()
        return n


async def _request(client, sessionmaker, club, guest):
    r = await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=guest["h"], json={})
    rid = r.json()["request"]["id"]
    await relay_outbox(sessionmaker)
    return rid


@pytest.fixture
def rt(monkeypatch):
    sent: list[tuple[str, str, dict]] = []

    async def fake(channel, event, data, **kw):
        sent.append((channel, event, data))

    monkeypatch.setattr(realtime, "publish", fake)
    return sent


async def test_approve_success_updates_all_recipients_and_pushes(client, sms, sessionmaker, rt):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    rid = await _request(client, sessionmaker, club, guest)
    mine = await _find(sessionmaker, cn["user"]["id"], "join_request")
    r = await client.post(f"{N}/{mine.id}/actions/approve", headers=cn["h"])
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["action_state"] == "approved" and j["result"]["member_count"] == 3
    assert j["notification"]["action_state"] == "approved"
    assert j["notification"]["read_at"] is not None
    assert j["notification"]["data"]["handled_by_name"] == "Hoàng"
    # the applicant became a member through the F03 service
    async with sessionmaker() as s:
        req = await s.get(ClubJoinRequest, uuid.UUID(rid))
        assert req.status == "approved" and str(req.decided_by) == cn["user"]["id"]
        n_members = len(
            (await s.scalars(select(ClubMember).where(ClubMember.status == "active"))).all()
        )
        assert n_members == 3
    # BR-11-28: the other approver's card is settled too, still unread
    other = await _find(sessionmaker, tq["user"]["id"], "join_request")
    assert other.action_state == "approved" and other.read_at is None
    assert other.data["handled_by_name"] == "Hoàng"
    # realtime: one update per recipient channel
    chans = {c for c, e, _ in rt if e == "notification.updated"}
    assert chans == {
        realtime.user_channel(cn["user"]["id"]),
        realtime.user_channel(tq["user"]["id"]),
    }
    mine_evt = next(
        d for c, e, d in rt if e == "notification.updated" and c.endswith(cn["user"]["id"])
    )
    assert mine_evt["read"] is True and mine_evt["action_state"] == "approved"
    assert any(e == "unread_count" for _, e, _ in rt)
    # follow-up notification for the applicant comes from the source module's event
    await relay_outbox(sessionmaker)
    assert (await _find(sessionmaker, guest["user"]["id"], "join_request_approved")).id


async def test_reject_passes_through_source(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    rid = await _request(client, sessionmaker, club, guest)
    n = await _find(sessionmaker, tq["user"]["id"], "join_request")
    r = await client.post(f"{N}/{n.id}/actions/reject", headers=tq["h"])
    assert r.status_code == 200 and r.json()["action_state"] == "rejected"
    async with sessionmaker() as s:
        assert (await s.get(ClubJoinRequest, uuid.UUID(rid))).status == "rejected"


async def test_already_handled_by_other_approver(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    await _request(client, sessionmaker, club, guest)
    a = await _find(sessionmaker, cn["user"]["id"], "join_request")
    b = await _find(sessionmaker, tq["user"]["id"], "join_request")
    assert (await client.post(f"{N}/{a.id}/actions/approve", headers=cn["h"])).status_code == 200
    r = await client.post(f"{N}/{b.id}/actions/reject", headers=tq["h"])
    assert r.status_code == 409 and r.json()["code"] == "ACTION_ALREADY_HANDLED"
    assert r.json()["details"] == {"action_state": "approved", "handled_by_name": "Hoàng"}
    # same user pressing twice gets the same answer
    r = await client.post(f"{N}/{a.id}/actions/approve", headers=cn["h"])
    assert r.status_code == 409 and r.json()["code"] == "ACTION_ALREADY_HANDLED"


async def test_permission_revoked_is_403_and_changes_nothing(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    rid = await _request(client, sessionmaker, club, guest)
    n = await _find(sessionmaker, tq["user"]["id"], "join_request")
    async with sessionmaker() as s:  # the treasurer role is revoked after the card was sent
        await s.execute(
            update(ClubMemberRole)
            .where(
                ClubMemberRole.club_member_id
                == select(ClubMember.id)
                .where(ClubMember.user_id == uuid.UUID(tq["user"]["id"]))
                .scalar_subquery(),
                ClubMemberRole.role == "treasurer",
            )
            .values(revoked_at=utcnow())
        )
        await s.commit()
    r = await client.post(f"{N}/{n.id}/actions/approve", headers=tq["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    async with sessionmaker() as s:
        assert (await s.get(ClubJoinRequest, uuid.UUID(rid))).status == "pending"
        assert (await s.get(Notification, n.id)).action_state is None
        # left the club altogether: the F03 error code is passed through unchanged (E4)
        await s.execute(
            update(ClubMember)
            .where(ClubMember.user_id == uuid.UUID(tq["user"]["id"]))
            .values(status="left")
        )
        await s.commit()
    r = await client.post(f"{N}/{n.id}/actions/approve", headers=tq["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"


async def test_action_not_in_data_actions_is_422(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    await _request(client, sessionmaker, club, guest)
    n = await _find(sessionmaker, cn["user"]["id"], "join_request")
    for bad in ("accept", "confirm", "nuke"):
        r = await client.post(f"{N}/{n.id}/actions/{bad}", headers=cn["h"])
        assert r.status_code == 422 and r.json()["code"] == "ACTION_NOT_ALLOWED", bad
    # a notification without any action
    guest_n = await _find_any(sessionmaker, cn["user"]["id"])
    assert guest_n is not None
    async with sessionmaker() as s:
        s.add(
            Notification(
                user_id=uuid.UUID(cn["user"]["id"]),
                category="system",
                type="security_logout_all",
                title="t",
                body="b",
                data={"route": "/me", "actions": []},
            )
        )
        await s.commit()
    plain = await _find(sessionmaker, cn["user"]["id"], "security_logout_all")
    r = await client.post(f"{N}/{plain.id}/actions/approve", headers=cn["h"])
    assert r.status_code == 422 and r.json()["code"] == "ACTION_NOT_ALLOWED"


async def _find_any(sessionmaker, user_id):
    async with sessionmaker() as s:
        return await s.scalar(
            select(Notification).where(Notification.user_id == uuid.UUID(str(user_id)))
        )


async def test_expired_request_is_410_action_expired(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    rid = await _request(client, sessionmaker, club, guest)
    n = await _find(sessionmaker, cn["user"]["id"], "join_request")
    async with sessionmaker() as s:
        await s.execute(
            update(ClubJoinRequest)
            .where(ClubJoinRequest.id == uuid.UUID(rid))
            .values(expires_at=utcnow() - timedelta(days=1))
        )
        await s.commit()
    r = await client.post(f"{N}/{n.id}/actions/approve", headers=cn["h"])
    assert r.status_code == 410 and r.json()["code"] == "ACTION_EXPIRED"
    async with sessionmaker() as s:
        assert (await s.get(ClubJoinRequest, uuid.UUID(rid))).status == "expired"
        assert (await s.get(Notification, n.id)).action_state is None


async def test_cross_user_isolation(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    await _request(client, sessionmaker, club, guest)
    n = await _find(sessionmaker, cn["user"]["id"], "join_request")
    for who in (tq, guest):  # somebody else's notification id looks like a missing one
        r = await client.post(f"{N}/{n.id}/actions/approve", headers=who["h"])
        assert r.status_code == 404 and r.json()["code"] == "NOTIFICATION_NOT_FOUND"
    assert (await client.post(f"{N}/{n.id}/actions/approve")).status_code == 401
    assert (await _find(sessionmaker, cn["user"]["id"], "join_request")).action_state is None


async def test_club_invitation_accept_and_decline(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    other = await onboarded(client, sms, "+84905555555", "Hải Nam")
    url = f"{API}/clubs/{club['id']}/invitations"
    for who in (guest, other):
        r = await client.post(url, headers=cn["h"], json={"invitee_id": who["user"]["id"]})
        assert r.status_code == 201, r.text
    await relay_outbox(sessionmaker)
    g = await _find(sessionmaker, guest["user"]["id"], "club_invitation")
    r = await client.post(f"{N}/{g.id}/actions/accept", headers=guest["h"])
    assert r.status_code == 200 and r.json()["action_state"] == "accepted"
    async with sessionmaker() as s:
        assert (await s.get(ClubInvitation, uuid.UUID(g.data["entity"]["id"]))).status == "accepted"
    o = await _find(sessionmaker, other["user"]["id"], "club_invitation")
    r = await client.post(f"{N}/{o.id}/actions/decline", headers=other["h"])
    assert r.status_code == 200 and r.json()["action_state"] == "declined"
    # the guest's invitation is not touched by the other invitee's action
    assert (await _find(sessionmaker, guest["user"]["id"], "club_invitation")).action_state == (
        "accepted"
    )


async def test_expired_invitation_is_410(client, sms, sessionmaker):
    cn, tq, guest, club = await _setup(client, sms, sessionmaker)
    r = await client.post(
        f"{API}/clubs/{club['id']}/invitations",
        headers=cn["h"],
        json={"invitee_id": guest["user"]["id"]},
    )
    await relay_outbox(sessionmaker)
    g = await _find(sessionmaker, guest["user"]["id"], "club_invitation")
    async with sessionmaker() as s:
        await s.execute(
            update(ClubInvitation)
            .where(ClubInvitation.id == uuid.UUID(r.json()["id"]))
            .values(expires_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    r = await client.post(f"{N}/{g.id}/actions/accept", headers=guest["h"])
    assert r.status_code == 410 and r.json()["code"] == "ACTION_EXPIRED"


async def test_match_confirm_settles_own_team_only(client, sessionmaker):
    w = await world(client, sessionmaker)
    p = w["p"]
    m = await finished_2_0(client, w)
    await relay_outbox(sessionmaker)
    tk = await _find(sessionmaker, p["TK"]["id"], "match_confirm_request")
    r = await client.post(f"{N}/{tk.id}/actions/confirm", headers=p["TK"]["h"])
    assert r.status_code == 200, r.text
    assert r.json()["action_state"] == "confirmed" and r.json()["result"]["team"] == "A"
    mq = await _find(sessionmaker, p["MQ"]["id"], "match_confirm_request")  # team A partner
    vd = await _find(sessionmaker, p["VD"]["id"], "match_confirm_request")  # team B
    assert mq.action_state == "confirmed" and vd.action_state is None
    r = await client.post(f"{N}/{mq.id}/actions/confirm", headers=p["MQ"]["h"])
    assert r.status_code == 409 and r.json()["code"] == "ACTION_ALREADY_HANDLED"
    # team B confirms through its own card; the source rules still apply (match confirmed)
    r = await client.post(f"{N}/{vd.id}/actions/confirm", headers=p["VD"]["h"])
    assert r.status_code == 200 and r.json()["result"]["status"] == "confirmed", (m, r.text)


# ------------------------------------------- guest_registration_pending (F05 UC-05-05 A2)
async def _guest_world(client, sessionmaker):
    from tests.conftest import make_club
    from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues

    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"])
    bcm = await fast_user(sessionmaker, "Tuấn Kiệt")
    await add_to_club(sessionmaker, club_id, bcm["id"], role="pro_committee")
    member = await fast_user(sessionmaker, "Văn Đức")
    await add_to_club(sessionmaker, club_id, member["id"])
    j = await new_session(
        client,
        sessionmaker,
        bcm["h"],
        club_id,
        audience="members_and_guests",
        guests_need_approval=True,
    )
    guest = await fast_user(sessionmaker, "Phúc An")
    r = await register(client, guest["h"], j["id"])
    assert r.json()["status"] == "pending_approval", r.text
    await relay_outbox(sessionmaker)
    return cn, bcm, member, guest, j, r.json()["id"]


async def test_guest_pending_notifies_managers_with_actions(client, sessionmaker):
    cn, bcm, member, guest, j, rid = await _guest_world(client, sessionmaker)
    for u in (cn, bcm):  # the creator (BCM) and the chairman, once each
        n = await _find(sessionmaker, u["id"], "guest_registration_pending")
        assert n.category == "session" and n.collapse_key == f"guest:{rid}"
        assert n.data["entity"] == {"type": "session_registration", "id": rid}
        assert n.data["route"] == f"/sessions/{j['id']}"
        assert [a["id"] for a in n.data["actions"]] == ["reject", "approve"]
        assert n.actor_id == uuid.UUID(guest["id"]) and "xin đánh vãng lai" in n.body
    async with sessionmaker() as s:
        for u in (member, guest):
            got = await s.scalars(
                select(Notification).where(
                    Notification.user_id == uuid.UUID(u["id"]),
                    Notification.type == "guest_registration_pending",
                )
            )
            assert got.all() == []


async def test_guest_approve_from_notification(client, sessionmaker, rt):
    from app.models import SessionRegistration

    cn, bcm, member, guest, j, rid = await _guest_world(client, sessionmaker)
    mine = await _find(sessionmaker, bcm["id"], "guest_registration_pending")
    r = await client.post(f"{N}/{mine.id}/actions/approve", headers=bcm["h"])
    assert r.status_code == 200, r.text
    assert r.json()["action_state"] == "approved"
    assert r.json()["result"]["status"] == "registered" and r.json()["result"]["slot_no"] == 1
    async with sessionmaker() as s:
        reg = await s.get(SessionRegistration, uuid.UUID(rid))
        assert reg.status == "registered" and str(reg.decided_by) == bcm["id"]
    # BR-11-28: the chairman's card is settled too; both channels get notification.updated
    other = await _find(sessionmaker, cn["id"], "guest_registration_pending")
    assert other.action_state == "approved" and other.read_at is None
    chans = {c for c, e, _ in rt if e == "notification.updated"}
    assert chans == {realtime.user_channel(cn["id"]), realtime.user_channel(bcm["id"])}
    r = await client.post(f"{N}/{other.id}/actions/reject", headers=cn["h"])
    assert r.status_code == 409 and r.json()["code"] == "ACTION_ALREADY_HANDLED"
    # the guest hears about it through the F05 event
    await relay_outbox(sessionmaker)
    g = await _find(sessionmaker, guest["id"], "guest_registration_approved")
    assert g.data["route"] == f"/sessions/{j['id']}"


async def test_guest_reject_from_notification(client, sessionmaker):
    from app.models import SessionRegistration

    cn, bcm, member, guest, j, rid = await _guest_world(client, sessionmaker)
    n = await _find(sessionmaker, cn["id"], "guest_registration_pending")
    r = await client.post(f"{N}/{n.id}/actions/reject", headers=cn["h"])
    assert r.status_code == 200 and r.json()["action_state"] == "rejected"
    async with sessionmaker() as s:
        assert (await s.get(SessionRegistration, uuid.UUID(rid))).status == "cancelled"
    await relay_outbox(sessionmaker)
    assert (await _find(sessionmaker, guest["id"], "guest_registration_rejected")).id


async def test_guest_decided_on_session_screen_then_card(client, sessionmaker):
    cn, bcm, member, guest, j, rid = await _guest_world(client, sessionmaker)
    r = await client.post(f"{API}/sessions/{j['id']}/registrations/{rid}/approve", headers=cn["h"])
    assert r.status_code == 200
    n = await _find(sessionmaker, bcm["id"], "guest_registration_pending")
    r = await client.post(f"{N}/{n.id}/actions/approve", headers=bcm["h"])
    assert r.status_code == 409 and r.json()["code"] == "ACTION_ALREADY_HANDLED"
    assert r.json()["details"]["action_state"] == "approved"
    assert r.json()["details"]["handled_by_name"]


async def test_guest_action_after_losing_the_role_is_403(client, sessionmaker):
    from app.models import SessionRegistration

    cn, bcm, member, guest, j, rid = await _guest_world(client, sessionmaker)
    n = await _find(sessionmaker, bcm["id"], "guest_registration_pending")
    async with sessionmaker() as s:
        await s.execute(
            update(ClubMemberRole)
            .where(
                ClubMemberRole.club_member_id
                == select(ClubMember.id)
                .where(ClubMember.user_id == uuid.UUID(bcm["id"]))
                .scalar_subquery(),
                ClubMemberRole.role == "pro_committee",
            )
            .values(revoked_at=utcnow())
        )
        await s.commit()
    r = await client.post(f"{N}/{n.id}/actions/approve", headers=bcm["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    async with sessionmaker() as s:
        assert (await s.get(SessionRegistration, uuid.UUID(rid))).status == "pending_approval"
        assert (await s.get(Notification, n.id)).action_state is None
