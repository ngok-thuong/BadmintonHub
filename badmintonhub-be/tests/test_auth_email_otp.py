"""Email + OTP login (F01 UC-01-08, BR-01-31 … BR-01-37). Delivery runs inline through fake
Resend / Brevo providers (``mail`` fixture) so the tests can read the code from the "inbox"."""

import asyncio
import uuid
from datetime import timedelta

import pytest
from sqlalchemy import select, update

from app.core.config import settings
from app.core.db import utcnow
from app.models import EmailSuppression, OtpChallenge, OutboxEvent, User, UserIdentity
from tests.conftest import email_login, phone_login

P = "/api/v1/auth"
ME = "/api/v1/me"
EMAIL = "kiet@gmail.com"


async def request(client, email=EMAIL, headers=None, **extra):
    return await client.post(f"{P}/otp/request", json={"email": email, **extra}, headers=headers)


async def verify(client, cid, code, **extra):
    return await client.post(f"{P}/otp/verify", json={"challenge_id": cid, "code": code, **extra})


def wrong(code: str) -> str:
    return "000000" if code != "000000" else "111111"


async def age(sm, seconds: int = 61) -> None:
    """Moves every challenge's last send into the past (60 s gap, BR-01-32)."""
    async with sm() as s:
        await s.execute(
            update(OtpChallenge).values(last_sent_at=utcnow() - timedelta(seconds=seconds))
        )
        await s.commit()


# ------------------------------------------------------------------ acceptance §10
async def test_new_email_creates_verified_account(client, mail, sessionmaker):
    r = await request(client)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["masked_email"] == "ki•••@gmail.com" and j["masked"] == j["masked_email"]
    assert j["channel"] == "email" and j["resend_after_s"] == 60 and j["debug_code"] is None
    msg = mail.resend.sent[-1]
    code = mail.last_code(EMAIL)
    assert len(code) == 6 and code.isdigit()
    assert msg.subject == f"{code} là mã đăng nhập SmashClub"
    assert "5 phút" in msg.text and "không bao giờ hỏi mã này" in msg.text
    assert "http" not in msg.text + msg.html  # no links (BR-01-37)
    assert msg.idempotency_key == j["challenge_id"]

    v = await verify(client, j["challenge_id"], code)
    assert v.status_code == 200, v.text
    out = v.json()
    assert out["is_new_user"] is True and out["onboarding_step"] == "profile"
    assert out["user"]["email"] == EMAIL and out["user"]["email_verified"] is True
    assert out["user"]["providers"] == ["email"]
    async with sessionmaker() as s:
        u = (await s.scalars(select(User))).one()
        assert u.email == EMAIL and u.email_verified_at is not None and u.phone_e164 is None
        ident = (await s.scalars(select(UserIdentity))).one()
        assert (ident.provider, ident.provider_uid, ident.email_verified) == ("email", EMAIL, True)
        ch = await s.get(OtpChallenge, uuid.UUID(j["challenge_id"]))
        assert ch.status == "verified" and ch.delivery_status == "sent"
        assert ch.provider == "resend" and ch.provider_message_id == "resend-msg-1"
    # Onboarding needs a full name for email accounts.
    h = {"Authorization": f"Bearer {out['access_token']}"}
    bad = await client.put(
        f"{ME}/onboarding/profile", headers=h, json={"self_assessed_rating": 1200}
    )
    assert bad.status_code == 422 and bad.json()["code"] == "VALIDATION_ERROR"


async def test_second_login_same_account(client, mail, sessionmaker):
    a = await email_login(client, mail)
    await age(sessionmaker)
    b = await email_login(client, mail)
    assert a["user"]["id"] == b["user"]["id"] and b["is_new_user"] is False


