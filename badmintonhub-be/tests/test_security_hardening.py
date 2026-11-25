"""Regression tests for the fixes of docs/backend/SECURITY_REVIEW.md (OWASP API Top 10 2023)."""

import asyncio
from collections.abc import AsyncIterator

import pytest
from httpx import ASGITransport, AsyncClient

from app.core import security
from app.core.config import settings
from app.core.errors import AppError
from app.main import create_app
from tests.conftest import onboarded
from tests.test_clubs_helpers import create_club
from tests.test_realtime import _auth, ws_client  # noqa: F401 - fixture

API = "/api/v1"


# ------------------------------------------------------------- API4: body size
async def test_declared_oversized_body_is_rejected_with_413(client, monkeypatch):
    monkeypatch.setattr(settings, "max_body_bytes", 1024)
    r = await client.post(f"{API}/webhooks/email/brevo?token=x", content=b"x" * 2048)
    assert r.status_code == 413
    body = r.json()
    assert body["code"] == "PAYLOAD_TOO_LARGE" and body["details"] == {"max_bytes": 1024}
    assert body["trace"].startswith("SC-413-")
    # a body within the limit still reaches the handler (401: webhook token not configured)
    ok = await client.post(f"{API}/webhooks/email/brevo?token=x", content=b"{}")
    assert ok.status_code == 401


async def test_streamed_oversized_body_is_rejected_with_413(client, monkeypatch):
    monkeypatch.setattr(settings, "max_body_bytes", 1024)

    async def chunks() -> AsyncIterator[bytes]:  # chunked: no Content-Length to check up front
        for _ in range(8):
            yield b"x" * 512

    r = await client.post(f"{API}/webhooks/email/brevo?token=x", content=chunks())
    assert "content-length" not in r.request.headers
    assert r.status_code == 413 and r.json()["code"] == "PAYLOAD_TOO_LARGE"


# ------------------------------------------------------------- API8: headers, docs
async def test_security_headers_on_every_response(client, monkeypatch):
    for path in ("/health", f"{API}/auth/me", "/no-such-path"):
        h = (await client.get(path)).headers
        assert h["x-content-type-options"] == "nosniff"
        assert h["x-frame-options"] == "DENY"
        assert h["referrer-policy"] == "no-referrer"
        assert "strict-transport-security" not in h  # test / development: plain HTTP
    monkeypatch.setattr(settings, "environment", "production")
    h = (await client.get("/health")).headers
    assert h["strict-transport-security"].startswith("max-age=31536000")


async def test_docs_and_schema_are_not_served_in_production(monkeypatch):
    async def statuses() -> list[int]:
        async with AsyncClient(transport=ASGITransport(app=create_app()), base_url="http://t") as c:
            return [(await c.get(p)).status_code for p in ("/docs", "/redoc", "/openapi.json")]

    assert await statuses() == [200, 200, 200]
    monkeypatch.setattr(settings, "environment", "production")
    assert await statuses() == [404, 404, 404]
    monkeypatch.setattr(settings, "environment", "staging")
    assert await statuses() == [200, 200, 200]


# ------------------------------------------------------------- API2: signing key
@pytest.mark.parametrize("env", ["staging", "production"])
def test_short_jwt_secret_is_refused_outside_development(monkeypatch, env):
    monkeypatch.setattr(settings, "environment", env)
    monkeypatch.setattr(settings, "jwt_secret", "short-secret")
    with pytest.raises(AppError) as e:
        security.create_access_token(security.uuid.uuid4(), security.uuid.uuid4())
    assert e.value.code == "SERVER_MISCONFIGURED"
    monkeypatch.setattr(settings, "jwt_secret", "k" * security.JWT_SECRET_MIN_LENGTH)
    assert security.create_access_token(security.uuid.uuid4(), security.uuid.uuid4())[0]


# ------------------------------------------------------------- API4: WS channels
async def test_ws_caps_channels_per_connection(client, sms, ws_client, monkeypatch):  # noqa: F811
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    club = await create_club(client, cn["h"])
    me, fund = f"user:{cn['user']['id']}", f"club:{club['id']}:fund"
    monkeypatch.setattr(settings, "ws_max_channels", 1)  # the own user channel fills it

    def run() -> None:
        with ws_client.websocket_connect(f"{API}/ws") as ws:
            assert _auth(ws, cn["access_token"])["type"] == "auth_ok"
            ws.receive_json()  # unread_count
            ws.send_json({"type": "sub", "channel": fund})
            assert ws.receive_json() == {
                "type": "error",
                "code": "TOO_MANY_CHANNELS",
                "channel": fund,
            }
            ws.send_json({"type": "sub", "channel": me})  # already held: not counted twice
            assert ws.receive_json() == {"type": "subscribed", "channel": me}
            ws.send_json({"type": "unsub", "channel": me})
            assert ws.receive_json()["type"] == "unsubscribed"
            ws.send_json({"type": "sub", "channel": fund})  # a slot is free again
            assert ws.receive_json() == {"type": "subscribed", "channel": fund}

    await asyncio.to_thread(run)
