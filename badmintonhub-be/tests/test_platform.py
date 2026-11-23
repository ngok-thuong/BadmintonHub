"""Platform pieces: phone normalisation, rate limiter, outbox relay, idempotency, cursor."""

import uuid

import fakeredis
import pytest
from sqlalchemy import select

from app.core import events
from app.core.errors import AppError
from app.core.pagination import decode_cursor, encode_cursor
from app.core.redis import Limit, RateLimiter
from app.models import OutboxEvent
from app.services.identity.phone import mask_phone, normalize_vn_phone
from app.workers.jobs.platform import relay_outbox


@pytest.mark.parametrize(
    "raw", ["0912345386", "912 345 386", "84912345386", "+84 912-345-386", "+840912345386"]
)
def test_normalize_vn_phone(raw):
    assert normalize_vn_phone(raw) == "+84912345386"


@pytest.mark.parametrize("raw", ["", "012345678", "+1 202 555 0100", "0212345678", "09123", "abc"])
def test_normalize_rejects(raw):
    with pytest.raises(AppError) as e:
        normalize_vn_phone(raw)
    assert e.value.code == "PHONE_INVALID"


def test_mask_phone():
    assert mask_phone("+84912345386") == "+84 912 ••• 386"


async def test_rate_limiter_sliding_window():
    r = fakeredis.FakeAsyncRedis(decode_responses=True)
    lim = RateLimiter(r)
    L = Limit("t:x", 2, 60)
    assert (await lim.consume(L)).allowed and (await lim.consume(L)).allowed
    res = await lim.consume(L)
    assert not res.allowed and 0 < res.retry_after_s <= 60


async def test_outbox_relay_delivers_and_retries(sessionmaker):
    seen: list[str] = []
    calls = {"n": 0}

    @events.subscribe("test.ok")
    async def _ok(ev: OutboxEvent) -> None:
        seen.append(ev.event_type)

    @events.subscribe("test.flaky")
    async def _flaky(ev: OutboxEvent) -> None:
        calls["n"] += 1
        if calls["n"] == 1:
            raise RuntimeError("boom")

    async with sessionmaker() as s:
        events.publish(s, "test.ok", "x", uuid.uuid4(), {"a": 1})
        events.publish(s, "test.flaky", "x", uuid.uuid4())
        await s.commit()
    assert await relay_outbox(sessionmaker) == 2
    async with sessionmaker() as s:
        rows = {e.event_type: e for e in (await s.scalars(select(OutboxEvent))).all()}
    assert rows["test.ok"].published_at is not None and seen == ["test.ok"]
    assert rows["test.flaky"].published_at is None and rows["test.flaky"].attempts == 1
    assert await relay_outbox(sessionmaker) == 1  # retried, now succeeds
    assert await relay_outbox(sessionmaker) == 0


def test_cursor_roundtrip():
    c = encode_cursor("2026-11-22T10:00:00+00:00", "abc")
    assert decode_cursor(c) == ("2026-11-22T10:00:00+00:00", "abc")
    with pytest.raises(AppError):
        decode_cursor("!!!")


async def test_cors_accepts_any_localhost_port_in_development(client):
    """flutter web picks a random port: preflight from localhost:<any> must pass in dev."""
    r = await client.options(
        "/api/v1/auth/otp/request",
        headers={"Origin": "http://localhost:53421", "Access-Control-Request-Method": "POST"},
    )
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] == "http://localhost:53421"
    r = await client.options(
        "/api/v1/auth/otp/request",
        headers={"Origin": "https://evil.example", "Access-Control-Request-Method": "POST"},
    )
    assert "access-control-allow-origin" not in r.headers
