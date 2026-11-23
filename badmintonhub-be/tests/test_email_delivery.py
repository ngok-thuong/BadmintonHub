"""Email OTP delivery (UC-01-08 steps 11–16, BR-01-33/34/36): provider fallback, HTTP adapters,
bounce webhooks, App Check and Turnstile. No network: fake providers and httpx.MockTransport."""

import base64
import hashlib
import hmac
import json
import time
import uuid

import httpx
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from sqlalchemy import select

from app.core.config import settings
from app.integrations.attestation import AppCheckVerifier, TurnstileVerifier
from app.integrations.email import (
    BrevoSender,
    ConsoleEmailSender,
    EmailPermanent,
    EmailRetryable,
    ResendSender,
    build_email_senders,
    otp_email,
)
from app.main import app
from app.models import EmailSuppression, OtpChallenge

P = "/api/v1/auth"
EMAIL = "kiet@gmail.com"


async def request(client, email=EMAIL, headers=None, **extra):
    return await client.post(f"{P}/otp/request", json={"email": email, **extra}, headers=headers)


async def challenge(sm, cid: str) -> OtpChallenge:
    async with sm() as s:
        ch = await s.get(OtpChallenge, uuid.UUID(cid))
        assert ch is not None
        return ch


def mock_client(handler) -> httpx.AsyncClient:
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


# ------------------------------------------------------------------ fallback rules
async def test_resend_503_falls_back_to_brevo_with_same_code(client, mail, sessionmaker):
    mail.resend.script = [EmailRetryable("resend:503")]
    r = await request(client)
    assert r.status_code == 200
    assert mail.resend.calls == 1 and len(mail.brevo.sent) == 1
    msg = mail.brevo.sent[0]
    ch = await challenge(sessionmaker, r.json()["challenge_id"])
    assert (ch.delivery_status, ch.provider, ch.provider_message_id) == (
        "sent",
        "brevo",
        "brevo-msg-1",
    )
    assert mail.sleeps == [1.0]
    # The code Brevo delivered is the one that verifies.
    v = await client.post(
        f"{P}/otp/verify", json={"challenge_id": r.json()["challenge_id"], "code": msg.subject[:6]}
    )
    assert v.status_code == 200


async def test_resend_422_marks_delivery_failed_without_brevo(client, mail, sessionmaker):
    mail.resend.script = [EmailPermanent("resend:422")]
    r = await request(client)
    assert r.status_code == 200  # the request itself never waits for the provider
    assert mail.brevo.calls == 0
    ch = await challenge(sessionmaker, r.json()["challenge_id"])
    assert ch.delivery_status == "delivery_failed" and ch.provider == "resend"
    st = await client.get(f"{P}/otp/{r.json()['challenge_id']}/status")
    assert st.json()["delivery_status"] == "delivery_failed"


async def test_timeout_then_alternating_retries(client, mail, sessionmaker):
    mail.resend.script = [EmailRetryable("resend:ReadTimeout"), EmailRetryable("x")]
    mail.brevo.script = [EmailRetryable("brevo:500")]
    r = await request(client)
    ch = await challenge(sessionmaker, r.json()["challenge_id"])
    # resend ✗ (0 s) → brevo ✗ (1 s) → resend ✗ (5 s) → brevo ✓ (20 s)
    assert mail.sleeps == [1.0, 5.0, 20.0]
    assert (mail.resend.calls, mail.brevo.calls) == (2, 2)
    assert ch.delivery_status == "sent" and ch.provider == "brevo"
    assert len({m.subject for m in mail.messages}) == 1


async def test_all_retries_exhausted(client, mail, sessionmaker, log_events):
    mail.resend.script = [EmailRetryable("a"), EmailRetryable("b")]
    mail.brevo.script = [EmailRetryable("c"), EmailRetryable("d")]
    r = await request(client)
    ch = await challenge(sessionmaker, r.json()["challenge_id"])
    assert ch.delivery_status == "delivery_failed" and mail.messages == []
    assert any(e["event"] == "email_otp_failed" for e in log_events)


async def test_failure_rate_warning(redis, log_events):
    from app.services.identity.email_delivery import _record_outcome

    for _ in range(19):
        await _record_outcome(redis, ok=True)
    await _record_outcome(redis, ok=False)  # 1 / 20 = 5 %: not above
    assert not any(e["event"] == "email_failure_rate_warning" for e in log_events)
    await _record_outcome(redis, ok=False)
    assert any(e["event"] == "email_failure_rate_warning" for e in log_events)


