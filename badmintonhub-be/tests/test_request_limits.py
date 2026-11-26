"""Request-layer limits of docs/backend/SECURITY_REVIEW.md §3: O-1 (client IP behind trusted
proxies), O-2 (global per-user / per-IP rate limit), O-3 (WebSocket caps)."""

import asyncio
import ipaddress

import pytest
from starlette.websockets import WebSocketDisconnect

from app.core import ws_guard
from app.core.client_ip import parse_networks, resolve_client_ip
from app.core.config import settings
from tests.conftest import onboarded
from tests.test_realtime import _auth, ws_client  # noqa: F401 - fixture

API = "/api/v1"
PROXY = "10.0.0.5"


class _FrozenTime:
    """Stands in for the ``time`` module of a limiter so a window never rolls mid-test."""

    def __init__(self, now: float = 1_800_000_030.0) -> None:
        self.now = now

    def time(self) -> float:
        return self.now


@pytest.fixture
def frozen(monkeypatch):
    t = _FrozenTime()
    monkeypatch.setattr("app.core.redis.time", t)
    monkeypatch.setattr("app.core.ws_guard.time", t)
    return t


# ------------------------------------------------------------- O-1: client IP
NETS = parse_networks("10.0.0.0/8, 192.168.1.1")


@pytest.mark.parametrize(
    ("peer", "xff", "expected"),
    [
        ("203.0.113.9", ["1.1.1.1"], "203.0.113.9"),  # untrusted peer: header is ignored
        (PROXY, [], PROXY),  # trusted proxy that sent no header
        (PROXY, ["203.0.113.9"], "203.0.113.9"),
        # the client prepends a fake hop: rightmost untrusted wins
        (PROXY, ["6.6.6.6, 203.0.113.9"], "203.0.113.9"),
        (PROXY, ["203.0.113.9, 10.1.1.1"], "203.0.113.9"),  # two proxies in a row
        (PROXY, ["6.6.6.6", "203.0.113.9, 192.168.1.1"], "203.0.113.9"),  # repeated headers
        (PROXY, ["10.9.9.9, 10.1.1.1"], "10.9.9.9"),  # only proxies: leftmost
        (PROXY, ["not-an-ip, 10.1.1.1"], "10.1.1.1"),  # garbage: last hop we trust
        ("::ffff:10.0.0.5", ["203.0.113.9"], "203.0.113.9"),  # IPv4-mapped peer
        ("testclient", ["203.0.113.9"], "testclient"),  # not an address at all
        (None, ["203.0.113.9"], None),
    ],
)
def test_resolve_client_ip(peer, xff, expected):
    assert resolve_client_ip(peer, xff, NETS) == expected


def test_no_trusted_proxies_means_header_ignored():
    assert resolve_client_ip(PROXY, ["203.0.113.9"], ()) == PROXY
    assert parse_networks("") == ()
    assert parse_networks("2001:db8::/32") == (ipaddress.ip_network("2001:db8::/32"),)
    with pytest.raises(ValueError):
        parse_networks("10.0.0.0/8, nonsense")


async def test_bank_webhook_allowlist_uses_forwarded_ip_only_via_trusted_proxy(client, monkeypatch):
    """An IP that passes the allow-list reaches payload validation (400); one that does not is
    refused like a bad signature (401). The test client's peer address is 127.0.0.1."""
    monkeypatch.setattr(settings, "bank_webhook_ip_allowlist", ["203.0.113.9"])

    async def post(xff: str) -> int:
        r = await client.post(
            f"{API}/webhooks/bank/casso", content=b"{not json", headers={"X-Forwarded-For": xff}
        )
        return r.status_code

    assert await post("203.0.113.9") == 401  # spoofed: 127.0.0.1 is not a trusted proxy
    monkeypatch.setattr(settings, "trusted_proxies", "127.0.0.1")
    assert await post("203.0.113.9") == 400
    assert await post("203.0.113.9, 198.51.100.1") == 401  # rightmost untrusted hop