async def test_request_response_identical_for_known_and_unknown(client, mail, sessionmaker):
    await email_login(client, mail, "known@gmail.com")
    known = await request(client, "known@gmail.com")
    unknown = await request(client, "nobody@gmail.com")
    assert known.status_code == unknown.status_code == 200
    kj, uj = known.json(), unknown.json()
    assert set(kj) == set(uj)
    assert {k: type(v) for k, v in kj.items()} == {k: type(v) for k, v in uj.items()}
    for k in ("resend_after_s", "channel", "debug_code"):
        assert kj[k] == uj[k]
    assert set(known.headers) - {"x-trace-id", "content-length"} == set(unknown.headers) - {
        "x-trace-id",
        "content-length",
    }


async def test_request_again_too_soon_keeps_old_code(client, mail, sessionmaker):
    first = (await request(client)).json()
    code = mail.last_code(EMAIL)
    await age(sessionmaker, 30)
    again = await request(client)
    assert again.status_code == 429 and again.json()["code"] == "OTP_RESEND_TOO_SOON"
    assert again.json()["details"]["retry_after_s"] == 30
    assert len(mail.messages) == 1
    assert (await verify(client, first["challenge_id"], code)).status_code == 200


async def test_new_code_cancels_old_challenge(client, mail, sessionmaker):
    first = (await request(client)).json()
    old = mail.last_code(EMAIL)
    await age(sessionmaker)
    second = (await request(client)).json()
    assert second["challenge_id"] != first["challenge_id"]
    r = await verify(client, first["challenge_id"], old)
    assert r.status_code == 400 and r.json()["code"] == "OTP_INVALID"
    async with sessionmaker() as s:
        ch = await s.get(OtpChallenge, uuid.UUID(first["challenge_id"]))
        assert ch.status == "cancelled"
    assert (await verify(client, second["challenge_id"], mail.last_code(EMAIL))).status_code == 200


async def test_five_wrong_attempts_burn_challenge(client, mail, sessionmaker):
    cid = (await request(client)).json()["challenge_id"]
    code = mail.last_code(EMAIL)
    for i in range(4):
        r = await verify(client, cid, wrong(code))
        assert r.status_code == 400 and r.json()["code"] == "OTP_INVALID"
        assert r.json()["details"]["attempts_left"] == 4 - i
    last = await verify(client, cid, wrong(code))
    assert last.status_code == 429 and last.json()["code"] == "OTP_TOO_MANY_ATTEMPTS"
    again = await verify(client, cid, code)
    assert again.status_code in (400, 429) and again.json()["code"] == "OTP_TOO_MANY_ATTEMPTS"
    async with sessionmaker() as s:
        ch = await s.get(OtpChallenge, uuid.UUID(cid))
        assert ch.status == "failed" and ch.attempts == 5 and ch.consumed_at is None


async def test_attempt_counted_before_compare(client, mail, sessionmaker):
    cid = (await request(client)).json()["challenge_id"]
    assert (await verify(client, cid, mail.last_code(EMAIL))).status_code == 200
    async with sessionmaker() as s:
        assert (await s.get(OtpChallenge, uuid.UUID(cid))).attempts == 1


async def test_expired_code(client, mail, sessionmaker):
    cid = (await request(client)).json()["challenge_id"]
    async with sessionmaker() as s:
        await s.execute(update(OtpChallenge).values(expires_at=utcnow() - timedelta(seconds=1)))
        await s.commit()
    r = await verify(client, cid, mail.last_code(EMAIL))
    assert r.status_code == 400 and r.json()["code"] == "OTP_EXPIRED"


async def test_concurrent_verify_only_one_wins(client, mail, sessionmaker):
    cid = (await request(client)).json()["challenge_id"]
    code = mail.last_code(EMAIL)
    a, b = await asyncio.gather(verify(client, cid, code), verify(client, cid, code))
    codes = sorted([a.status_code, b.status_code])
    assert codes == [200, 400], (a.text, b.text)
    loser = a if a.status_code == 400 else b
    assert loser.json()["code"] == "OTP_INVALID"
    async with sessionmaker() as s:
        assert len((await s.scalars(select(User))).all()) == 1