# -------------------------------------------------------------------- HTTP adapters
async def test_resend_request_shape_and_idempotency():
    seen: dict = {}

    def handler(req: httpx.Request) -> httpx.Response:
        seen["url"] = str(req.url)
        seen["headers"] = dict(req.headers)
        seen["body"] = json.loads(req.content)
        return httpx.Response(200, json={"id": "re_123"})

    msg = otp_email(EMAIL, "482916", "login", "cid-1")
    mid = await ResendSender("re_key", client=mock_client(handler)).send(msg)
    assert mid == "re_123" and seen["url"] == "https://api.resend.com/emails"
    assert seen["headers"]["authorization"] == "Bearer re_key"
    assert seen["headers"]["idempotency-key"] == "cid-1"
    assert seen["body"]["to"] == [EMAIL]
    assert seen["body"]["subject"] == "482916 là mã đăng nhập SmashClub"
    assert seen["body"]["from"] == "SmashClub <no-reply@mail.smashclub.app>"


async def test_brevo_request_shape():
    seen: dict = {}

    def handler(req: httpx.Request) -> httpx.Response:
        seen["url"] = str(req.url)
        seen["key"] = req.headers["api-key"]
        seen["body"] = json.loads(req.content)
        return httpx.Response(201, json={"messageId": "<m@brevo>"})

    msg = otp_email(EMAIL, "482916", "login", "cid-1")
    mid = await BrevoSender("xkeysib", client=mock_client(handler)).send(msg)
    assert mid == "<m@brevo>" and seen["url"] == "https://api.brevo.com/v3/smtp/email"
    assert seen["key"] == "xkeysib"
    assert seen["body"]["sender"] == {"name": "SmashClub", "email": "no-reply@mail.smashclub.app"}
    assert seen["body"]["to"] == [{"email": EMAIL}]
    assert seen["body"]["textContent"].startswith("Mã đăng nhập SmashClub của bạn là: 482916")


@pytest.mark.parametrize(
    "status,kind",
    [
        (429, EmailRetryable),
        (500, EmailRetryable),
        (503, EmailRetryable),
        (402, EmailRetryable),
        (422, EmailPermanent),
        (400, EmailPermanent),
        (403, EmailPermanent),
    ],
)
async def test_error_classification(status, kind, capsys):
    c = mock_client(lambda r: httpx.Response(status, json={"message": "x"}))
    with pytest.raises(kind):
        await ResendSender("k", client=c).send(otp_email(EMAIL, "987654", "login", "c"))
    out = capsys.readouterr()
    assert "987654" not in out.out + out.err


async def test_network_error_and_timeout_are_retryable():
    def boom(req):
        raise httpx.ConnectError("down")

    def slow(req):
        raise httpx.ReadTimeout("slow")

    for h in (boom, slow):
        with pytest.raises(EmailRetryable):
            await BrevoSender("k", client=mock_client(h)).send(otp_email(EMAIL, "1", "login", "c"))


async def test_console_sender_prints_code_only_with_debug_echo(capsys, monkeypatch):
    msg = otp_email(EMAIL, "135791", "login", "c")
    await ConsoleEmailSender().send(msg)
    assert "135791" not in capsys.readouterr().out
    monkeypatch.setattr(settings, "otp_debug_echo", True)
    await ConsoleEmailSender().send(msg)
    assert "135791" in capsys.readouterr().out


def test_build_senders(monkeypatch):
    monkeypatch.setattr(settings, "email_sender", "console")
    assert [s.name for s in build_email_senders()] == ["console"]
    monkeypatch.setattr(settings, "email_sender", "real")
    monkeypatch.setattr(settings, "resend_api_key", "re_x")
    monkeypatch.setattr(settings, "brevo_api_key", "xkeysib")
    assert [s.name for s in build_email_senders()] == ["resend", "brevo"]
    monkeypatch.setattr(settings, "email_provider_order", "brevo,resend")
    assert [s.name for s in build_email_senders()] == ["brevo", "resend"]
    monkeypatch.setattr(settings, "resend_api_key", "")
    monkeypatch.setattr(settings, "brevo_api_key", "")
    with pytest.raises(RuntimeError):
        build_email_senders()


# ------------------------------------------------------------------------- webhooks
SVIX_SECRET = "whsec_" + base64.b64encode(b"super-secret-key-32-bytes-long!!").decode()


def svix_headers(body: bytes, secret: str = SVIX_SECRET, ts: int | None = None) -> dict:
    ts = ts or int(time.time())
    key = base64.b64decode(secret.removeprefix("whsec_"))
    sig = base64.b64encode(
        hmac.new(key, f"msg_1.{ts}.".encode() + body, hashlib.sha256).digest()
    ).decode()
    return {
        "svix-id": "msg_1",
        "svix-timestamp": str(ts),
        "svix-signature": f"v1,bogus v1,{sig}",
        "content-type": "application/json",
    }


