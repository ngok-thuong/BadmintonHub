"""Email + password sign-in and forgot password (F01 UC-01-10, UC-01-11; BR-01-43 … BR-01-48).
Accounts are created by email OTP (``email_login`` helper), then a password is set."""

import uuid
from datetime import timedelta

import pytest
from sqlalchemy import select, update

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.models import AuthSession, OtpChallenge, OutboxEvent, User
from app.services.identity.password import check_policy, common_passwords
from tests.conftest import email_login

P = "/api/v1/auth"
ME = "/api/v1/me"
EMAIL = "kiet@gmail.com"
PW = "cầu lông sáng thứ bảy"  # passphrase with spaces and Vietnamese accents
NEW_PW = "vợt mới căng 11kg"


async def age(sm, seconds: int = 61) -> None:
    """Moves every challenge's last send into the past (60 s gap, BR-01-32)."""
    async with sm() as s:
        await s.execute(
            update(OtpChallenge).values(last_sent_at=utcnow() - timedelta(seconds=seconds))
        )
        await s.commit()


async def signup(client, mail, email=EMAIL, password=PW) -> dict:
    """Email OTP sign-up, then the first password from the fresh session."""
    j = await email_login(client, mail, email)
    r = await client.post(f"{ME}/password", headers=j["h"], json={"password": password})
    assert r.status_code == 204, r.text
    return j


async def login(client, email=EMAIL, password=PW, **extra):
    return await client.post(
        f"{P}/password/login", json={"email": email, "password": password, **extra}
    )


def bearer(j: dict) -> dict:
    return {"Authorization": f"Bearer {j['access_token']}"}


# ---------------------------------------------------------------------- login
async def test_login_ok(client, mail, sessionmaker):
    j = await signup(client, mail)
    dev = {"installation_id": str(uuid.uuid4()), "platform": "android"}
    r = await login(client, "  KIET@gmail.com ", device=dev)
    assert r.status_code == 200, r.text
    out = r.json()
    assert out["is_new_user"] is False and out["user"]["id"] == j["user"]["id"]
    assert out["user"]["has_password"] is True and out["refresh_token"]
    assert set(out) == set(j) - {"h"}
    me = await client.get(f"{P}/me", headers=bearer(out))
    assert me.status_code == 200 and me.json()["has_password"] is True
    async with sessionmaker() as s:
        u = (await s.scalars(select(User))).one()
        assert u.password_hash.startswith("$argon2id$") and PW not in u.password_hash
        assert u.password_changed_at is not None
        ev = (
            await s.scalars(select(OutboxEvent).where(OutboxEvent.event_type == "user.logged_in"))
        ).all()
        assert any(e.payload.get("method") == "password" for e in ev)


async def test_password_is_unicode_normalised(client, mail):
    import unicodedata

    await signup(client, mail)
    r = await login(client, password=unicodedata.normalize("NFD", PW))
    assert r.status_code == 200, r.text


async def test_has_password_false_after_otp_signup(client, mail):
    j = await email_login(client, mail)
    assert j["user"]["has_password"] is False
    me = await client.get(f"{P}/me", headers=j["h"])
    assert me.json()["has_password"] is False


async def test_wrong_unknown_and_no_password_look_the_same(client, mail, sessionmaker):
    await signup(client, mail)
    await email_login(client, mail, "nopass@gmail.com")
    answers = [
        await login(client, password="sai mật khẩu rồi"),
        await login(client, email="nobody@gmail.com"),
        await login(client, email="nopass@gmail.com"),
    ]
    for r in answers:
        assert r.status_code == 401, r.text
        assert r.json()["code"] == "INVALID_CREDENTIALS"
        assert r.json()["message"] == "Email hoặc mật khẩu không đúng."
        assert r.json()["details"] == {}
    assert len({tuple(sorted(r.headers.keys())) for r in answers}) == 1


async def test_login_never_creates_account(client, sessionmaker):
    r = await login(client, email="new@gmail.com")
    assert r.status_code == 401
    async with sessionmaker() as s:
        assert (await s.scalars(select(User))).all() == []


async def test_lock_after_five_failures(client, mail):
    await signup(client, mail)
    for _ in range(settings.password_max_failures):
        r = await login(client, password="không phải mật khẩu")
        assert r.status_code == 401
    locked = await login(client)  # even the right password
    assert locked.status_code == 429 and locked.json()["code"] == "PASSWORD_LOCKED"
    retry = locked.json()["details"]["retry_after_s"]
    assert 0 < retry <= settings.password_lock_minutes * 60
    assert locked.headers["retry-after"] == str(retry)
    # Unknown emails lock the same way (no enumeration through the lock).
    for _ in range(settings.password_max_failures):
        await login(client, email="ghost@gmail.com")
    assert (await login(client, email="ghost@gmail.com")).json()["code"] == "PASSWORD_LOCKED"