async def test_ip_with_three_emails_needs_captcha(client, mail, captcha):
    for i in range(3):
        assert (await request(client, f"user{i}@gmail.com")).status_code == 200
    r = await request(client, "user3@gmail.com")
    assert r.status_code == 428 and r.json()["code"] == "CAPTCHA_REQUIRED"
    bad = await request(client, "user3@gmail.com", captcha_token="nope")
    assert bad.status_code == 428
    ok = await request(client, "user3@gmail.com", captcha_token="captcha-ok")
    assert ok.status_code == 200 and captcha.calls == ["nope", "captcha-ok"]


async def test_daily_cap_stops_sending_and_alerts(client, mail, redis, log_events):
    from app.services.identity.email_delivery import quota_key

    cap = settings.email_daily_cap  # 80 % of 100
    await redis.set(quota_key(), cap)
    r = await request(client, captcha_token="captcha-ok")  # ≥ 50 % also asks for CAPTCHA
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"
    assert 0 < r.json()["details"]["retry_after_s"] <= 86400
    assert mail.messages == []
    assert any(e["event"] == "email_quota_exhausted" for e in log_events)


async def test_quota_warning_at_70_percent(client, mail, redis, log_events):
    from app.services.identity.email_delivery import quota_key

    await redis.set(quota_key(), 69)
    assert (await request(client, captcha_token="captcha-ok")).status_code == 200
    warn = [e for e in log_events if e["event"] == "email_quota_warning"]
    assert len(warn) == 1 and warn[0]["used"] == 70


async def test_half_quota_requires_captcha(client, mail, redis):
    from app.services.identity.email_delivery import quota_key

    await redis.set(quota_key(), 50)
    r = await request(client)
    assert r.status_code == 428 and r.json()["code"] == "CAPTCHA_REQUIRED"


async def test_google_account_then_email_otp_same_account(client, mail, verifiers, sessionmaker):
    verifiers["google"].add("tok-google-123", uid="g-1", email=EMAIL, email_verified=True)
    g = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-google-123"})
    assert g.status_code == 200, g.text
    e = await email_login(client, mail)
    assert e["user"]["id"] == g.json()["user"]["id"] and e["is_new_user"] is False
    assert e["user"]["providers"] == ["email", "google"]
    async with sessionmaker() as s:
        assert len((await s.scalars(select(User))).all()) == 1


async def test_email_account_then_google_merges(client, mail, verifiers):
    e = await email_login(client, mail)
    verifiers["google"].add(
        "tok-google-123", uid="g-1", email="Kiet@Gmail.com", email_verified=True
    )
    g = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-google-123"})
    assert g.status_code == 200, g.text
    assert g.json()["user"]["id"] == e["user"]["id"] and g.json()["is_new_user"] is False
    assert g.json()["user"]["providers"] == ["email", "google"]


async def test_unverified_google_email_does_not_merge(client, mail, verifiers):
    e = await email_login(client, mail)
    verifiers["google"].add("tok-google-123", uid="g-1", email=EMAIL, email_verified=False)
    g = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-google-123"})
    assert g.status_code == 200 and g.json()["user"]["id"] != e["user"]["id"]


async def test_email_account_with_phone_keeps_link_flow(
    client, mail, sms, verifiers, sessionmaker, monkeypatch
):
    e = await email_login(client, mail)
    async with sessionmaker() as s:
        await s.execute(update(User).values(phone_e164="+84901234567"))
        await s.commit()
    verifiers["google"].add("tok-google-123", uid="g-1", email=EMAIL, email_verified=True)
    g = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-google-123"})
    assert g.status_code == 409 and g.json()["code"] == "ACCOUNT_LINK_REQUIRED"
    # With phone login switched off the verified email is enough.
    monkeypatch.setattr(settings, "login_methods", "email,google,facebook")
    g2 = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-google-123"})
    assert g2.status_code == 200 and g2.json()["user"]["id"] == e["user"]["id"]


async def test_gmail_alias_is_a_different_account(client, mail, sessionmaker):
    a = await email_login(client, mail, "kiet@gmail.com")
    b = await email_login(client, mail, "k.iet+abc@gmail.com")
    assert a["user"]["id"] != b["user"]["id"] and b["is_new_user"] is True
    assert b["user"]["email"] == "k.iet+abc@gmail.com"


