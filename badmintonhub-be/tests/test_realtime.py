"""Realtime hub (Redis pub/sub), channel access and the /api/v1/ws protocol."""

import asyncio
import uuid
from typing import Any

import fakeredis
import pytest
from starlette.testclient import TestClient

from app.core import realtime
from app.core.realtime import Hub
from app.core.redis import get_redis
from app.main import app
from app.workers.jobs.platform import relay_outbox
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, create_club


class Conn:
    def __init__(self, user_id: uuid.UUID | None = None) -> None:
        self.user_id = user_id or uuid.uuid4()
        self.got: list[dict[str, Any]] = []
        self.broken = False

    async def send_json(self, data: dict[str, Any]) -> None:
        if self.broken:
            raise RuntimeError("socket closed")
        self.got.append(data)


async def _settle(cond, tries=50):
    for _ in range(tries):
        if cond():
            return
        await asyncio.sleep(0.02)
    raise AssertionError("condition not reached")


@pytest.fixture
async def hub(redis):
    h = Hub(redis)
    await h.start()
    yield h
    await h.stop()


async def test_publish_reaches_subscribers_through_redis(hub, redis):
    a, b, other = Conn(), Conn(), Conn()
    hub.subscribe(a, "session:1")
    hub.subscribe(b, "session:1")
    hub.subscribe(other, "session:2")
    await realtime.publish("session:1", "slots", {"registered": 7}, redis=redis)
    await _settle(lambda: a.got and b.got)
    frame = {"type": "event", "channel": "session:1", "event": "slots", "data": {"registered": 7}}
    assert a.got == [frame] and b.got == [frame] and other.got == []
    hub.unsubscribe(b, "session:1")
    await realtime.publish("session:1", "slots", {}, redis=redis)
    await _settle(lambda: len(a.got) == 2)
    assert len(b.got) == 1


async def test_only_filter_and_dead_socket_cleanup(hub, redis):
    a, b = Conn(), Conn()
    hub.subscribe(a, "club:1:fund")
    hub.subscribe(b, "club:1:fund")
    await realtime.publish(
        "club:1:fund", "expense_status", {"s": "pending"}, only=[a.user_id], redis=redis
    )
    await _settle(lambda: a.got)
    assert b.got == []
    a.broken = True
    await realtime.publish("club:1:fund", "balance_changed", {}, redis=redis)
    await _settle(lambda: b.got)
    assert hub.channels_of(a) == set() and hub.channels_of(b) == {"club:1:fund"}


async def test_publish_failure_never_raises():
    class Broken:
        async def publish(self, *a):
            raise ConnectionError("down")

    await realtime.publish("user:1", "x", {}, redis=Broken())  # type: ignore[arg-type]


# --------------------------------------------- relay -> realtime + notification
async def test_relay_pushes_notification_and_unread_over_user_channel(
    client, sms, sessionmaker, redis, push, hub
):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    guest = await onboarded(client, sms, "+84904444444", "Phúc An")
    r = await client.put(
        f"{API}/me/devices/{uuid.uuid4()}",
        headers=cn["h"],
        json={"platform": "android", "push_token": "tok-cn", "timezone": "Asia/Ho_Chi_Minh"},
    )
    assert r.status_code == 200
    club = await create_club(client, cn["h"])
    conn = Conn(uuid.UUID(cn["user"]["id"]))
    hub.subscribe(conn, realtime.user_channel(conn.user_id))
    await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=guest["h"], json={})
    await relay_outbox(sessionmaker)
    await _settle(lambda: len(conn.got) >= 2)
    kinds = [f["event"] for f in conn.got]
    assert "notification.created" in kinds and "unread_count" in kinds
    created = next(f for f in conn.got if f["event"] == "notification.created")["data"]
    assert created["type"] == "join_request" and created["read_at"] is None
    unread = [f for f in conn.got if f["event"] == "unread_count"][-1]["data"]
    assert unread["total"] == 1 and unread["club"] == 1
    # push went out after the commit, to the chairman's device (outside quiet hours or deferred)
    from app.services.notifications.settings import in_quiet_hours, quiet_from

    pushed = [m for m in push.sent if m.data["type"] == "join_request"]
    from app.core.db import utcnow

    if not in_quiet_hours(quiet_from(None), "Asia/Ho_Chi_Minh", utcnow()):
        assert len(pushed) == 1 and pushed[0].token == "tok-cn" and pushed[0].channel_id == "club"
    # reading it pushes notification.updated + a fresh unread_count to the same channel
    conn.got.clear()
    r = await client.post(f"{API}/me/notifications/{created['id']}:read", headers=cn["h"])
    assert r.status_code == 200
    await _settle(lambda: len(conn.got) >= 2)
    assert {f["event"] for f in conn.got} == {"notification.updated", "unread_count"}
    assert [f for f in conn.got if f["event"] == "unread_count"][0]["data"]["total"] == 0


