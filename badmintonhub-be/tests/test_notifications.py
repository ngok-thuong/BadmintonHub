"""F11 notification centre: templates, event mapping, REST, quiet hours, blocks."""

import uuid
from datetime import UTC, datetime, timedelta

from sqlalchemy import select

from app.core import events
from app.core.db import utcnow
from app.models import Notification, OutboxEvent, UserBlock
from app.schemas.me import QuietHours
from app.services.notifications.service import Draft, NotificationService
from app.services.notifications.settings import in_quiet_hours
from app.services.notifications.templates import (
    CATALOG,
    ROUTE_WHITELIST,
    render,
    route_allowed,
    vnd,
)
from app.workers.jobs.platform import relay_outbox
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, create_club

N = f"{API}/me/notifications"


# ------------------------------------------------------------------ templates
def test_vnd_format():
    assert vnd(120000) == "120.000 ₫" and vnd(65000) == "65.000 ₫" and vnd(0) == "0 ₫"


def test_every_route_is_whitelisted():
    u = str(uuid.uuid4())
    ids = {
        k: u
        for k in (
            "club_id session_id match_id request_id invitation_id invite_id expense_id "
            "fund_id intent_id venue_id group_id post_id"
        ).split()
    }
    for t in CATALOG:
        r = render(t, {**ids, "period": "2026-11", "title": "x"})
        assert route_allowed(r.data["route"]), (t, r.data["route"])
        assert r.priority in ("high", "normal", "low") and r.title and r.body
    assert not route_allowed("/evil/path") and not route_allowed("/clubs/a/b/c/d")
    assert "/notifications" in ROUTE_WHITELIST


def test_render_join_request_has_actions_and_collapse():
    r = render(
        "join_request", {"actor": "Mai Trang", "club": "Q7", "club_id": "c1", "request_id": "r1"}
    )
    assert r.body == "Mai Trang xin vào Q7" and r.collapse_key == "join_request:r1"
    assert [a["id"] for a in r.data["actions"]] == ["reject", "approve"]
    assert r.data["query"] == {"tab": "requests", "focus": "r1"}


# ---------------------------------------------------------------- quiet hours
def test_quiet_hours_window():
    q = QuietHours()  # 22:00-06:00 default
    vn = lambda h, m=0: datetime(2026, 11, 24, h, m, tzinfo=UTC) - timedelta(hours=7)  # noqa: E731
    assert in_quiet_hours(q, "Asia/Ho_Chi_Minh", vn(23))
    assert in_quiet_hours(q, None, vn(5, 59))
    assert not in_quiet_hours(q, None, vn(6))
    assert not in_quiet_hours(q, None, vn(12))
    assert not in_quiet_hours(QuietHours(enabled=False), None, vn(23))
    assert in_quiet_hours(QuietHours(start="13:00", end="14:00"), None, vn(13, 30))
    # same instant, another time zone: 23:00 VN is 11:00 in New York
    assert not in_quiet_hours(q, "America/New_York", vn(23))


async def test_quiet_hours_endpoints_and_settings(client, sms):
    j = await onboarded(client, sms, "+84901234567")
    r = await client.get(f"{N}/quiet-hours", headers=j["h"])
    assert r.json() == {"enabled": True, "start": "22:00", "end": "06:00"}
    r = await client.put(
        f"{N}/quiet-hours", headers=j["h"], json={"start": "23:30", "enabled": True}
    )
    assert r.status_code == 200 and r.json()["start"] == "23:30" and r.json()["end"] == "06:00"
    s = (await client.get(f"{API}/me/settings", headers=j["h"])).json()
    assert s["notify"]["quiet_hours"]["start"] == "23:30"
    r = await client.patch(
        f"{API}/me/settings", headers=j["h"], json={"notify": {"quiet_hours": {"enabled": False}}}
    )
    assert r.json()["notify"]["quiet_hours"] == {"enabled": False, "start": "23:30", "end": "06:00"}
    bad = await client.put(f"{N}/quiet-hours", headers=j["h"], json={"start": "25:00"})
    assert bad.status_code == 422
    assert (await client.get(f"{N}/quiet-hours")).status_code == 401


# --------------------------------------------------------------- event mapping
async def _club_with_guest(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    tq = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    guest = await onboarded(client, sms, "+84904444444", "Phúc An")
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], tq["user"]["id"], role="treasurer")
    return cn, tq, guest, club


async def _notes(sessionmaker, user_id) -> list[Notification]:
    async with sessionmaker() as s:
        rows = await s.scalars(
            select(Notification)
            .where(Notification.user_id == uuid.UUID(user_id))
            .order_by(Notification.created_at)
        )
        return list(rows.all())


