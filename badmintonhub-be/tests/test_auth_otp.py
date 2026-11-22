"""Phone + OTP login (F01 UC-01-01/03, BR-01-01…08). SMS delivery is captured by a fake sender."""

from datetime import timedelta

import pytest
from sqlalchemy import select, update

from app.core.config import settings
from app.core.db import utcnow
from app.models import OtpChallenge, User

P = "/api/v1/auth"
PHONE = "+84901234567"


from tests.conftest import FakeSender  # noqa: E402,F401


async def request_code(client, phone=PHONE, **extra):
    return await client.post(f"{P}/otp/request", json={"phone_e164": phone, **extra})


async def verify(client, cid, code):
    return await client.post(f"{P}/otp/verify", json={"challenge_id": cid, "code": code})


def wrong(code: str) -> str:
    return "000000" if code != "000000" else "111111"


async def test_request_then_verify_creates_new_user(client, sms, sessionmaker):
    r = await request_code(client, "0901234567")  # local format is normalised
    assert r.status_code == 200
    j = r.json()
    assert sms.sent[0][0] == PHONE and len(sms.last_code) == 6
    assert j["masked"] == "+84 901 ••• 567" and j["channel"] == "sms"
    assert j["resend_after_s"] == settings.otp_resend_after_seconds
    assert j["debug_code"] is None  # OTP_DEBUG_ECHO off by default: code never leaves the SMS

    v = await verify(client, j["challenge_id"], sms.last_code)
    assert v.status_code == 200, v.text
    out = v.json()
    assert out["is_new_user"] is True and out["access_token"] and out["refresh_token"]
    me = await client.get(f"{P}/me", headers={"Authorization": f"Bearer {out['access_token']}"})
    assert me.status_code == 200 and me.json()["id"] == out["user"]["id"]
    async with sessionmaker() as s:
        u = (await s.scalars(select(User))).one()
        assert u.phone_e164 == PHONE


async def test_second_login_same_phone_returns_same_user(client, sms):
    first = await request_code(client)
    a = await verify(client, first.json()["challenge_id"], sms.last_code)
    second = await request_code(client)
    b = await verify(client, second.json()["challenge_id"], sms.last_code)
    assert a.json()["is_new_user"] is True and b.json()["is_new_user"] is False
    assert a.json()["user"]["id"] == b.json()["user"]["id"]


async def test_debug_code_only_when_echo_enabled(client, sms, monkeypatch):
    monkeypatch.setattr(settings, "otp_debug_echo", True)
    r = await request_code(client)
    assert r.json()["debug_code"] == sms.last_code


@pytest.mark.parametrize("bad", ["12345", "1234567", "abcdef", ""])
async def test_verify_rejects_malformed_code(client, sms, bad):
    cid = (await request_code(client)).json()["challenge_id"]
    r = await verify(client, cid, bad)
    assert r.status_code == 422


@pytest.mark.parametrize("phone", ["12345", "+15551234567", "0201234567", ""])
async def test_request_rejects_invalid_phone(client, phone):
    r = await request_code(client, phone)
    assert r.status_code in (422,)


async def test_wrong_code_increments_attempts_then_correct_works(client, sms, sessionmaker):
    cid = (await request_code(client)).json()["challenge_id"]
    r = await verify(client, cid, wrong(sms.last_code))
    assert r.status_code == 400
    assert r.json()["code"] == "OTP_INVALID"
    assert r.json()["details"]["attempts_left"] == settings.otp_max_attempts - 1
    async with sessionmaker() as s:  # the failed attempt is persisted despite the error
        assert (await s.scalars(select(OtpChallenge.attempts))).one() == 1
    ok = await verify(client, cid, sms.last_code)
    assert ok.status_code == 200


async def test_too_many_wrong_attempts_burns_challenge(client, sms):
    cid = (await request_code(client)).json()["challenge_id"]
    bad = wrong(sms.last_code)
    for i in range(settings.otp_max_attempts - 1):
        r = await verify(client, cid, bad)
        assert r.json()["code"] == "OTP_INVALID", i
    last = await verify(client, cid, bad)
    assert last.status_code == 400 and last.json()["code"] == "OTP_TOO_MANY_ATTEMPTS"
    # Even the right code no longer works on an exhausted challenge.
    r = await verify(client, cid, sms.last_code)
    assert r.json()["code"] == "OTP_TOO_MANY_ATTEMPTS"


async def test_code_cannot_be_reused(client, sms):
    cid = (await request_code(client)).json()["challenge_id"]
    code = sms.last_code
    assert (await verify(client, cid, code)).status_code == 200
    again = await verify(client, cid, code)
    assert again.status_code == 400 and again.json()["code"] == "OTP_INVALID"


async def test_expired_code(client, sms, sessionmaker):
    cid = (await request_code(client)).json()["challenge_id"]
    async with sessionmaker() as s:
        await s.execute(update(OtpChallenge).values(expires_at=utcnow() - timedelta(seconds=1)))
        await s.commit()
    r = await verify(client, cid, sms.last_code)
    assert r.status_code == 400 and r.json()["code"] == "OTP_EXPIRED"


async def test_unknown_challenge_404(client):
    r = await verify(client, "00000000-0000-0000-0000-000000000000", "123456")
    assert r.status_code == 404 and r.json()["code"] == "OTP_CHALLENGE_NOT_FOUND"


