"""F11 BR-11-04 collapse-update in the database and the Redis unread-count cache (§6.1)."""

import uuid
from datetime import timedelta

import pytest
from redis.exceptions import ConnectionError as RedisConnectionError
from sqlalchemy import select, update

from app.core import realtime
from app.core.db import utcnow
from app.core.events import publish
from app.models import Notification
from app.services.notifications import unread as unread_mod
from app.services.notifications.push import purge_old
from app.services.notifications.service import Draft, NotificationService
from app.workers.jobs.platform import relay_outbox
from tests.conftest import add_to_club, make_club
from tests.test_clubs_helpers import API
from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues

N = f"{API}/me/notifications"


async def _rows(sm, user_id, type_=None) -> list[Notification]:
    async with sm() as s:
        q = select(Notification).where(Notification.user_id == uuid.UUID(str(user_id)))
        if type_:
            q = q.where(Notification.type == type_)
        return list((await s.scalars(q.order_by(Notification.created_at))).all())


# ------------------------------------------------------------------- collapse
async def test_same_collapse_key_updates_the_unread_row(client, sessionmaker):
    u = await fast_user(sessionmaker, "Văn Đức")
    uid, sid = uuid.UUID(u["id"]), str(uuid.uuid4())
    async with sessionmaker() as s:
        svc = NotificationService(s)
        (a,) = await svc.create(uuid.uuid4(), [Draft(uid, **_kw(sid, "A"))])
        assert svc.collapsed == set()
        await s.commit()
    ev2 = uuid.uuid4()
    async with sessionmaker() as s:
        svc = NotificationService(s)
        (b,) = await svc.create(ev2, [Draft(uid, **_kw(sid, "B"))])
        assert b.id == a.id and svc.collapsed == {a.id}
        await s.commit()
    (row,) = await _rows(sessionmaker, uid)
    assert '"B"' in row.body and row.created_at > a.created_at and row.push_due_at is not None
    # replaying the same event changes nothing (BR-11-12)
    async with sessionmaker() as s:
        assert await NotificationService(s).create(ev2, [Draft(uid, **_kw(sid, "B"))]) == []
        await s.commit()
    # once read, the next one is a new card
    async with sessionmaker() as s:
        await s.execute(update(Notification).values(read_at=utcnow()))
        await s.commit()
        svc = NotificationService(s)
        (c,) = await svc.create(uuid.uuid4(), [Draft(uid, **_kw(sid, "C"))])
        assert c.id != a.id and svc.collapsed == set()
        await s.commit()
    assert len(await _rows(sessionmaker, uid)) == 2
    # another session or another user is another key
    async with sessionmaker() as s:
        other = await NotificationService(s).create(
            uuid.uuid4(), [Draft(uid, **_kw(str(uuid.uuid4()), "D"))]
        )
        await s.commit()
    assert other[0].id != c.id


def _kw(sid: str, title: str) -> dict:
    return {
        "type": "session_updated",
        "params": {"title": title, "when": "19:30", "session_id": sid},
    }


async def test_handled_action_card_is_never_overwritten(client, sessionmaker):
    u = await fast_user(sessionmaker, "Lan Ngọc")
    uid = uuid.UUID(u["id"])
    params = {"actor": "A", "club": "C", "club_id": "c", "request_id": "r1"}
    async with sessionmaker() as s:
        (a,) = await NotificationService(s).create(
            uuid.uuid4(), [Draft(uid, "join_request", params)]
        )
        a.action_state = "approved"  # handled by another approver, still unread for this one
        await s.commit()
        (b,) = await NotificationService(s).create(
            uuid.uuid4(), [Draft(uid, "join_request", params)]
        )
        await s.commit()
    assert b.id != a.id


async def test_relay_sends_notification_updated_for_a_collapsed_card(
    client, sessionmaker, monkeypatch
):
    sent: list[tuple[str, str, dict]] = []

    async def fake(channel, event, data, **kw):
        sent.append((channel, event, data))

    monkeypatch.setattr(realtime, "publish", fake)
    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    m = await fast_user(sessionmaker, "Văn Đức")
    await add_to_club(sessionmaker, club_id, m["id"])
    j = await new_session(client, sessionmaker, cn["h"], club_id)
    assert (await register(client, m["h"], j["id"])).status_code == 201
    await relay_outbox(sessionmaker)
    sid = uuid.UUID(j["id"])
    for _ in range(2):
        async with sessionmaker() as s:
            publish(s, "session.changed", "session", sid, {"fields": ["start_at"]})
            await s.commit()
        sent.clear()
        await relay_outbox(sessionmaker)
    (row,) = await _rows(sessionmaker, m["id"], "session_updated")
    mine = [(e, d) for c, e, d in sent if c == realtime.user_channel(m["id"])]
    assert [e for e, _ in mine] == ["notification.updated", "unread_count"]
    assert mine[0][1]["collapsed"] is True and mine[0][1]["notification"]["id"] == str(row.id)


# ---------------------------------------------------------------- unread cache
async def _seed(sm, user_id, n, category="session"):
    async with sm() as s:
        for i in range(n):
            s.add(
                Notification(
                    user_id=uuid.UUID(str(user_id)),
                    category=category,
                    type="x",
                    title=f"t{i}",
                    body="b",
                    data={"route": "/notifications"},
                )
            )
        await s.commit()


