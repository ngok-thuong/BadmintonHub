"""SECURITY_REVIEW §3 ops items: JWT key rotation (O-8), readiness probe (O-9) and the bank
webhook secret rotation (F08 BR-08-14)."""

import uuid
from collections.abc import AsyncGenerator
from datetime import timedelta

import jwt
import pytest
from sqlalchemy import update

from app.core import security
from app.core.config import settings
from app.core.db import get_db, utcnow
from app.core.errors import AppError
from app.core.redis import get_redis
from app.main import app
from app.models import Fund
from tests.conftest import onboarded
from tests.fund_helpers import ACCOUNT_NO, fund_row, u
from tests.fund_payment_helpers import SECRET, fund_club, txns, webhook
from tests.test_clubs_helpers import step_up

API = "/api/v1"
KEY_A = "a" * 48
KEY_B = "b" * 48
KEY_C = "c" * 48


def _token() -> str:
    return security.create_access_token(uuid.uuid4(), uuid.uuid4())[0]


# ------------------------------------------------------------- O-8: JWT key rotation
def test_jwt_rotate_then_verify(monkeypatch):
    monkeypatch.setattr(settings, "environment", "production")
    # Before any rotation: no kid configured, tokens carry no kid header.
    monkeypatch.setattr(settings, "jwt_secret", KEY_A)
    monkeypatch.setattr(settings, "jwt_kid", "")
    monkeypatch.setattr(settings, "jwt_previous_secrets", "")
    legacy = _token()
    assert "kid" not in jwt.get_unverified_header(legacy)
    assert security.decode_access_token(legacy)["typ"] == "access"

    # Rotation 1: B signs (kid k2), A stays accepted as k1.
    monkeypatch.setattr(settings, "jwt_secret", KEY_B)
    monkeypatch.setattr(settings, "jwt_kid", "k2")
    monkeypatch.setattr(settings, "jwt_previous_secrets", f"k1:{KEY_A}")
    fresh = _token()
    assert jwt.get_unverified_header(fresh)["kid"] == "k2"
    assert security.decode_access_token(fresh)["typ"] == "access"
    assert security.decode_access_token(legacy)["typ"] == "access"  # no kid -> falls back to A
    old_k1 = jwt.encode(
        jwt.decode(legacy, KEY_A, algorithms=["HS256"]), KEY_A, headers={"kid": "k1"}
    )
    assert security.decode_access_token(old_k1)["typ"] == "access"

    # Unknown kid, or a kid naming the wrong key, is refused.
    forged = jwt.encode(
        jwt.decode(legacy, KEY_A, algorithms=["HS256"]), KEY_C, headers={"kid": "k9"}
    )
    with pytest.raises(jwt.InvalidTokenError):
        security.decode_access_token(forged)
    mislabeled = jwt.encode(
        jwt.decode(legacy, KEY_A, algorithms=["HS256"]), KEY_A, headers={"kid": "k2"}
    )
    with pytest.raises(jwt.InvalidSignatureError):
        security.decode_access_token(mislabeled)

    # Rotation done: A is dropped, old tokens stop validating, B tokens keep working.
    monkeypatch.setattr(settings, "jwt_previous_secrets", "")
    with pytest.raises(jwt.InvalidSignatureError):
        security.decode_access_token(legacy)
    with pytest.raises(jwt.InvalidTokenError):
        security.decode_access_token(old_k1)
    assert security.decode_access_token(fresh)["typ"] == "access"


def test_tokens_without_kid_validate_against_the_current_key(monkeypatch):
    monkeypatch.setattr(settings, "jwt_secret", KEY_A)
    monkeypatch.setattr(settings, "jwt_kid", "")
    token = _token()
    monkeypatch.setattr(settings, "jwt_kid", "k1")  # kid introduced, same key
    monkeypatch.setattr(settings, "jwt_previous_secrets", f"k0:{KEY_C}")
    assert security.decode_access_token(token)["typ"] == "access"


@pytest.mark.parametrize(
    "previous",
    ["no-colon", ":secret", "k2:" + KEY_A, "k1:short", "k1:change-me"],
)
def test_bad_previous_keys_are_refused(monkeypatch, previous):
    monkeypatch.setattr(settings, "environment", "production")
    monkeypatch.setattr(settings, "jwt_secret", KEY_B)
    monkeypatch.setattr(settings, "jwt_kid", "k2")
    monkeypatch.setattr(settings, "jwt_previous_secrets", previous)
    token = _token()
    with pytest.raises(AppError) as e:
        security.decode_access_token(token)
    assert e.value.code == "SERVER_MISCONFIGURED"


async def test_session_survives_key_rotation(client, sms, monkeypatch):
    j = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    assert (await client.get(f"{API}/auth/me", headers=j["h"])).status_code == 200
    old_key = settings.jwt_secret
    monkeypatch.setattr(settings, "jwt_secret", KEY_B)
    monkeypatch.setattr(settings, "jwt_kid", "k2")
    monkeypatch.setattr(settings, "jwt_previous_secrets", f"k1:{old_key}")
    assert (await client.get(f"{API}/auth/me", headers=j["h"])).status_code == 200
    monkeypatch.setattr(settings, "jwt_previous_secrets", "")
    r = await client.get(f"{API}/auth/me", headers=j["h"])
    assert r.status_code == 401 and r.json()["code"] == "TOKEN_INVALID"


# ------------------------------------------------------------- O-9: health / readiness
async def test_liveness_hides_environment_in_production(client, monkeypatch):
    assert (await client.get("/health")).json() == {"status": "ok", "env": "test"}
    monkeypatch.setattr(settings, "environment", "production")
    r = await client.get("/health")
    assert r.status_code == 200 and r.json() == {"status": "ok"}