async def test_email_is_normalised(client, mail, sessionmaker):
    a = await email_login(client, mail, "kiet@gmail.com")
    await age(sessionmaker)
    r = await request(client, "  Kiet@GMAIL.com ")
    assert r.status_code == 200
    v = await verify(client, r.json()["challenge_id"], mail.last_code("kiet@gmail.com"))
    assert v.json()["user"]["id"] == a["user"]["id"]


async def test_no_code_in_logs_outbox_redis_or_db(
    client, mail, redis, sessionmaker, log_events, monkeypatch, capsys
):
    from app.services.identity import otp as otp_mod

    monkeypatch.setattr(otp_mod.secrets, "randbelow", lambda n: 271828)
    j = await email_login(client, mail)
    code = "271828"
    assert mail.last_code(EMAIL) == code  # it was delivered…
    # …and appears nowhere else.
    assert code not in repr(log_events)
    out = capsys.readouterr()
    assert code not in out.out + out.err
    async with sessionmaker() as s:
        payloads = (await s.scalars(select(OutboxEvent.payload))).all()
        assert payloads and code not in repr(payloads)
        ch = (await s.scalars(select(OtpChallenge))).one()
        assert code not in repr([getattr(ch, c.key) for c in OtpChallenge.__table__.columns])
    for key in await redis.keys("*"):
        t = await redis.type(key)
        if t == "string":
            val = await redis.get(key)
        elif t == "zset":
            val = await redis.zrange(key, 0, -1, withscores=True)
        elif t == "hash":
            val = await redis.hgetall(key)
        else:
            val = t
        assert code not in key and code not in repr(val), key
    assert j["access_token"]


async def test_arq_job_payload_is_encrypted(client, mail, monkeypatch):
    from app.core import security
    from app.main import app
    from app.services.identity import otp as otp_mod
    from app.services.identity.email_delivery import ArqEmailDispatcher, get_email_dispatcher

    class FakePool:
        def __init__(self) -> None:
            self.jobs: list = []

        async def enqueue_job(self, name, *args, **kwargs):
            self.jobs.append((name, args, kwargs))

    pool = FakePool()
    app.dependency_overrides[get_email_dispatcher] = lambda: ArqEmailDispatcher(pool)
    monkeypatch.setattr(otp_mod.secrets, "randbelow", lambda n: 314159)
    r = await request(client)
    assert r.status_code == 200
    (name, args, kwargs) = pool.jobs[0]
    assert name == "send_email_otp" and args[0] == r.json()["challenge_id"] and args[2] == 1
    assert "314159" not in repr((args, kwargs))
    assert security.decrypt_field(args[1]) == "314159"
    assert kwargs["_job_id"] == f"email-otp:{args[0]}:1"
    st = await client.get(f"{P}/otp/{args[0]}/status")
    assert st.json()["delivery_status"] == "queued"


# ------------------------------------------------------------------- limits (BR-01-32)
async def test_limit_per_email_per_hour(client, mail, sessionmaker):
    for _ in range(5):
        assert (await request(client)).status_code == 200
        await age(sessionmaker)
    r = await request(client)
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"
    assert r.json()["details"]["retry_after_s"] > 0 and r.headers["retry-after"]
    assert len(mail.messages) == 5
    assert (await request(client, "other@gmail.com")).status_code == 200


async def test_limit_per_email_per_day(client, mail, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "email_otp_per_hour", 100)
    for _ in range(10):
        assert (await request(client)).status_code == 200
        await age(sessionmaker)
    r = await request(client)
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"


async def test_limit_per_ip(client, mail, monkeypatch):
    monkeypatch.setattr(settings, "email_otp_per_ip_hour", 4)
    for i in range(4):
        r = await request(client, f"ip{i}@gmail.com", captcha_token="captcha-ok")
        assert r.status_code == 200, r.text
    r = await request(client, "ip9@gmail.com", captcha_token="captcha-ok")
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"