async def _count(client, h) -> dict:
    r = await client.get(f"{N}/unread-count", headers=h)
    assert r.status_code == 200, r.text
    return r.json()


async def test_unread_count_is_cached_and_invalidated(client, sessionmaker, redis):
    u = await fast_user(sessionmaker, "Văn Đức")
    await _seed(sessionmaker, u["id"], 3)
    assert (await _count(client, u["h"]))["total"] == 3
    # a write that bypasses the service is not seen: the value comes from Redis
    await _seed(sessionmaker, u["id"], 1, "fund")
    assert (await _count(client, u["h"]))["total"] == 3
    # read -> invalidated
    nid = (await _rows(sessionmaker, u["id"]))[0].id
    assert (await client.post(f"{N}/{nid}:read", headers=u["h"])).status_code == 200
    got = await _count(client, u["h"])
    assert got["total"] == 3 and got["fund"] == 1
    # read-all -> invalidated
    await _seed(sessionmaker, u["id"], 1)
    await client.post(f"{API}/me/notifications:read-all", headers=u["h"], json={"filter": "fund"})
    assert (await _count(client, u["h"])) == {"total": 3, "session_match": 3, "fund": 0, "club": 0}
    # delete -> invalidated
    await _seed(sessionmaker, u["id"], 1)
    assert (await client.delete(f"{N}/{nid}", headers=u["h"])).status_code == 204
    assert (await _count(client, u["h"]))["total"] == 4


async def test_new_notification_from_the_relay_invalidates(client, sessionmaker):
    u = await fast_user(sessionmaker, "Văn Đức")
    assert (await _count(client, u["h"]))["total"] == 0
    async with sessionmaker() as s:
        publish(s, "auth.logout_all", "user", uuid.UUID(u["id"]), {"sessions": 2})
        await s.commit()
    await relay_outbox(sessionmaker)
    assert (await _count(client, u["h"]))["total"] == 1


async def test_action_invalidates_every_touched_user(client, sms, sessionmaker):
    from tests.conftest import onboarded
    from tests.test_clubs_helpers import create_club

    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    tq = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    guest = await onboarded(client, sms, "+84904444444", "Phúc An")
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], tq["user"]["id"], role="treasurer")
    await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=guest["h"], json={})
    await relay_outbox(sessionmaker)
    before = (await _count(client, cn["h"]))["total"]
    (n,) = await _rows(sessionmaker, cn["user"]["id"], "join_request")
    assert (await client.post(f"{N}/{n.id}/actions/approve", headers=cn["h"])).status_code == 200
    assert (await _count(client, cn["h"]))["total"] == before - 1


async def test_redis_errors_fall_back_to_the_database(client, sessionmaker, redis, monkeypatch):
    u = await fast_user(sessionmaker, "Văn Đức")
    await _seed(sessionmaker, u["id"], 2)

    async def boom(*a, **kw):
        raise RedisConnectionError("down")

    monkeypatch.setattr(redis, "get", boom)
    monkeypatch.setattr(redis, "set", boom)
    assert (await _count(client, u["h"]))["total"] == 2
    await _seed(sessionmaker, u["id"], 1)
    assert (await _count(client, u["h"]))["total"] == 3  # nothing cached
    # invalidation never raises either
    nid = (await _rows(sessionmaker, u["id"]))[0].id
    assert (await client.post(f"{N}/{nid}:read", headers=u["h"])).status_code == 200


async def test_count_racing_an_invalidation_is_not_kept(sessionmaker, redis, monkeypatch):
    """A count read before a concurrent commit lands under the old generation."""
    u = await fast_user(sessionmaker, "Văn Đức")
    uid = uuid.UUID(u["id"])
    await _seed(sessionmaker, uid, 1)
    real = NotificationService.unread_count

    async def racing(self, user_id):
        out = await real(self, user_id)  # stale: the other writer commits right after
        await _seed(sessionmaker, uid, 1)
        await unread_mod.invalidate_unread([uid], redis)
        return out

    monkeypatch.setattr(NotificationService, "unread_count", racing)
    async with sessionmaker() as s:
        assert (await unread_mod.cached_unread_count(s, uid, redis)).total == 1
    monkeypatch.setattr(NotificationService, "unread_count", real)
    async with sessionmaker() as s:
        assert (await unread_mod.cached_unread_count(s, uid, redis)).total == 2


@pytest.mark.parametrize("unread", [True, False])
async def test_purge_invalidates_owners_of_purged_unread_rows(client, sessionmaker, redis, unread):
    u = await fast_user(sessionmaker, "Văn Đức")
    await _seed(sessionmaker, u["id"], 1)
    async with sessionmaker() as s:
        await s.execute(
            update(Notification).values(
                created_at=utcnow() - timedelta(days=91), read_at=None if unread else utcnow()
            )
        )
        await s.commit()
    first = (await _count(client, u["h"]))["total"]
    assert first == (1 if unread else 0)
    assert await purge_old(sessionmaker) == 1
    assert (await _count(client, u["h"]))["total"] == 0