async def test_session_events_reach_session_channel(client, sessionmaker, hub):
    from tests.conftest import make_club
    from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues

    await seed_venues(sessionmaker)
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club_id = await make_club(sessionmaker, cn["id"])
    s = await new_session(client, sessionmaker, cn["h"], club_id)
    conn = Conn(uuid.UUID(cn["id"]))
    hub.subscribe(conn, realtime.session_channel(s["id"]))
    r = await register(client, cn["h"], s["id"])
    assert r.status_code == 201, r.text
    await relay_outbox(sessionmaker)
    await _settle(lambda: any(f["event"] == "slots" for f in conn.got))
    slots = [f for f in conn.got if f["event"] == "slots"][-1]
    assert slots["channel"] == f"session:{s['id']}"
    assert slots["data"] == {
        "session_id": s["id"],
        "status": "open",
        "capacity": 8,
        "registered": 1,
        "waitlisted": 0,
    }


async def test_fund_events_reach_fund_channel_with_audience(client, sessionmaker, hub):
    """balance_changed to every subscriber; expense_status only to the people involved."""
    from sqlalchemy import select

    from app.core.events import publish
    from app.models import Fund
    from tests.conftest import add_to_club, make_club
    from tests.test_sessions_helpers import fast_user

    cn = await fast_user(sessionmaker, "Minh Hoàng")
    tq = await fast_user(sessionmaker, "Lan Ngọc")
    tv = await fast_user(sessionmaker, "Văn Đức")
    club_id = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club_id, tq["id"], role="treasurer")
    await add_to_club(sessionmaker, club_id, tv["id"])
    conns = {k: Conn(uuid.UUID(u["id"])) for k, u in (("cn", cn), ("tq", tq), ("tv", tv))}
    for c in conns.values():
        hub.subscribe(c, realtime.fund_channel(club_id))
    async with sessionmaker() as s:
        fund_id = await s.scalar(select(Fund.id).where(Fund.club_id == club_id))
        publish(s, "fund.balance_changed", "fund", fund_id, {"balance": 1})
        publish(
            s,
            "expense.submitted",
            "fund",
            fund_id,
            {
                "expense_request_id": str(uuid.uuid4()),
                "code": "EXP-1",
                "amount": 1000,
                "requested_by": tv["id"],
                "approver_ids": [tq["id"]],
            },
        )
        await s.commit()
    await relay_outbox(sessionmaker)
    await _settle(lambda: all(c.got for c in conns.values()) and conns["tq"].got[1:])
    for c in conns.values():
        assert [f["event"] for f in c.got if f["event"] == "balance_changed"] == ["balance_changed"]
    status = {k: [f for f in c.got if f["event"] == "expense_status"] for k, c in conns.items()}
    assert len(status["tq"]) == 1 and status["tq"][0]["data"]["status"] == "pending"
    assert len(status["tv"]) == 1  # the creator
    assert len(status["cn"]) == 1  # chairman holds fund.expense.approve
    # an unrelated member would get none: balance data carries ids only, never amounts
    assert "balance" not in conns["tv"].got[0]["data"]