async def test_limit_per_device(client, mail):
    h = {"X-Installation-Id": "dev-1"}
    for i in range(10):
        r = await request(client, f"d{i}@gmail.com", headers=h, captcha_token="captcha-ok")
        assert r.status_code == 200, r.text
    r = await request(client, "d10@gmail.com", headers=h, captcha_token="captcha-ok")
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"
    # The installation id inside "device" counts the same way.
    dev = {"installation_id": "0193a000-0000-7000-8000-000000000001", "platform": "ios"}
    for i in range(10):
        r = await request(client, f"e{i}@gmail.com", device=dev, captcha_token="captcha-ok")
        assert r.status_code == 200, r.text
    r = await request(client, "e10@gmail.com", device=dev, captcha_token="captcha-ok")
    assert r.status_code == 429


# --------------------------------------------------------------------------- resend
async def test_resend_new_code_same_challenge_attempts_kept(client, mail, sessionmaker):
    cid = (await request(client)).json()["challenge_id"]
    old = mail.last_code(EMAIL)
    assert (await verify(client, cid, wrong(old))).status_code == 400
    early = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert early.status_code == 429 and early.json()["code"] == "OTP_RESEND_TOO_SOON"
    await age(sessionmaker)
    r = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert r.status_code == 200 and r.json()["challenge_id"] == cid
    assert r.json()["masked_email"] == "ki•••@gmail.com"
    new = mail.last_code(EMAIL)
    assert len(mail.messages) == 2
    if new != old:
        bad = await verify(client, cid, old)
        assert bad.json()["code"] == "OTP_INVALID" and bad.json()["details"]["attempts_left"] == 3
    async with sessionmaker() as s:
        ch = await s.get(OtpChallenge, uuid.UUID(cid))
        assert ch.send_count == 2 and ch.attempts >= 1
    assert (await verify(client, cid, new)).status_code == 200


async def test_resend_max_three(client, mail, sessionmaker):
    cid = (await request(client)).json()["challenge_id"]
    for _ in range(3):
        await age(sessionmaker)
        assert (await client.post(f"{P}/otp/resend", json={"challenge_id": cid})).status_code == 200
    await age(sessionmaker)
    r = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"


async def test_resend_counts_against_email_quota(client, mail, sessionmaker):
    for _ in range(4):
        assert (await request(client)).status_code == 200
        await age(sessionmaker)
    cid = (await request(client)).json()["challenge_id"]  # 5th send this hour
    await age(sessionmaker)
    r = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"


async def test_stale_job_after_resend_is_not_sent(client, mail, sessionmaker, redis):
    from app.services.identity.email_delivery import EmailJob, deliver_email_otp, make_job

    cid = (await request(client)).json()["challenge_id"]
    await age(sessionmaker)
    await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    old_job: EmailJob = make_job(uuid.UUID(cid), "123456", 1)
    before = len(mail.messages)
    assert await deliver_email_otp(sessionmaker, redis, mail.providers, old_job) == "stale"
    assert len(mail.messages) == before


# ----------------------------------------------------------------------------- lock
async def test_three_exhausted_challenges_lock_email(client, mail, sessionmaker):
    for _ in range(3):
        cid = (await request(client)).json()["challenge_id"]
        bad = wrong(mail.last_code(EMAIL))
        for _ in range(5):
            await verify(client, cid, bad)
        await age(sessionmaker)
    r = await request(client)
    assert r.status_code == 423 and r.json()["code"] == "EMAIL_LOCKED"
    assert r.json()["details"]["locked_until"]
    assert (await request(client, "someone@gmail.com")).status_code == 200


# ----------------------------------------------------------------------- validation
@pytest.mark.parametrize(
    "bad",
    [
        "kiet",
        "kiet@",
        "@gmail.com",
        "kiet@gmail",
        "ki..et@gmail.com",
        ".kiet@gmail.com",
        "kiet@-gmail.com",
        "a b@gmail.com",
        "x" * 250 + "@g.co",
    ],
)
async def test_invalid_email(client, bad):
    r = await request(client, bad)
    assert r.status_code == 422 and r.json()["code"] in ("EMAIL_INVALID", "VALIDATION_ERROR")