async def test_join_request_flow_notifies_approvers_then_applicant(client, sms, sessionmaker, push):
    cn, tq, guest, club = await _club_with_guest(client, sms, sessionmaker)
    r = await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=guest["h"], json={})
    rid = r.json()["request"]["id"]
    await relay_outbox(sessionmaker)
    for approver in (cn, tq):
        (n,) = [
            x
            for x in await _notes(sessionmaker, approver["user"]["id"])
            if x.type == "join_request"
        ]
        assert n.category == "club" and n.data["route"] == f"/clubs/{club['id']}/members"
        assert n.data["entity"]["id"] == rid and n.actor_id == uuid.UUID(guest["user"]["id"])
        assert [a["id"] for a in n.data["actions"]] == ["reject", "approve"]
    assert not [
        x for x in await _notes(sessionmaker, guest["user"]["id"]) if x.type == "join_request"
    ]
    await client.post(f"{API}/clubs/{club['id']}/join-requests/{rid}:approve", headers=tq["h"])
    await relay_outbox(sessionmaker)
    got = [x.type for x in await _notes(sessionmaker, guest["user"]["id"])]
    assert "join_request_approved" in got


async def test_replaying_an_event_creates_no_duplicates(client, sms, sessionmaker):
    cn, tq, guest, club = await _club_with_guest(client, sms, sessionmaker)
    await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=guest["h"], json={})
    await relay_outbox(sessionmaker)
    async with sessionmaker() as s:
        ev = await s.scalar(
            select(OutboxEvent).where(OutboxEvent.event_type == "club.join_requested")
        )
        before = len((await s.scalars(select(Notification))).all())
        from app.services.notifications.mapping import drafts_for

        drafts = await drafts_for(s, ev)
        assert await NotificationService(s).create(ev.id, drafts) == []
        await s.commit()
        assert len((await s.scalars(select(Notification))).all()) == before


async def test_failing_handler_rolls_back_only_that_event(sessionmaker):
    """The relay runs db handlers in a SAVEPOINT: nothing half-written survives a failure."""
    calls = {"n": 0}

    @events.subscribe_db("test.dbflaky")
    async def _h(ev, db):
        db.add(Notification(user_id=uuid.uuid4(), category="system", type="x", title="t", body="b"))
        calls["n"] += 1
        await db.flush()  # FK violation (random user) -> IntegrityError

    async with sessionmaker() as s:
        events.publish(s, "test.dbflaky", "x", uuid.uuid4())
        await s.commit()
    assert await relay_outbox(sessionmaker) == 1
    async with sessionmaker() as s:
        ev = await s.scalar(select(OutboxEvent).where(OutboxEvent.event_type == "test.dbflaky"))
        assert ev.published_at is None and ev.attempts == 1
        assert (await s.scalars(select(Notification))).all() == []


async def test_actor_never_notified_and_blocks_respected(client, sms, sessionmaker):
    cn, tq, guest, club = await _club_with_guest(client, sms, sessionmaker)
    me, other = uuid.UUID(cn["user"]["id"]), uuid.UUID(guest["user"]["id"])
    async with sessionmaker() as s:
        s.add(UserBlock(blocker_id=me, blocked_id=other))
        await s.commit()
        svc = NotificationService(s)
        ev_id = uuid.uuid4()
        params = {"actor": "A", "club": "C", "club_id": "c", "request_id": "r"}
        made = await svc.create(
            ev_id,
            [
                Draft(me, "join_request", params, actor_id=other),  # blocked (either direction)
                Draft(other, "join_request", params, actor_id=other),  # actor himself
                Draft(
                    me,
                    "dues_charged",
                    {"period": "2026-11", "amount": "1", "due": "1", "club_id": "c"},
                    actor_id=other,
                ),
                Draft(None, "join_request", params),
            ],
        )
        await s.commit()
    assert [n.type for n in made] == ["dues_charged"]  # money notices are exempt (BR-11-10)


# ------------------------------------------------------------------------ REST
async def _seed(sessionmaker, user_id, n=5, **over):
    async with sessionmaker() as s:
        base = utcnow()
        for i in range(n):
            s.add(
                Notification(
                    user_id=uuid.UUID(user_id),
                    category=over.get(
                        "category", ["session", "match", "fund", "club", "system"][i % 5]
                    ),
                    type="x",
                    title=f"t{i}",
                    body="b",
                    data={"route": "/notifications"},
                    created_at=base - timedelta(minutes=n - i),
                )
            )
        await s.commit()