async def test_password_ip_limit_counts_real_clients_behind_proxy(client, monkeypatch):
    """Behind a trusted proxy, one client's failures no longer lock everybody else out."""
    monkeypatch.setattr(settings, "trusted_proxies", "127.0.0.0/8")
    monkeypatch.setattr(settings, "password_ip_max_failures", 2)

    async def login(ip: str, email: str) -> int:
        r = await client.post(
            f"{API}/auth/password/login",
            json={"email": email, "password": "sai mật khẩu rồi"},
            headers={"X-Forwarded-For": ip},
        )
        return r.status_code

    assert [await login("203.0.113.9", f"u{i}@gmail.com") for i in range(3)] == [401, 401, 429]
    assert await login("198.51.100.1", "khac@gmail.com") == 401


# ------------------------------------------------------------- O-2: global rate limit
async def test_user_limit_answers_rate_limited_envelope(client, sms, monkeypatch, frozen):
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    b = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    monkeypatch.setattr(settings, "rate_limit_user_per_minute", 3)
    frozen.now += 60  # the sign-up requests above counted in the previous window
    for _ in range(3):
        assert (await client.get(f"{API}/auth/me", headers=a["h"])).status_code == 200
    r = await client.get(f"{API}/auth/me", headers=a["h"])
    assert r.status_code == 429
    body = r.json()
    assert body["code"] == "RATE_LIMITED" and body["trace"].startswith("SC-429-")
    assert body["details"]["retry_after_s"] == 30  # frozen at :30 of the minute
    assert r.headers["retry-after"] == "30"
    # a write is refused too, before the endpoint runs
    w = await client.patch(f"{API}/me/profile", headers=a["h"], json={"bio": "x"})
    assert w.status_code == 429
    # another user has its own bucket
    assert (await client.get(f"{API}/auth/me", headers=b["h"])).status_code == 200
    # the next window starts over
    frozen.now += 60
    assert (await client.get(f"{API}/auth/me", headers=a["h"])).status_code == 200


async def test_ip_limit_for_requests_without_valid_token(client, monkeypatch, frozen):
    monkeypatch.setattr(settings, "rate_limit_ip_per_minute", 2)
    assert (await client.get(f"{API}/ping")).status_code == 200
    bad = {"Authorization": "Bearer not-a-jwt"}  # counts per IP, then answers 401
    assert (await client.get(f"{API}/auth/me", headers=bad)).status_code == 401
    r = await client.get(f"{API}/ping")
    assert r.status_code == 429 and r.json()["code"] == "RATE_LIMITED"
    # spoofed X-Forwarded-For from an untrusted peer: same bucket
    spoofed = await client.get(f"{API}/ping", headers={"X-Forwarded-For": "203.0.113.9"})
    assert spoofed.status_code == 429
    # behind a trusted proxy every real client has its own bucket
    monkeypatch.setattr(settings, "trusted_proxies", "127.0.0.1")
    ok = await client.get(f"{API}/ping", headers={"X-Forwarded-For": "203.0.113.9"})
    assert ok.status_code == 200
    # routes outside /api/v1 are not counted
    assert (await client.get("/health")).status_code == 200


async def test_limits_can_be_switched_off(client, monkeypatch, frozen):
    monkeypatch.setattr(settings, "rate_limit_ip_per_minute", 0)
    for _ in range(5):
        assert (await client.get(f"{API}/ping")).status_code == 200


def test_defaults_leave_room_for_the_load_test():
    """LOADTEST.md: the busiest scenario drives one user at about 300 requests per minute and
    the auth scenario sends about 1 100 unauthenticated requests per minute from one IP."""
    assert settings.rate_limit_user_per_minute >= 600
    assert settings.rate_limit_ip_per_minute >= 3000


# ------------------------------------------------------------- O-3: WebSocket caps
def _closed_with(ws) -> int:
    with pytest.raises(WebSocketDisconnect) as e:
        ws.receive_json()
    return e.value.code