async def test_disposable_email(client, mail):
    for e in ("x@mailinator.com", "x@sub.yopmail.com"):
        r = await request(client, e)
        assert r.status_code == 422 and r.json()["code"] == "EMAIL_DISPOSABLE"
    assert mail.messages == []


async def test_suppressed_email(client, mail, sessionmaker):
    async with sessionmaker() as s:
        s.add(
            EmailSuppression(email=EMAIL, reason="hard_bounce", until=utcnow() + timedelta(days=30))
        )
        await s.commit()
    r = await request(client)
    assert r.status_code == 422 and r.json()["code"] == "EMAIL_UNDELIVERABLE"
    async with sessionmaker() as s:
        await s.execute(update(EmailSuppression).values(until=utcnow() - timedelta(seconds=1)))
        await s.commit()
    assert (await request(client)).status_code == 200


async def test_mx_check_and_cache(client, mail, redis, monkeypatch):
    from app.services.identity import email as email_mod

    calls: list[str] = []

    async def fake_mx(domain: str):
        calls.append(domain)
        return {"nomx.vn": False, "slowdns.vn": None}.get(domain, True)

    monkeypatch.setattr(settings, "email_mx_check", True)
    monkeypatch.setattr(email_mod, "_resolve_mx", fake_mx)
    r = await request(client, "a@nomx.vn")
    assert r.status_code == 422 and r.json()["code"] == "EMAIL_INVALID"
    assert (await request(client, "b@nomx.vn")).status_code == 422
    assert calls == ["nomx.vn"]  # cached 24 h
    assert await redis.ttl("email:mx:nomx.vn") > 86000
    assert (await request(client, "a@slowdns.vn")).status_code == 200  # fail open
    assert (await request(client, "a@company.vn", captcha_token="captcha-ok")).status_code == 200


async def test_login_method_disabled_for_phone(client, sms, monkeypatch):
    monkeypatch.setattr(settings, "login_methods", "email,google,facebook")
    r = await client.post(f"{P}/otp/request", json={"phone_e164": "+84901234567"})
    assert r.status_code == 422 and r.json()["code"] == "LOGIN_METHOD_DISABLED"
    assert sms.sent == []


async def test_default_login_methods_exclude_phone():
    from app.core.config import Settings

    s = Settings(_env_file=None, login_methods="email,google,facebook")
    assert s.login_method_list == ["email", "google", "facebook"]
    assert Settings.model_fields["login_methods"].default == "email,password,google,facebook"
    assert not s.login_enabled("phone")


async def test_email_login_method_disabled(client, monkeypatch):
    monkeypatch.setattr(settings, "login_methods", "google,facebook")
    r = await request(client)
    assert r.status_code == 422 and r.json()["code"] == "LOGIN_METHOD_DISABLED"


async def test_suspended_account_blocked(client, mail, sessionmaker):
    await email_login(client, mail)
    async with sessionmaker() as s:
        await s.execute(update(User).values(status="suspended"))
        await s.commit()
    await age(sessionmaker)
    cid = (await request(client)).json()["challenge_id"]
    r = await verify(client, cid, mail.last_code(EMAIL))
    assert r.status_code == 403 and r.json()["code"] == "ACCOUNT_SUSPENDED"


async def test_deleted_account_email_creates_new_account(client, mail, sessionmaker):
    a = await email_login(client, mail)
    async with sessionmaker() as s:
        from app.services.identity.auth import AuthService

        u = await s.get(User, uuid.UUID(a["user"]["id"]))
        await AuthService(s).delete_account(u)
        await s.commit()
    await age(sessionmaker)
    b = await email_login(client, mail)
    assert b["user"]["id"] != a["user"]["id"] and b["is_new_user"] is True


async def test_status_endpoint(client, mail):
    cid = (await request(client)).json()["challenge_id"]
    st = await client.get(f"{P}/otp/{cid}/status")
    assert st.status_code == 200 and st.json() == {
        "challenge_id": cid,
        "channel": "email",
        "delivery_status": "sent",
    }
    nf = await client.get(f"{P}/otp/00000000-0000-0000-0000-000000000000/status")
    assert nf.status_code == 404 and nf.json()["code"] == "OTP_CHALLENGE_NOT_FOUND"