# ------------------------------------------------------------------ WebSocket
@pytest.fixture
def ws_client(client, monkeypatch):
    """Starlette TestClient over the same app. It runs the app in its own event loop and
    fakeredis objects are loop-bound, so every connection here is a fresh FakeAsyncRedis on one
    shared FakeServer (what several API instances sharing a real Redis would look like)."""
    server = fakeredis.FakeServer()

    def make() -> fakeredis.FakeAsyncRedis:
        return fakeredis.FakeAsyncRedis(server=server, decode_responses=True)

    class Shim:
        @staticmethod
        def from_url(*a: Any, **k: Any) -> fakeredis.FakeAsyncRedis:
            return make()

    async def _redis():
        yield make()

    monkeypatch.setattr("app.core.redis.Redis", Shim)
    monkeypatch.setattr("app.core.redis._client", None)
    app.dependency_overrides[get_redis] = _redis
    with TestClient(app) as tc:
        tc.make_redis = make  # type: ignore[attr-defined]
        yield tc


def _auth(ws, token):
    ws.send_json({"type": "auth", "token": token})
    return ws.receive_json()


async def test_ws_auth_sub_ping_and_channel_access(client, sms, sessionmaker, ws_client):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    outsider = await onboarded(client, sms, "+84904444444", "Phúc An")
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], outsider["user"]["id"])  # now a member too
    other = await onboarded(client, sms, "+84905555555", "Khách")
    me = cn["user"]["id"]

    def run() -> None:
        with ws_client.websocket_connect("/api/v1/ws") as ws:
            assert _auth(ws, cn["access_token"]) == {"type": "auth_ok", "user_id": me}
            first = ws.receive_json()  # initial unread_count on user:{id}
            assert first["event"] == "unread_count" and first["channel"] == f"user:{me}"
            ws.send_json({"type": "ping"})
            assert ws.receive_json() == {"type": "pong"}
            for ch in (f"club:{club['id']}:fund", f"user:{me}"):
                ws.send_json({"type": "sub", "channel": ch})
                assert ws.receive_json() == {"type": "subscribed", "channel": ch}
            for bad in (f"user:{other['user']['id']}", f"match:{uuid.uuid4()}", "nonsense"):
                ws.send_json({"type": "sub", "channel": bad})
                assert ws.receive_json() == {"type": "error", "code": "FORBIDDEN", "channel": bad}
            ws.send_json({"type": "unsub", "channel": f"club:{club['id']}:fund"})
            assert ws.receive_json()["type"] == "unsubscribed"
            ws.send_json({"type": "dance"})
            assert ws.receive_json()["code"] == "BAD_MESSAGE"

    await asyncio.to_thread(run)


async def test_ws_rejects_bad_first_frame_and_token(client, sms, ws_client):
    from starlette.websockets import WebSocketDisconnect

    def run(first: dict) -> int:
        with ws_client.websocket_connect("/api/v1/ws") as ws:
            ws.send_json(first)
            err = ws.receive_json()
            assert err["type"] == "error" and err["code"] == "UNAUTHORIZED"
            with pytest.raises(WebSocketDisconnect) as e:
                ws.receive_json()
            return e.value.code

    assert await asyncio.to_thread(run, {"type": "sub", "channel": "x"}) == 4401
    assert await asyncio.to_thread(run, {"type": "auth", "token": "garbage"}) == 4401


async def test_ws_receives_events_published_on_redis(client, sms, ws_client):
    """A message published to Redis (another API instance) reaches the open socket."""
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    me = cn["user"]["id"]
    loop = asyncio.get_running_loop()
    publisher = ws_client.make_redis()

    def run() -> dict:
        with ws_client.websocket_connect("/api/v1/ws") as ws:
            _auth(ws, cn["access_token"])
            ws.receive_json()
            fut = asyncio.run_coroutine_threadsafe(
                realtime.publish(
                    f"user:{me}", "notification.created", {"id": "n1"}, redis=publisher
                ),
                loop,
            )
            fut.result(5)
            return ws.receive_json()

    frame = await asyncio.to_thread(run)
    assert frame == {
        "type": "event",
        "channel": f"user:{me}",
        "event": "notification.created",
        "data": {"id": "n1"},
    }