async def test_resend_webhook_valid_signature_suppresses(client, mail, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "resend_webhook_secret", SVIX_SECRET)
    body = json.dumps(
        {
            "type": "email.bounced",
            "data": {"to": ["Kiet@Gmail.com"], "bounce": {"type": "Permanent"}},
        }
    ).encode()
    r = await client.post("/api/v1/webhooks/email/resend", content=body, headers=svix_headers(body))
    assert r.status_code == 200 and r.json() == {"ok": True, "suppressed": 1}
    async with sessionmaker() as s:
        row = (await s.scalars(select(EmailSuppression))).one()
        assert row.email == EMAIL and row.reason == "hard_bounce" and row.provider == "resend"
    rr = await request(client)
    assert rr.status_code == 422 and rr.json()["code"] == "EMAIL_UNDELIVERABLE"


async def test_resend_webhook_complaint_and_soft_bounce(client, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "resend_webhook_secret", SVIX_SECRET)
    soft = json.dumps(
        {"type": "email.bounced", "data": {"to": ["a@gmail.com"], "bounce": {"type": "Transient"}}}
    ).encode()
    r = await client.post("/api/v1/webhooks/email/resend", content=soft, headers=svix_headers(soft))
    assert r.json()["suppressed"] == 0
    spam = json.dumps({"type": "email.complained", "data": {"to": ["b@gmail.com"]}}).encode()
    r = await client.post("/api/v1/webhooks/email/resend", content=spam, headers=svix_headers(spam))
    assert r.json()["suppressed"] == 1
    async with sessionmaker() as s:
        assert (await s.get(EmailSuppression, "b@gmail.com")).reason == "complaint"


async def test_resend_webhook_invalid_signature(client, monkeypatch):
    monkeypatch.setattr(settings, "resend_webhook_secret", SVIX_SECRET)
    body = json.dumps({"type": "email.complained", "data": {"to": [EMAIL]}}).encode()
    h = svix_headers(body)
    tampered = await client.post("/api/v1/webhooks/email/resend", content=body + b" ", headers=h)
    assert tampered.status_code == 401 and tampered.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    other = svix_headers(body, secret="whsec_" + base64.b64encode(b"x" * 32).decode())
    r = await client.post("/api/v1/webhooks/email/resend", content=body, headers=other)
    assert r.status_code == 401
    old = svix_headers(body, ts=int(time.time()) - 3600)
    r = await client.post("/api/v1/webhooks/email/resend", content=body, headers=old)
    assert r.status_code == 401
    r = await client.post("/api/v1/webhooks/email/resend", content=body)
    assert r.status_code == 401
    monkeypatch.setattr(settings, "resend_webhook_secret", "")  # not configured: fail closed
    r = await client.post("/api/v1/webhooks/email/resend", content=body, headers=h)
    assert r.status_code == 401


async def test_brevo_webhook_token(client, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "brevo_webhook_token", "tok-brevo-123")
    body = {"event": "hard_bounce", "email": "x@gmail.com", "message-id": "<m>"}
    bad = await client.post("/api/v1/webhooks/email/brevo?token=nope", json=body)
    assert bad.status_code == 401 and bad.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    missing = await client.post("/api/v1/webhooks/email/brevo", json=body)
    assert missing.status_code == 401
    ok = await client.post("/api/v1/webhooks/email/brevo?token=tok-brevo-123", json=body)
    assert ok.status_code == 200 and ok.json()["suppressed"] == 1
    spam = {"event": "spam", "email": "y@gmail.com"}
    await client.post("/api/v1/webhooks/email/brevo?token=tok-brevo-123", json=spam)
    soft = {"event": "soft_bounce", "email": "z@gmail.com"}
    r = await client.post("/api/v1/webhooks/email/brevo?token=tok-brevo-123", json=soft)
    assert r.json()["suppressed"] == 0
    async with sessionmaker() as s:
        assert {(r.email, r.reason) for r in (await s.scalars(select(EmailSuppression)))} == {
            ("x@gmail.com", "hard_bounce"),
            ("y@gmail.com", "complaint"),
        }


async def test_unknown_webhook_provider(client):
    r = await client.post("/api/v1/webhooks/email/mailgun", json={})
    assert r.status_code == 422


async def test_bounce_rate_warning(redis, log_events):
    from app.services.identity.email_delivery import _day, record_bounce

    await redis.set(f"email:stats:{_day()}:sent", 100)
    await record_bounce(redis)
    await record_bounce(redis)
    assert not any(e["event"] == "email_bounce_rate_warning" for e in log_events)
    await record_bounce(redis)  # 3 % > 2 %
    assert any(e["event"] == "email_bounce_rate_warning" for e in log_events)