async def test_review_mode_demo_email(client, mail, monkeypatch, redis):
    monkeypatch.setattr(settings, "review_mode", True)
    monkeypatch.setattr(settings, "review_email", "review@smashclub.app")
    monkeypatch.setattr(settings, "review_code", "246810")
    r = await request(client, "review@smashclub.app")
    assert r.status_code == 200 and mail.messages == []
    v = await verify(client, r.json()["challenge_id"], "246810")
    assert v.status_code == 200
    monkeypatch.setattr(settings, "review_mode", False)
    r2 = await request(client, "review2@smashclub.app")
    assert r2.status_code == 200 and len(mail.messages) == 1


# ----------------------------------------------------------------- linking (UC-01-07)
async def test_link_and_unlink_email_identity(client, sms, mail, sessionmaker):
    j = await phone_login(client, sms)
    r = await client.post(
        f"{P}/otp/request", json={"email": EMAIL, "purpose": "link_email"}, headers=j["h"]
    )
    assert r.status_code == 200, r.text
    cid = r.json()["challenge_id"]
    # A link challenge cannot log anyone in.
    assert (await verify(client, cid, mail.last_code(EMAIL))).status_code == 404
    li = await client.post(
        f"{ME}/identities",
        headers=j["h"],
        json={"provider": "email", "challenge_id": cid, "code": mail.last_code(EMAIL)},
    )
    assert li.status_code == 201, li.text
    email_ident = next(i for i in li.json() if i["provider"] == "email")
    assert email_ident["display"] == "ki•••@gmail.com"
    me = (await client.get(f"{P}/me", headers=j["h"])).json()
    assert me["email"] == EMAIL and me["email_verified"] is True
    # Email OTP login now lands on the same account.
    await age(sessionmaker)
    e = await email_login(client, mail)
    assert e["user"]["id"] == j["user"]["id"]

    # Unlink with step-up; afterwards the email no longer logs into this account.
    st = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "identity.unlink"})
    assert st.json()["channel"] == "sms"
    tok = (
        await client.post(
            f"{ME}/step-up/{st.json()['challenge_id']}:complete",
            headers=j["h"],
            json={"otp": sms.last_code},
        )
    ).json()["step_up_token"]
    un = await client.delete(
        f"{ME}/identities/{email_ident['id']}", headers={**j["h"], "X-Step-Up-Token": tok}
    )
    assert un.status_code == 200 and [i["provider"] for i in un.json()] == ["phone"]
    await age(sessionmaker)
    other = await email_login(client, mail)
    assert other["user"]["id"] != j["user"]["id"]


async def test_link_email_owned_by_other_account(client, sms, mail, sessionmaker):
    await email_login(client, mail)
    j = await phone_login(client, sms)
    await age(sessionmaker)
    r = await client.post(
        f"{P}/otp/request", json={"email": EMAIL, "purpose": "link_email"}, headers=j["h"]
    )
    li = await client.post(
        f"{ME}/identities",
        headers=j["h"],
        json={
            "provider": "email",
            "challenge_id": r.json()["challenge_id"],
            "code": mail.last_code(EMAIL),
        },
    )
    assert li.status_code == 409 and li.json()["code"] == "IDENTITY_IN_USE"


async def test_link_email_requires_auth(client):
    r = await client.post(f"{P}/otp/request", json={"email": EMAIL, "purpose": "link_email"})
    assert r.status_code == 401


async def test_last_identity_email(client, mail, sessionmaker):
    j = await email_login(client, mail)
    ids = (await client.get(f"{ME}/identities", headers=j["h"])).json()
    st = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "identity.unlink"})
    assert st.status_code == 201
    tok = (
        await client.post(
            f"{ME}/step-up/{st.json()['challenge_id']}:complete",
            headers=j["h"],
            json={"otp": mail.last_code(EMAIL)},
        )
    ).json()["step_up_token"]
    r = await client.delete(
        f"{ME}/identities/{ids[0]['id']}", headers={**j["h"], "X-Step-Up-Token": tok}
    )
    assert r.status_code == 409 and r.json()["code"] == "LAST_IDENTITY"