async def test_lock_expires(client, mail, redis):
    await signup(client, mail)
    for _ in range(settings.password_max_failures):
        await login(client, password="không phải mật khẩu")
    assert (await login(client)).status_code == 429
    for k in await redis.keys("pw:lock:*"):
        await redis.delete(k)
    assert (await login(client)).status_code == 200


async def test_success_resets_failure_counter(client, mail):
    await signup(client, mail)
    for _ in range(settings.password_max_failures - 1):
        assert (await login(client, password="không phải mật khẩu")).status_code == 401
    assert (await login(client)).status_code == 200
    for _ in range(settings.password_max_failures - 1):
        assert (await login(client, password="không phải mật khẩu")).status_code == 401
    assert (await login(client)).status_code == 200


async def test_ip_limit(client, mail, monkeypatch):
    monkeypatch.setattr(settings, "password_ip_max_failures", 3)
    for i in range(3):
        assert (await login(client, email=f"u{i}@gmail.com")).status_code == 401
    r = await login(client, email="other@gmail.com")
    assert r.status_code == 429 and r.json()["code"] == "RATE_LIMITED"
    assert r.json()["details"]["retry_after_s"] > 0


async def test_password_method_disabled(client, mail, monkeypatch):
    await signup(client, mail)
    monkeypatch.setattr(settings, "login_methods", "email,google,facebook")
    r = await login(client)
    assert r.status_code == 422 and r.json()["code"] == "LOGIN_METHOD_DISABLED"
    r = await client.post(f"{P}/otp/request", json={"email": EMAIL, "purpose": "reset_password"})
    assert r.status_code == 422 and r.json()["code"] == "LOGIN_METHOD_DISABLED"


async def test_suspended_account(client, mail, sessionmaker):
    await signup(client, mail)
    async with sessionmaker() as s:
        await s.execute(update(User).values(status="suspended"))
        await s.commit()
    r = await login(client)
    assert r.status_code == 403 and r.json()["code"] == "ACCOUNT_SUSPENDED"
    # Wrong password on a suspended account still answers like any wrong password.
    r = await login(client, password="không phải mật khẩu")
    assert r.status_code == 401 and r.json()["code"] == "INVALID_CREDENTIALS"


async def test_deleted_account_cannot_login(client, mail, sessionmaker):
    from app.services.identity.auth import AuthService

    j = await signup(client, mail)
    async with sessionmaker() as s:
        u = await s.get(User, uuid.UUID(j["user"]["id"]))
        await AuthService(s).delete_account(u)
        await s.commit()
        assert u.password_hash is None
    r = await login(client)
    assert r.status_code == 401 and r.json()["code"] == "INVALID_CREDENTIALS"


async def test_rehash_when_parameters_change(client, mail, sessionmaker):
    from argon2 import PasswordHasher

    await signup(client, mail)
    weak = PasswordHasher(time_cost=1, memory_cost=8192, parallelism=1).hash(PW)
    async with sessionmaker() as s:
        await s.execute(update(User).values(password_hash=weak))
        await s.commit()
    assert (await login(client)).status_code == 200
    async with sessionmaker() as s:
        u = (await s.scalars(select(User))).one()
        assert u.password_hash != weak and "m=65536" in u.password_hash


# ------------------------------------------------------------- set / change
async def test_first_password_needs_fresh_session(client, mail, sessionmaker):
    j = await email_login(client, mail)
    async with sessionmaker() as s:
        await s.execute(
            update(AuthSession).values(
                created_at=utcnow() - timedelta(minutes=settings.password_fresh_session_minutes + 1)
            )
        )
        await s.commit()
    r = await client.post(f"{ME}/password", headers=j["h"], json={"password": PW})
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    assert r.json()["details"]["purpose"] == "password.change"

    st = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "password.change"})
    assert st.status_code == 201, st.text
    done = await client.post(
        f"{ME}/step-up/{st.json()['challenge_id']}:complete",
        headers=j["h"],
        json={"otp": mail.last_code(EMAIL)},
    )
    tok = done.json()["step_up_token"]
    r = await client.post(
        f"{ME}/password", headers=j["h"], json={"password": PW, "step_up_token": tok}
    )
    assert r.status_code == 204, r.text
    # The token is single use.
    r = await client.post(
        f"{ME}/password", headers=j["h"], json={"password": NEW_PW, "step_up_token": tok}
    )
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    assert (await login(client)).status_code == 200