async def test_readiness_checks_db_and_redis(client):
    r = await client.get("/health/ready")
    assert r.status_code == 200, r.text
    assert r.json() == {"status": "ok", "checks": {"db": "ok", "redis": "ok"}}


class _DownRedis:
    async def ping(self) -> bool:
        raise ConnectionError("redis down")


class _DownDb:
    async def execute(self, *_: object) -> None:
        raise OSError("connection refused")


async def test_readiness_fails_when_a_dependency_is_down(client):
    async def down_redis() -> AsyncGenerator[object, None]:
        yield _DownRedis()

    async def down_db() -> AsyncGenerator[object, None]:
        yield _DownDb()

    app.dependency_overrides[get_redis] = down_redis
    r = await client.get("/health/ready")
    assert r.status_code == 503
    assert r.json() == {"status": "fail", "checks": {"db": "ok", "redis": "fail"}}
    app.dependency_overrides[get_db] = down_db
    r = await client.get("/health/ready")
    assert r.status_code == 503 and r.json()["checks"] == {"db": "fail", "redis": "fail"}
    # Liveness stays up: restarting the API would not fix the database.
    assert (await client.get("/health")).status_code == 200


# ------------------------------------------------------------- F08 BR-08-14: webhook secret
def _bank_body(**kw: object) -> dict[str, object]:
    return {
        "bank_code": "ICB",
        "account_no": ACCOUNT_NO,
        "account_holder": "CLB SMASHERS Q7",
        "transfer_prefix": "SMQ7",
        "webhook_provider": "casso",
        **kw,
    }


async def _put_bank(client, sms, h, body):
    tok = await step_up(client, sms, h, "fund.account.update")
    return await client.put(
        f"{API}/clubs/{body.pop('club_id')}/fund/bank-account",
        headers={**h, "X-Step-Up-Token": tok},
        json=body,
    )


async def test_webhook_secret_rotation_accepts_both_for_24h(client, sessionmaker, sms):
    c = await fund_club(sessionmaker)
    h = c["cn"]["h"]
    # Same provider without the flag: secret unchanged, nothing returned.
    r = await _put_bank(client, sms, h, _bank_body(club_id=c["club_id"]))
    assert r.status_code == 200, r.text
    assert r.json()["webhook_secret"] is None
    assert (await webhook(client, 150_000, "a")).status_code == 200

    before = utcnow()
    r = await _put_bank(
        client, sms, h, _bank_body(club_id=c["club_id"], rotate_webhook_secret=True)
    )
    assert r.status_code == 200, r.text
    new = r.json()["webhook_secret"]
    assert new and new != SECRET
    assert r.json()["webhook_url"] == "/api/v1/webhooks/bank/casso"
    f = await fund_row(sessionmaker, c["fid"])
    assert f.webhook_secret_prev_expires_at is not None
    window = f.webhook_secret_prev_expires_at - before
    assert timedelta(hours=23, minutes=59) <= window <= timedelta(hours=24, minutes=1)

    # Both secrets sign during the overlap; anything else is still refused.
    assert (await webhook(client, 150_000, "b", secret=SECRET)).status_code == 200
    assert (await webhook(client, 150_000, "c", secret=new)).status_code == 200
    r = await webhook(client, 150_000, "d", secret="wrong")
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"

    # After 24 hours only the new secret works.
    async with sessionmaker() as s:
        await s.execute(
            update(Fund)
            .where(Fund.id == u(c["fid"]))
            .values(webhook_secret_prev_expires_at=utcnow() - timedelta(seconds=1))
        )
        await s.commit()
    r = await webhook(client, 150_000, "e", secret=SECRET)
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    assert (await webhook(client, 150_000, "f", secret=new)).status_code == 200
    assert len(await txns(sessionmaker, c["fid"])) == 4

    # Rotating twice inside the window keeps at most two secrets: the oldest is dropped.
    r = await _put_bank(
        client, sms, h, _bank_body(club_id=c["club_id"], rotate_webhook_secret=True)
    )
    newer = r.json()["webhook_secret"]
    r = await _put_bank(
        client, sms, h, _bank_body(club_id=c["club_id"], rotate_webhook_secret=True)
    )
    newest = r.json()["webhook_secret"]
    assert (await webhook(client, 150_000, "g", secret=new)).status_code == 401
    assert (await webhook(client, 150_000, "h", secret=newer)).status_code == 200
    assert (await webhook(client, 150_000, "i", secret=newest)).status_code == 200


async def test_provider_change_or_removal_drops_the_previous_secret(client, sessionmaker, sms):
    c = await fund_club(sessionmaker)
    h = c["cn"]["h"]
    r = await _put_bank(
        client, sms, h, _bank_body(club_id=c["club_id"], rotate_webhook_secret=True)
    )
    assert r.status_code == 200, r.text
    # A new provider gets a fresh secret; the casso secrets mean nothing there.
    r = await _put_bank(client, sms, h, _bank_body(club_id=c["club_id"], webhook_provider="sepay"))
    sepay = r.json()["webhook_secret"]
    f = await fund_row(sessionmaker, c["fid"])
    assert f.webhook_secret_prev_enc is None and f.webhook_secret_prev_expires_at is None
    assert (await webhook(client, 150_000, "a", provider="sepay", secret=SECRET)).status_code == 401
    assert (await webhook(client, 150_000, "b", provider="sepay", secret=sepay)).status_code == 200
    # Turning the webhook off clears both.
    r = await _put_bank(client, sms, h, _bank_body(club_id=c["club_id"], webhook_provider=None))
    assert r.status_code == 200
    f = await fund_row(sessionmaker, c["fid"])
    assert f.webhook_secret_enc is None and f.webhook_secret_prev_enc is None