# ----------------------------------------------------------------- step-up over email
async def test_step_up_over_email(client, mail, sessionmaker):
    j = await email_login(client, mail)
    r = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "account.delete"})
    assert r.status_code == 201, r.text
    s = r.json()
    assert s["channel"] == "email" and s["masked_email"] == "ki•••@gmail.com"
    assert s["masked_phone"] is None and s["methods"] == ["otp"]
    msg = mail.messages[-1]
    assert msg.subject.endswith("là mã xác thực SmashClub")
    # A second step-up right away is allowed (no 60 s gap for step-up) and replaces the first.
    r2 = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "account.delete"})
    assert r2.status_code == 201
    stale = await client.post(
        f"{ME}/step-up/{s['challenge_id']}:complete",
        headers=j["h"],
        json={"otp": mail.codes_for(EMAIL)[-2]},
    )
    assert stale.status_code == 400
    ok = await client.post(
        f"{ME}/step-up/{r2.json()['challenge_id']}:complete",
        headers=j["h"],
        json={"otp": mail.last_code(EMAIL)},
    )
    assert ok.status_code == 200 and ok.json()["step_up_token"]
    chk = (await client.get(f"{ME}/deletion-check", headers=j["h"])).json()
    assert chk["requires_step_up"] is True


async def test_step_up_prefers_email_when_phone_disabled(
    client, sms, mail, sessionmaker, monkeypatch
):
    j = await phone_login(client, sms)
    async with sessionmaker() as s:
        await s.execute(update(User).values(email=EMAIL, email_verified_at=utcnow()))
        await s.commit()
    r = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "x.test"})
    assert r.json()["channel"] == "sms"
    monkeypatch.setattr(settings, "login_methods", "email,google,facebook")
    r = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "x.test"})
    assert r.status_code == 201 and r.json()["channel"] == "email"


async def test_step_up_channel_required(client, verifiers):
    verifiers["facebook"].add("tok-fb-1234567", uid="f-1")  # no email
    f = await client.post(f"{P}/social", json={"provider": "facebook", "token": "tok-fb-1234567"})
    h = {"Authorization": f"Bearer {f.json()['access_token']}"}
    r = await client.post(f"{ME}/step-up", headers=h, json={"purpose": "account.delete"})
    assert r.status_code == 409 and r.json()["code"] == "STEP_UP_CHANNEL_REQUIRED"


async def test_treasurer_without_phone_approves_expense_via_email(client, mail, sessionmaker):
    from tests.fund_helpers import u
    from tests.test_fund_expenses import canon_club, create
    from tests.test_sessions_helpers import idem

    c = await canon_club(sessionmaker)
    tq, tk = c["tq"], c["tk"]
    async with sessionmaker() as s:
        await s.execute(
            update(User)
            .where(User.id == u(tq["id"]))
            .values(phone_e164=None, email="lan.ngoc@gmail.com", email_verified_at=utcnow())
        )
        await s.commit()
    eid = (await create(client, tk["h"], c["fid"], 1_240_000)).json()["id"]
    purpose = f"expense.approve:{eid}"
    st = await client.post(f"{ME}/step-up", headers=tq["h"], json={"purpose": purpose})
    assert st.status_code == 201, st.text
    assert st.json()["channel"] == "email" and st.json()["masked_email"] == "la•••@gmail.com"
    done = await client.post(
        f"{ME}/step-up/{st.json()['challenge_id']}:complete",
        headers=tq["h"],
        json={"otp": mail.last_code("lan.ngoc@gmail.com")},
    )
    assert done.status_code == 200, done.text
    r = await client.post(
        f"/api/v1/expense-requests/{eid}/approve",
        headers={**idem(tq["h"]), "X-Step-Up-Token": done.json()["step_up_token"]},
        json={},
    )
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "approved"