async def test_change_requires_current_password_and_revokes_others(client, mail, sessionmaker):
    j = await signup(client, mail)
    other = (await login(client)).json()
    # No current password, no step-up.
    r = await client.post(f"{ME}/password", headers=j["h"], json={"password": NEW_PW})
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    # Wrong current password.
    r = await client.post(
        f"{ME}/password",
        headers=j["h"],
        json={"password": NEW_PW, "current_password": "không phải mật khẩu"},
    )
    assert r.status_code == 400 and r.json()["code"] == "INVALID_PASSWORD"
    r = await client.post(
        f"{ME}/password", headers=j["h"], json={"password": NEW_PW, "current_password": PW}
    )
    assert r.status_code == 204, r.text
    # This session lives on, the other one is revoked (access and refresh).
    assert (await client.get(f"{P}/me", headers=j["h"])).status_code == 200
    gone = await client.get(f"{P}/me", headers=bearer(other))
    assert gone.status_code == 401 and gone.json()["code"] == "SESSION_REVOKED"
    rr = await client.post(f"{P}/refresh", json={"refresh_token": other["refresh_token"]})
    assert rr.status_code == 401
    assert (await login(client)).status_code == 401
    assert (await login(client, password=NEW_PW)).status_code == 200
    async with sessionmaker() as s:
        ev = (
            await s.scalars(
                select(OutboxEvent)
                .where(OutboxEvent.event_type == "auth.password_changed")
                .order_by(OutboxEvent.created_at)
            )
        ).all()
        assert [e.payload["kind"] for e in ev] == ["set", "change"]
        assert ev[-1].payload["sessions_revoked"] == 1


async def test_wrong_current_password_counts_toward_lock(client, mail):
    j = await signup(client, mail)
    for _ in range(settings.password_max_failures):
        r = await client.post(
            f"{ME}/password",
            headers=j["h"],
            json={"password": NEW_PW, "current_password": "không phải mật khẩu"},
        )
        assert r.status_code == 400
    r = await client.post(
        f"{ME}/password", headers=j["h"], json={"password": NEW_PW, "current_password": PW}
    )
    assert r.status_code == 429 and r.json()["code"] == "PASSWORD_LOCKED"
    assert (await login(client)).json()["code"] == "PASSWORD_LOCKED"


async def test_change_with_step_up_token(client, mail, sessionmaker):
    j = await signup(client, mail)
    st = await client.post(f"{ME}/step-up", headers=j["h"], json={"purpose": "password.change"})
    done = await client.post(
        f"{ME}/step-up/{st.json()['challenge_id']}:complete",
        headers=j["h"],
        json={"otp": mail.last_code(EMAIL)},
    )
    r = await client.post(
        f"{ME}/password",
        headers=j["h"],
        json={"password": NEW_PW, "step_up_token": done.json()["step_up_token"]},
    )
    assert r.status_code == 204, r.text
    assert (await login(client, password=NEW_PW)).status_code == 200


async def test_set_password_requires_auth(client):
    r = await client.post(f"{ME}/password", json={"password": PW})
    assert r.status_code == 401


@pytest.mark.parametrize(
    ("password", "reason"),
    [
        ("short7!", "too_short"),
        ("x" * 129, "too_long"),
        ("password123", "common"),
        ("PassWord123", "common"),
        ("kiet-cau-long-2026", "contains_email"),
    ],
)
async def test_policy_reasons(client, mail, password, reason):
    j = await email_login(client, mail)
    r = await client.post(f"{ME}/password", headers=j["h"], json={"password": password})
    assert r.status_code == 422, r.text
    assert r.json()["code"] == "WEAK_PASSWORD" and r.json()["details"]["reason"] == reason


def test_policy_unit():
    assert len(common_passwords()) > 5000
    check_policy("a b c d e f", None)  # passphrase with spaces is fine
    check_policy("x" * 128, None)
    check_policy("ổ khóa 8ký", None)  # 8 code points, NFC
    check_policy("abcabc-xyz", "abc@gmail.com")  # local part < 4 characters is not checked
    with pytest.raises(AppError) as e:
        check_policy("ổ khóa", None)
    assert e.value.details == {"reason": "too_short"}


# ------------------------------------------------------------ forgot password
async def reset_request(client, email=EMAIL):
    return await client.post(f"{P}/otp/request", json={"email": email, "purpose": "reset_password"})