async def test_resend_cooldown_then_new_code_invalidates_old(client, sms, sessionmaker):
    first = (await request_code(client)).json()
    cid, old = first["challenge_id"], sms.last_code
    early = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert early.status_code == 429 and early.json()["code"] == "OTP_RESEND_TOO_SOON"
    assert 0 < early.json()["details"]["retry_after_s"] <= settings.otp_resend_after_seconds
    assert early.headers["retry-after"]
    assert len(sms.sent) == 1  # nothing sent during cooldown

    async with sessionmaker() as s:
        await s.execute(update(OtpChallenge).values(last_sent_at=utcnow() - timedelta(seconds=61)))
        await s.commit()
    ok = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert ok.status_code == 200 and ok.json()["challenge_id"] == cid
    assert len(sms.sent) == 2
    new = sms.last_code
    if new != old:  # 1-in-a-million collision otherwise
        assert (await verify(client, cid, old)).json()["code"] == "OTP_INVALID"
    assert (await verify(client, cid, new)).status_code == 200


async def test_resend_limit(client, sms, sessionmaker):
    cid = (await request_code(client)).json()["challenge_id"]
    for _ in range(settings.otp_max_resends):
        async with sessionmaker() as s:
            await s.execute(
                update(OtpChallenge).values(last_sent_at=utcnow() - timedelta(seconds=61))
            )
            await s.commit()
        assert (await client.post(f"{P}/otp/resend", json={"challenge_id": cid})).status_code == 200
    async with sessionmaker() as s:
        await s.execute(update(OtpChallenge).values(last_sent_at=utcnow() - timedelta(seconds=61)))
        await s.commit()
    r = await client.post(f"{P}/otp/resend", json={"challenge_id": cid})
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"


async def test_request_rate_limit_per_phone(client, sms):
    for _ in range(5):
        assert (await request_code(client)).status_code == 200
    r = await request_code(client)
    assert r.status_code == 429 and r.json()["code"] == "OTP_RATE_LIMITED"
    assert r.json()["details"]["retry_after_s"] > 0 and r.headers["retry-after"]
    assert len(sms.sent) == 5
    other = await request_code(client, "+84912345678")  # other phones unaffected
    assert other.status_code == 200


async def test_three_exhausted_challenges_lock_phone(client, sms):
    for _ in range(settings.otp_lock_after_exhausted):
        cid = (await request_code(client)).json()["challenge_id"]
        bad = wrong(sms.last_code)
        for _ in range(settings.otp_max_attempts):
            await verify(client, cid, bad)
    r = await request_code(client)
    assert r.status_code == 423 and r.json()["code"] == "PHONE_LOCKED"


async def test_sms_delivery_failure_maps_to_502(client, sms):
    sms.fail = True
    r = await request_code(client)
    assert r.status_code == 502 and r.json()["code"] == "SMS_DELIVERY_FAILED"


async def test_link_confirm_after_social_hits_phone_account(client, sms, verifiers, sessionmaker):
    # Phone account that owns an email -> Google login with that email must be confirmed by OTP.
    cid = (await request_code(client)).json()["challenge_id"]
    uid = (await verify(client, cid, sms.last_code)).json()["user"]["id"]
    async with sessionmaker() as s:
        await s.execute(update(User).values(email="k@example.com"))
        await s.commit()
    verifiers["google"].add("tok-1234567890", uid="g-9", email="k@example.com", email_verified=True)
    g = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-1234567890"})
    assert g.status_code == 409 and g.json()["code"] == "ACCOUNT_LINK_REQUIRED"
    link = g.json()["details"]["link_token"]
    assert g.json()["details"]["masked_phone"] == "+84 901 ••• 567"

    sent_before = len(sms.sent)
    r = await client.post(f"{P}/otp/request", json={"link_token": link})
    assert r.status_code == 200 and len(sms.sent) == sent_before + 1
    link_cid = r.json()["challenge_id"]

    # A plain login challenge cannot be used to confirm a link.
    login_cid = (await request_code(client)).json()["challenge_id"]
    bad = await client.post(
        f"{P}/link/confirm",
        json={"link_token": link, "challenge_id": login_cid, "code": sms.last_code},
    )
    assert bad.status_code == 404

    code = (await client.post(f"{P}/otp/resend", json={"challenge_id": link_cid})).status_code
    assert code == 429  # cooldown; the original link code is still the valid one
    link_code = [c for _, c in sms.sent][sent_before]
    ok = await client.post(
        f"{P}/link/confirm",
        json={"link_token": link, "challenge_id": link_cid, "code": link_code},
    )
    assert ok.status_code == 200, ok.text
    assert ok.json()["user"]["id"] == uid
    assert "google" in ok.json()["user"]["providers"]
    # Link token is single-use.
    again = await client.post(
        f"{P}/link/confirm",
        json={"link_token": link, "challenge_id": link_cid, "code": link_code},
    )
    assert again.status_code == 410 and again.json()["code"] == "LINK_TOKEN_EXPIRED"


async def test_link_confirm_wrong_code(client, sms, verifiers, sessionmaker):
    cid = (await request_code(client)).json()["challenge_id"]
    await verify(client, cid, sms.last_code)
    async with sessionmaker() as s:
        await s.execute(update(User).values(email="k@example.com"))
        await s.commit()
    verifiers["google"].add("tok-1234567890", uid="g-9", email="k@example.com", email_verified=True)
    g = await client.post(f"{P}/social", json={"provider": "google", "token": "tok-1234567890"})
    link = g.json()["details"]["link_token"]
    link_cid = (await client.post(f"{P}/otp/request", json={"link_token": link})).json()[
        "challenge_id"
    ]
    r = await client.post(
        f"{P}/link/confirm",
        json={"link_token": link, "challenge_id": link_cid, "code": wrong(sms.last_code)},
    )
    assert r.status_code == 400 and r.json()["code"] == "OTP_INVALID"