# ------------------------------------------------------------------------ App Check
PROJECT = "123456789"
_KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)


class _Keys:
    def get_signing_key_from_jwt(self, token: str):
        class K:
            key = _KEY.public_key()

        return K()


def app_check_token(**over) -> str:
    now = int(time.time())
    claims = {
        "iss": f"https://firebaseappcheck.googleapis.com/{PROJECT}",
        "aud": [f"projects/{PROJECT}", "projects/smashclub"],
        "sub": "1:123:android:abc",
        "iat": now,
        "exp": now + 3600,
        **over,
    }
    return jwt.encode(claims, _KEY, algorithm="RS256", headers={"kid": "k1"})


@pytest.fixture
def app_check(client):
    from app.integrations.attestation import get_app_check_verifier

    v = AppCheckVerifier(PROJECT, keys=_Keys())
    app.dependency_overrides[get_app_check_verifier] = lambda: v
    return v


async def test_app_check_verifier_claims():
    v = AppCheckVerifier(PROJECT, keys=_Keys())
    assert await v.verify(app_check_token()) is True
    assert await v.verify(app_check_token(aud=["projects/999"])) is False
    assert await v.verify(app_check_token(iss="https://evil.example/123456789")) is False
    assert await v.verify(app_check_token(exp=int(time.time()) - 10)) is False
    assert await v.verify("not-a-jwt") is False
    assert await v.verify(None) is False
    other = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    forged = jwt.encode(
        {
            "iss": f"https://firebaseappcheck.googleapis.com/{PROJECT}",
            "aud": [f"projects/{PROJECT}"],
            "sub": "x",
            "exp": int(time.time()) + 60,
        },
        other,
        algorithm="RS256",
    )
    assert await v.verify(forged) is False


async def test_app_check_required_rejects_invalid(client, mail, app_check, monkeypatch):
    monkeypatch.setattr(settings, "app_check_required", True)
    r = await request(client)
    assert r.status_code == 401 and r.json()["code"] == "CLIENT_ATTESTATION_FAILED"
    r = await request(client, headers={"X-Firebase-AppCheck": app_check_token(aud="projects/9")})
    assert r.status_code == 401
    ok = await request(client, headers={"X-Firebase-AppCheck": app_check_token()})
    assert ok.status_code == 200 and len(mail.messages) == 1


async def test_app_check_not_required_falls_back_to_captcha(client, mail, app_check):
    r = await request(client)
    assert r.status_code == 428 and r.json()["code"] == "CAPTCHA_REQUIRED"
    ok = await request(client, captcha_token="captcha-ok")
    assert ok.status_code == 200
    ok2 = await request(client, "b@gmail.com", headers={"X-Firebase-AppCheck": app_check_token()})
    assert ok2.status_code == 200


async def test_app_check_disabled_by_default(client, mail):
    assert settings.firebase_project_number == "" and settings.app_check_required is False
    from app.integrations.attestation import get_app_check_verifier

    assert get_app_check_verifier() is None
    assert (await request(client)).status_code == 200


async def test_app_check_required_without_project_is_misconfigured(client, monkeypatch):
    monkeypatch.setattr(settings, "app_check_required", True)
    r = await request(client)
    assert r.status_code == 500 and r.json()["code"] == "SERVER_MISCONFIGURED"


# ------------------------------------------------------------------------ Turnstile
async def test_turnstile_siteverify():
    seen: dict = {}

    def handler(req: httpx.Request) -> httpx.Response:
        seen["url"] = str(req.url)
        seen["form"] = dict(x.split("=") for x in req.content.decode().split("&"))
        ok = seen["form"]["response"] == "good"
        return httpx.Response(200, json={"success": ok})

    v = TurnstileVerifier("sec", client=mock_client(handler))
    assert await v.verify("good", "1.2.3.4") is True
    assert seen["url"] == "https://challenges.cloudflare.com/turnstile/v0/siteverify"
    assert seen["form"]["secret"] == "sec" and seen["form"]["remoteip"] == "1.2.3.4"
    assert await v.verify("bad", None) is False
    down = TurnstileVerifier("sec", client=mock_client(lambda r: httpx.Response(500, text="x")))
    assert await down.verify("good", None) is False


async def test_turnstile_without_secret(monkeypatch):
    assert await TurnstileVerifier("").verify("anything", None) is True  # dev / test only
    monkeypatch.setattr(settings, "environment", "production")
    assert await TurnstileVerifier("").verify("anything", None) is False