async def test_reset_flow_end_to_end(client, mail, sessionmaker):
    j = await signup(client, mail)
    other = (await login(client)).json()
    # Lock the email first: the reset lifts it.
    for _ in range(settings.password_max_failures):
        await login(client, password="không phải mật khẩu")
    assert (await login(client)).status_code == 429

    await age(sessionmaker)
    r = await reset_request(client)
    assert r.status_code == 200, r.text
    ch = r.json()
    assert ch["channel"] == "email" and ch["masked_email"] == "ki•••@gmail.com"
    msg = mail.messages[-1]
    code = mail.last_code(EMAIL)
    assert msg.subject == f"{code} là mã đặt lại mật khẩu SmashClub"
    # A reset code does not sign in through /otp/verify.
    v = await client.post(
        f"{P}/otp/verify", json={"challenge_id": ch["challenge_id"], "code": code}
    )
    assert v.status_code == 404
    # Weak password is refused before the code is used.
    weak = await client.post(
        f"{P}/password/reset",
        json={"challenge_id": ch["challenge_id"], "code": code, "password": "password123"},
    )
    assert weak.status_code == 422 and weak.json()["details"]["reason"] == "common"
    # Wrong code counts attempts like otp/verify.
    bad = await client.post(
        f"{P}/password/reset",
        json={
            "challenge_id": ch["challenge_id"],
            "code": "000000" if code != "000000" else "111111",
            "password": NEW_PW,
        },
    )
    assert bad.status_code == 400 and bad.json()["code"] == "OTP_INVALID"
    assert bad.json()["details"]["attempts_left"] == 4

    dev = {"installation_id": str(uuid.uuid4()), "platform": "ios"}
    ok = await client.post(
        f"{P}/password/reset",
        json={"challenge_id": ch["challenge_id"], "code": code, "password": NEW_PW, "device": dev},
    )
    assert ok.status_code == 200, ok.text
    out = ok.json()
    assert out["is_new_user"] is False and out["user"]["id"] == j["user"]["id"]
    assert out["user"]["has_password"] is True
    # Every older session is gone.
    for old in (j, other):
        rr = await client.post(f"{P}/refresh", json={"refresh_token": old["refresh_token"]})
        assert rr.status_code == 401
        assert (await client.get(f"{P}/me", headers=bearer(old))).status_code == 401
    # The new tokens work.
    assert (await client.get(f"{P}/me", headers=bearer(out))).status_code == 200
    rr = await client.post(f"{P}/refresh", json={"refresh_token": out["refresh_token"]})
    assert rr.status_code == 200
    # Single use.
    again = await client.post(
        f"{P}/password/reset",
        json={"challenge_id": ch["challenge_id"], "code": code, "password": NEW_PW},
    )
    assert again.status_code == 400 and again.json()["code"] == "OTP_INVALID"
    # Lock lifted; old password dead, new one works.
    assert (await login(client)).status_code == 401
    assert (await login(client, password=NEW_PW)).status_code == 200


async def test_reset_sets_first_password(client, mail, sessionmaker):
    await email_login(client, mail)
    await age(sessionmaker)
    cid = (await reset_request(client)).json()["challenge_id"]
    r = await client.post(
        f"{P}/password/reset",
        json={"challenge_id": cid, "code": mail.last_code(EMAIL), "password": PW},
    )
    assert r.status_code == 200, r.text
    assert (await login(client)).status_code == 200


async def test_reset_request_enumeration_safe(client, mail, sessionmaker):
    await signup(client, mail)
    await age(sessionmaker)
    sent_before = len(mail.messages)
    known = await reset_request(client)
    unknown = await reset_request(client, "nobody@gmail.com")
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
    # Only the real account got a mail; the decoy is never mailed, not even on resend.
    assert len(mail.messages) == sent_before + 1
    assert [m.to for m in mail.messages[sent_before:]] == [EMAIL]
    await age(sessionmaker)
    rs = await client.post(f"{P}/otp/resend", json={"challenge_id": uj["challenge_id"]})
    assert rs.status_code == 200, rs.text
    assert len(mail.messages) == sent_before + 1
    st = await client.get(f"{P}/otp/{uj['challenge_id']}/status")
    assert st.json()["delivery_status"] == "sent"
    # Any code on the decoy answers like a wrong code.
    r = await client.post(
        f"{P}/password/reset",
        json={"challenge_id": uj["challenge_id"], "code": "123456", "password": NEW_PW},
    )
    assert r.status_code == 400 and r.json()["code"] == "OTP_INVALID"
    async with sessionmaker() as s:
        assert len((await s.scalars(select(User))).all()) == 1


async def test_reset_request_rate_limited_like_login(client, mail, sessionmaker):
    """Same 60 s gap as the email login code (BR-01-32), known or unknown address."""
    await signup(client, mail)
    for addr in (EMAIL, "nobody@gmail.com"):
        assert (await reset_request(client, addr)).status_code == 200
        again = await reset_request(client, addr)
        assert again.status_code == 429 and again.json()["code"] == "OTP_RESEND_TOO_SOON"


async def test_reset_purpose_needs_email(client):
    r = await client.post(
        f"{P}/otp/request", json={"phone_e164": "+84901234567", "purpose": "reset_password"}
    )
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