async def test_ws_caps_connections_per_user(client, sms, ws_client, monkeypatch):  # noqa: F811
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    b = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    monkeypatch.setattr(settings, "ws_max_connections_per_user", 2)

    def opened(ws, token: str) -> dict:
        frame = _auth(ws, token)
        if frame["type"] == "auth_ok":
            ws.receive_json()  # unread_count
        return frame

    def run() -> None:
        with (
            ws_client.websocket_connect(f"{API}/ws") as w1,
            ws_client.websocket_connect(f"{API}/ws") as w2,
        ):
            assert opened(w1, a["access_token"])["type"] == "auth_ok"
            assert opened(w2, a["access_token"])["type"] == "auth_ok"
            with ws_client.websocket_connect(f"{API}/ws") as w3:
                assert _auth(w3, a["access_token"]) == {
                    "type": "error",
                    "code": "TOO_MANY_CONNECTIONS",
                }
                assert _closed_with(w3) == ws_guard.CLOSE_RATE_LIMITED
            with ws_client.websocket_connect(f"{API}/ws") as other:  # per user, not global
                assert opened(other, b["access_token"])["type"] == "auth_ok"
        # both sockets released their slot on close
        with (
            ws_client.websocket_connect(f"{API}/ws") as w4,
            ws_client.websocket_connect(f"{API}/ws") as w5,
        ):
            assert opened(w4, a["access_token"])["type"] == "auth_ok"
            assert opened(w5, a["access_token"])["type"] == "auth_ok"
            w4.send_json({"type": "ping"})
            assert w4.receive_json() == {"type": "pong"}

    await asyncio.to_thread(run)


async def test_ws_refuses_oversized_frames(client, sms, ws_client, monkeypatch):  # noqa: F811
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    monkeypatch.setattr(settings, "ws_max_frame_bytes", 2048)

    def run() -> None:
        with ws_client.websocket_connect(f"{API}/ws") as ws:  # even before auth
            ws.send_text("x" * 4096)
            assert ws.receive_json() == {"type": "error", "code": "FRAME_TOO_LARGE"}
            assert _closed_with(ws) == ws_guard.CLOSE_TOO_BIG
        with ws_client.websocket_connect(f"{API}/ws") as ws:
            assert _auth(ws, a["access_token"])["type"] == "auth_ok"
            ws.receive_json()
            ws.send_json({"type": "sub", "channel": "x" * 1500})  # under the cap: handled
            assert ws.receive_json()["code"] == "FORBIDDEN"
            ws.send_json({"type": "sub", "channel": "é" * 1500})  # 3 000 bytes in UTF-8
            assert ws.receive_json() == {"type": "error", "code": "FRAME_TOO_LARGE"}
            assert _closed_with(ws) == ws_guard.CLOSE_TOO_BIG

    await asyncio.to_thread(run)


async def test_ws_frame_rate_limit(client, sms, ws_client, monkeypatch, frozen):  # noqa: F811
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    monkeypatch.setattr(settings, "ws_max_frames_per_minute", 3)

    def run() -> None:
        with ws_client.websocket_connect(f"{API}/ws") as ws:
            assert _auth(ws, a["access_token"])["type"] == "auth_ok"  # auth is not counted
            ws.receive_json()
            for _ in range(3):
                ws.send_json({"type": "ping"})
                assert ws.receive_json() == {"type": "pong"}
            ws.send_json({"type": "ping"})
            assert ws.receive_json() == {"type": "error", "code": "RATE_LIMITED"}
            assert _closed_with(ws) == ws_guard.CLOSE_RATE_LIMITED

    await asyncio.to_thread(run)


def test_frame_budget_window():
    b = ws_guard.FrameBudget(per_minute=2)
    assert [b.allow(120.0), b.allow(130.0), b.allow(179.0)] == [True, True, False]
    assert b.allow(180.0)  # next minute
    assert all(ws_guard.FrameBudget(per_minute=0).allow(1.0) for _ in range(5))


async def test_stale_connection_slots_age_out(redis, frozen, monkeypatch):
    """A socket of a crashed instance never released its slot: it stops counting later."""
    import uuid

    monkeypatch.setattr(settings, "ws_max_connections_per_user", 1)
    uid = uuid.uuid4()
    assert await ws_guard.ConnectionSlot(redis, uid).acquire()
    assert not await ws_guard.ConnectionSlot(redis, uid).acquire()
    frozen.now += ws_guard.STALE_S + 1
    fresh = ws_guard.ConnectionSlot(redis, uid)
    assert await fresh.acquire()
    await fresh.release()
    assert await redis.zcard(f"ws:conns:{uid}") == 0