async def test_list_filters_unread_read_delete(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    b = await onboarded(client, sms, "+84902222222")
    await _seed(sessionmaker, a["user"]["id"], 10)
    r = await client.get(N, headers=a["h"], params={"limit": 4})
    p1 = r.json()
    assert [x["title"] for x in p1["items"]] == ["t9", "t8", "t7", "t6"] and p1["next_cursor"]
    p2 = (
        await client.get(N, headers=a["h"], params={"limit": 4, "cursor": p1["next_cursor"]})
    ).json()
    assert [x["title"] for x in p2["items"]] == ["t5", "t4", "t3", "t2"]
    p3 = (
        await client.get(N, headers=a["h"], params={"limit": 4, "cursor": p2["next_cursor"]})
    ).json()
    assert [x["title"] for x in p3["items"]] == ["t1", "t0"] and p3["next_cursor"] is None
    assert (await client.get(N, headers=a["h"], params={"cursor": "!!"})).status_code == 422
    cnt = (await client.get(f"{N}/unread-count", headers=a["h"])).json()
    assert cnt == {"total": 10, "session_match": 4, "fund": 2, "club": 2}
    fund = (await client.get(N, headers=a["h"], params={"filter": "fund"})).json()["items"]
    assert len(fund) == 2 and {x["category"] for x in fund} == {"fund"}
    sm = (await client.get(N, headers=a["h"], params={"filter": "session_match"})).json()["items"]
    assert {x["category"] for x in sm} == {"session", "match"}
    assert (await client.get(N, headers=a["h"], params={"filter": "bogus"})).status_code == 422

    nid = p1["items"][0]["id"]
    r = await client.post(f"{N}/{nid}:read", headers=a["h"])
    first_read = r.json()["read_at"]
    assert first_read
    again = await client.post(f"{N}/{nid}:read", headers=a["h"])
    assert again.json()["read_at"] == first_read  # idempotent
    assert (await client.post(f"{N}/{nid}:read", headers=b["h"])).status_code == 404
    assert (await client.delete(f"{N}/{nid}", headers=b["h"])).status_code == 404

    r = await client.post(
        f"{API}/me/notifications:read-all", headers=a["h"], json={"filter": "fund"}
    )
    assert r.json()["updated"] == 2 and r.json()["unread"]["fund"] == 0
    assert r.json()["unread"]["total"] == 10 - 1 - 2 + (
        1 if p1["items"][0]["category"] == "fund" else 0
    )
    r = await client.post(f"{API}/me/notifications:read-all", headers=a["h"], json={})
    assert r.json()["unread"]["total"] == 0
    r = await client.post(f"{API}/me/notifications:read-all", headers=a["h"], json={})
    assert r.json()["updated"] == 0

    assert (await client.delete(f"{N}/{nid}", headers=a["h"])).status_code == 204
    assert (await client.delete(f"{N}/{nid}", headers=a["h"])).status_code == 404
    assert len((await client.get(N, headers=a["h"], params={"limit": 100})).json()["items"]) == 9


async def test_read_all_before_cutoff_only(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    await _seed(sessionmaker, a["user"]["id"], 4)
    cutoff = (utcnow() - timedelta(minutes=2, seconds=30)).isoformat()  # t0, t1 are older
    r = await client.post(
        f"{API}/me/notifications:read-all", headers=a["h"], json={"filter": "all", "before": cutoff}
    )
    assert r.json()["updated"] == 2 and r.json()["unread"]["total"] == 2


# ------------------------------------------------- more event -> notification maps
async def _types(sessionmaker, user_id) -> list[str]:
    return [n.type for n in await _notes(sessionmaker, user_id)]


async def test_session_last_slot_cancel_and_waitlist_notifications(client, sessionmaker):
    from tests.conftest import add_to_club, make_club
    from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues

    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"])
    members = []
    for i in range(10):
        u = await fast_user(sessionmaker, f"Người {i + 1}")
        await add_to_club(sessionmaker, club_id, u["id"])
        members.append(u)
    j = await new_session(client, sessionmaker, cn["h"], club_id, capacity=4)
    for u in members[:3]:  # 3 of 4 registered -> one slot left
        assert (await register(client, u["h"], j["id"])).status_code == 201
    await relay_outbox(sessionmaker)
    # created -> every other member; last slot -> members who are not registered, once
    assert "session_created" in await _types(sessionmaker, members[5]["id"])
    assert "session_created" not in await _types(sessionmaker, cn["id"])  # the creator
    for u in members[3:]:
        assert (await _types(sessionmaker, u["id"])).count("session_last_slot") == 1
    assert "session_last_slot" not in await _types(sessionmaker, members[0]["id"])
    n = next(
        x for x in await _notes(sessionmaker, members[4]["id"]) if x.type == "session_last_slot"
    )
    assert n.data["route"] == f"/sessions/{j['id']}" and "1 slot cuối" in n.title

    # fill it, queue one, cancel a registration -> the waitlisted user is promoted + notified
    assert (await register(client, members[3]["h"], j["id"])).status_code == 201
    assert (await register(client, members[4]["h"], j["id"])).json()["status"] == "waitlisted"
    r = await client.delete(f"/api/v1/sessions/{j['id']}/registrations/me", headers=members[0]["h"])
    assert r.status_code in (200, 204), r.text
    await relay_outbox(sessionmaker)
    got = await _notes(sessionmaker, members[4]["id"])
    promoted = [x for x in got if x.type == "waitlist_promoted"]
    assert len(promoted) == 1 and promoted[0].priority == "high"

    r = await client.post(
        f"/api/v1/sessions/{j['id']}/cancel", headers=cn["h"], json={"reason": "sân mất điện"}
    )
    assert r.status_code == 200, r.text
    await relay_outbox(sessionmaker)
    cancelled = [
        x for x in await _notes(sessionmaker, members[1]["id"]) if x.type == "session_cancelled"
    ]
    assert (
        len(cancelled) == 1
        and "sân mất điện" in cancelled[0].body
        and cancelled[0].priority == "high"
    )


async def test_fund_and_security_events(client, sessionmaker):
    from app.core.events import publish
    from app.models import Fund
    from tests.conftest import add_to_club, make_club
    from tests.test_sessions_helpers import fast_user

    cn = await fast_user(sessionmaker, "Minh Hoàng")
    tq = await fast_user(sessionmaker, "Lan Ngọc")
    tv = await fast_user(sessionmaker, "Văn Đức")
    club_id = await make_club(sessionmaker, cn["id"], name="CLB Smashers Q7")
    await add_to_club(sessionmaker, club_id, tq["id"], role="treasurer")
    await add_to_club(sessionmaker, club_id, tv["id"])
    async with sessionmaker() as s:
        fund_id = await s.scalar(select(Fund.id).where(Fund.club_id == club_id))
        exp = str(uuid.uuid4())
        base = {"expense_request_id": exp, "code": "EXP-1041", "amount": 120000}
        publish(
            s,
            "expense.submitted",
            "fund",
            fund_id,
            {**base, "requested_by": tv["id"], "approver_ids": [tq["id"]]},
        )
        publish(
            s,
            "expense.approved",
            "fund",
            fund_id,
            {**base, "approver_id": tq["id"], "requested_by": tv["id"]},
        )
        publish(
            s,
            "fund.standing_changed",
            "club",
            club_id,
            {"user_id": tv["id"], "member_id": exp, "standing": "restricted", "debt": 350000},
        )
        publish(s, "auth.logout_all", "user", uuid.UUID(tv["id"]), {"sessions": 2})
        await s.commit()
    await relay_outbox(sessionmaker)
    (req,) = [
        x for x in await _notes(sessionmaker, tq["id"]) if x.type == "expense_approval_request"
    ]
    assert "EXP-1041" in req.body and "120.000 ₫" in req.body
    assert req.data["route"] == f"/clubs/{club_id}/fund/approvals" and req.priority == "normal"
    tv_types = await _types(sessionmaker, tv["id"])
    assert "expense_approved" in tv_types and "member_restricted" in tv_types
    assert "security_logout_all" in tv_types
    assert (
        next(
            x for x in await _notes(sessionmaker, tv["id"]) if x.type == "security_logout_all"
        ).priority
        == "high"
    )
    # treasurer and chairman learn that the member is restricted, with the member's name
    for u in (cn, tq):
        r = next(x for x in await _notes(sessionmaker, u["id"]) if x.type == "member_restricted")
        assert r.body.startswith("Đức còn nợ") and "350.000 ₫" in r.body
    assert "expense_approved" not in await _types(
        sessionmaker, tq["id"]
    )  # the approver is the actor


async def test_new_login_only_when_another_device_exists(client, sms, sessionmaker):
    j = await onboarded(client, sms, "+84901111111")
    for inst in (uuid.uuid4(), uuid.uuid4()):
        r = await client.put(
            f"{API}/me/devices/{inst}", headers=j["h"], json={"platform": "android"}
        )
        assert r.status_code == 200
        await relay_outbox(sessionmaker)
    # the first install is the user themself; the second one raises the alert
    assert (await _types(sessionmaker, j["user"]["id"])).count("security_new_login") == 1
