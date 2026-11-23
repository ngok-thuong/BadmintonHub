"""End-to-end auth flows against a RUNNING stack (API + ARQ worker + Postgres + Redis).

Not part of ``uv run pytest`` (lives outside ``tests/``). Run:

    E2E_BASE_URL=http://127.0.0.1:8096 uv run pytest e2e -q

The server must run with ENVIRONMENT=development, OTP_DEBUG_ECHO=true, EMAIL_SENDER=console,
EMAIL_DISPATCH=arq (the real worker sends the email), LOGIN_METHODS=email,password,google,facebook,
BREVO_WEBHOOK_TOKEN=e2e-brevo-token, and IP/device/captcha limits raised (one client IP runs
every test). See docs/backend/E2E.md.
"""

import os
import time
import uuid
from typing import Any

import httpx
import pytest

BASE = os.environ.get("E2E_BASE_URL", "http://127.0.0.1:8096") + "/api/v1"
BREVO_TOKEN = os.environ.get("E2E_BREVO_TOKEN", "e2e-brevo-token")
RUN = uuid.uuid4().hex[:8]


def email(tag: str) -> str:
    return f"e2e.{tag}.{RUN}@example.com"


@pytest.fixture
def c():
    with httpx.Client(base_url=BASE, timeout=15) as client:
        yield client


def device() -> dict[str, Any]:
    return {"installation_id": str(uuid.uuid4()), "platform": "android", "app_version": "e2e"}


def request_code(c: httpx.Client, addr: str, purpose: str = "login", h=None) -> dict[str, Any]:
    r = c.post("/auth/otp/request", json={"email": addr, "purpose": purpose}, headers=h or {})
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["channel"] == "email" and j["debug_code"] and len(j["debug_code"]) == 6
    return j


def wait_sent(c: httpx.Client, challenge_id: str) -> str:
    """The ARQ worker delivers asynchronously: queued → sent."""
    st = None
    for _ in range(40):
        st = c.get(f"/auth/otp/{challenge_id}/status").json()["delivery_status"]
        if st != "queued":
            return st
        time.sleep(0.25)
    return st or "queued"


def login(c: httpx.Client, addr: str) -> dict[str, Any]:
    ch = request_code(c, addr)
    assert wait_sent(c, ch["challenge_id"]) == "sent"
    r = c.post(
        "/auth/otp/verify",
        json={"challenge_id": ch["challenge_id"], "code": ch["debug_code"], "device": device()},
    )
    assert r.status_code == 200, r.text
    j = r.json()
    j["h"] = {"Authorization": f"Bearer {j['access_token']}"}
    return j


def onboard(c: httpx.Client, j: dict[str, Any], name: str = "Tuấn Kiệt") -> None:
    r = c.put(
        "/me/onboarding/profile",
        headers=j["h"],
        json={"full_name": name, "self_assessed_rating": 1350},
    )
    assert r.status_code == 200, r.text


def step_up(c: httpx.Client, h: dict[str, str], purpose: str) -> tuple[str, dict[str, Any]]:
    r = c.post("/me/step-up", headers=h, json={"purpose": purpose})
    assert r.status_code == 201, r.text
    s = r.json()
    done = c.post(
        f"/me/step-up/{s['challenge_id']}:complete", headers=h, json={"otp": s["debug_code"]}
    )
    assert done.status_code == 200, done.text
    return done.json()["step_up_token"], s


# ------------------------------------------------------------------------------ tests
def test_server_is_up(c):
    assert c.get("/ping").status_code == 200


def test_new_user_signs_up_with_email_otp_and_onboards(c):
    addr = email("new")
    j = login(c, addr)
    assert j["is_new_user"] is True and j["onboarding_step"] == "profile"
    assert j["user"]["email"] == addr and j["user"]["email_verified"] is True
    assert j["user"]["providers"] == ["email"]
    # Onboarding gates the app (ONBOARDING_REQUIRED) until the profile is set.
    onboard(c, j)
    me = c.get("/auth/me", headers=j["h"])
    assert me.status_code == 200 and me.json()["full_name"] == "Tuấn Kiệt"
    # Second login: same account, onboarding done.
    again = login(c, addr)
    assert again["is_new_user"] is False and again["onboarding_step"] == "done"
    assert again["user"]["id"] == j["user"]["id"]


def test_email_is_normalised_but_aliases_are_not_folded(c):
    base = email("alias")
    j1 = login(c, "  " + base.upper() + " ")
    assert j1["user"]["email"] == base
    local, domain = base.split("@")
    j2 = login(c, f"{local}+tag@{domain}")
    assert j2["user"]["id"] != j1["user"]["id"]


def test_responses_do_not_reveal_existing_accounts(c):
    known = email("known")
    login(c, known)
    a = c.post("/auth/otp/request", json={"email": known, "purpose": "login"})
    b = c.post("/auth/otp/request", json={"email": email("unknown"), "purpose": "login"})
    assert a.status_code == b.status_code == 200
    assert set(a.json()) == set(b.json())


def test_wrong_code_attempts_then_lockout_of_the_challenge(c):
    ch = request_code(c, email("wrong"))
    wrong = "000000" if ch["debug_code"] != "000000" else "111111"
    codes = []
    for _ in range(5):
        r = c.post("/auth/otp/verify", json={"challenge_id": ch["challenge_id"], "code": wrong})
        codes.append(r.json()["code"])
    assert codes[:4] == ["OTP_INVALID"] * 4 and codes[4] == "OTP_TOO_MANY_ATTEMPTS"
    # The right code no longer works on an exhausted challenge.
    r = c.post(
        "/auth/otp/verify", json={"challenge_id": ch["challenge_id"], "code": ch["debug_code"]}
    )
    assert r.status_code >= 400


def test_code_is_single_use_and_resend_rules(c):
    addr = email("single")
    ch = request_code(c, addr)
    body = {"challenge_id": ch["challenge_id"], "code": ch["debug_code"]}
    assert c.post("/auth/otp/verify", json=body).status_code == 200
    assert c.post("/auth/otp/verify", json=body).status_code == 400  # already used
    ch2 = request_code(c, addr)
    r = c.post("/auth/otp/resend", json={"challenge_id": ch2["challenge_id"]})
    assert r.status_code == 429 and r.json()["code"] == "OTP_RESEND_TOO_SOON"
    assert 0 < r.json()["details"]["retry_after_s"] <= 60


def test_new_code_cancels_the_previous_one(c):
    addr = email("cancel")
    first = request_code(c, addr)
    # A fresh request (not a resend) is also held by the 60 s cooldown, then invalidates the
    # older pending challenge (UC-01-08 step 7).
    r = c.post("/auth/otp/request", json={"email": addr, "purpose": "login"})
    assert r.status_code == 429
    time.sleep(61)
    r = c.post("/auth/otp/request", json={"email": addr, "purpose": "login"})
    assert r.status_code == 200, r.text
    r = c.post(
        "/auth/otp/verify",
        json={"challenge_id": first["challenge_id"], "code": first["debug_code"]},
    )
    assert r.status_code == 400 and r.json()["code"] == "OTP_INVALID"


def test_per_email_hourly_limit(c):
    addr = email("limit")
    seen = []
    for _ in range(7):
        r = c.post("/auth/otp/request", json={"email": addr, "purpose": "login"})
        seen.append(r.status_code)
        if r.status_code == 429:
            assert r.json()["code"] in ("OTP_RATE_LIMITED", "OTP_RESEND_TOO_SOON")
            assert r.json()["details"]["retry_after_s"] > 0
            break
    assert 429 in seen


def test_invalid_and_disposable_emails_rejected(c):
    r = c.post("/auth/otp/request", json={"email": "not-an-email", "purpose": "login"})
    assert r.status_code == 422
    r = c.post("/auth/otp/request", json={"email": f"x{RUN}@mailinator.com", "purpose": "login"})
    assert r.status_code == 422 and r.json()["code"] == "EMAIL_DISPOSABLE"


def test_phone_login_is_disabled(c):
    r = c.post("/auth/otp/request", json={"phone_e164": "0912345386", "purpose": "login"})
    assert r.status_code == 422 and r.json()["code"] == "LOGIN_METHOD_DISABLED"


def test_removed_methods_and_unconfigured_social(c):
    # Email + password lives at /auth/password/login; there is no /auth/login or /register.
    assert c.post("/auth/login", json={"email": "a@b.co", "password": "x" * 10}).status_code in (
        404,
        405,
    )
    r = c.post("/auth/social", json={"provider": "apple", "token": "x" * 20})
    assert r.status_code == 422
    # No Google/Facebook credentials on the E2E server: the API answers clearly, no 500.
    for provider in ("google", "facebook"):
        r = c.post("/auth/social", json={"provider": provider, "token": "x" * 30})
        assert r.status_code in (401, 503), r.text
        assert r.json()["code"] in ("PROVIDER_NOT_CONFIGURED", "SOCIAL_TOKEN_INVALID")


def test_refresh_rotation_and_reuse_detection(c):
    j = login(c, email("refresh"))
    r1 = c.post("/auth/refresh", json={"refresh_token": j["refresh_token"]})
    assert r1.status_code == 200
    new = r1.json()
    assert new["refresh_token"] != j["refresh_token"]
    assert (
        c.get("/auth/me", headers={"Authorization": f"Bearer {new['access_token']}"}).status_code
        == 200
    )
    # Replaying the old refresh token after the grace window revokes the session.
    time.sleep(31)
    r2 = c.post("/auth/refresh", json={"refresh_token": j["refresh_token"]})
    assert r2.status_code == 401 and r2.json()["code"] == "REFRESH_TOKEN_REUSED"
    r3 = c.post("/auth/refresh", json={"refresh_token": new["refresh_token"]})
    assert r3.status_code == 401


def test_logout_and_logout_all(c):
    addr = email("logout")
    a = login(c, addr)
    b = login(c, addr)
    assert c.post("/auth/logout", headers=a["h"]).status_code == 204
    assert c.post("/auth/refresh", json={"refresh_token": a["refresh_token"]}).status_code == 401
    assert c.get("/auth/me", headers=a["h"]).status_code == 401
    assert c.get("/auth/me", headers=b["h"]).status_code == 200
    assert c.post("/auth/logout-all", headers=b["h"]).status_code == 204
    assert c.get("/auth/me", headers=b["h"]).status_code == 401
    assert c.post("/auth/refresh", json={"refresh_token": b["refresh_token"]}).status_code == 401


def test_step_up_over_email_link_and_unlink_identities(c):
    j = login(c, email("ident"))
    onboard(c, j)
    ids = c.get("/me/identities", headers=j["h"]).json()
    assert [i["provider"] for i in ids] == ["email"]
    # The only method cannot be removed, even with a valid step-up (sent over email).
    tok, s = step_up(c, j["h"], "identity.unlink")
    assert s["channel"] == "email" and s["masked_email"] and s["masked_phone"] is None
    r = c.delete(f"/me/identities/{ids[0]['id']}", headers={**j["h"], "X-Step-Up-Token": tok})
    assert r.status_code == 409 and r.json()["code"] == "LAST_IDENTITY"
    # Without step-up → STEP_UP_REQUIRED.
    r = c.delete(f"/me/identities/{ids[0]['id']}", headers=j["h"])
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"


def test_account_deletion_needs_email_step_up(c):
    addr = email("delete")
    j = login(c, addr)
    onboard(c, j)
    confirm = {"confirm": "XOÁ"}
    r = c.request("DELETE", "/me", headers=j["h"], json={"confirm": "xoa"})
    assert r.status_code == 422 and r.json()["code"] == "CONFIRMATION_MISMATCH"
    r = c.request("DELETE", "/me", headers=j["h"], json=confirm)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    tok, _ = step_up(c, j["h"], "account.delete")
    r = c.request("DELETE", "/me", headers={**j["h"], "X-Step-Up-Token": tok}, json=confirm)
    assert r.status_code == 202, r.text
    assert c.get("/auth/me", headers=j["h"]).status_code == 401
    # Signing in again with the same email creates a NEW account (F02 A3).
    again = login(c, addr)
    assert again["is_new_user"] is True and again["user"]["id"] != j["user"]["id"]


def test_bounce_webhook_suppresses_the_address(c):
    addr = email("bounce")
    r = c.post(
        f"/webhooks/email/brevo?token={BREVO_TOKEN}",
        json={"event": "hard_bounce", "email": addr},
    )
    assert r.status_code == 200, r.text
    r = c.post("/auth/otp/request", json={"email": addr, "purpose": "login"})
    assert r.status_code == 422 and r.json()["code"] == "EMAIL_UNDELIVERABLE"
    bad = c.post("/webhooks/email/brevo?token=wrong", json={"event": "hard_bounce", "email": addr})
    assert bad.status_code == 401


# ------------------------------------------------------------------ password (UC-01-10/11)
PASSWORD = "cầu lông sáng thứ bảy"
NEW_PASSWORD = "vợt mới căng 11kg"


def password_login(c: httpx.Client, addr: str, password: str) -> httpx.Response:
    return c.post(
        "/auth/password/login", json={"email": addr, "password": password, "device": device()}
    )


def test_sign_up_with_email_otp_then_password_login(c):
    addr = email("pw")
    j = login(c, addr)  # sign-up = email OTP
    assert j["is_new_user"] is True and j["user"]["has_password"] is False
    weak = c.post("/me/password", headers=j["h"], json={"password": "password123"})
    assert weak.status_code == 422 and weak.json()["code"] == "WEAK_PASSWORD"
    assert weak.json()["details"]["reason"] == "common"
    r = c.post("/me/password", headers=j["h"], json={"password": PASSWORD})
    assert r.status_code == 204, r.text
    assert c.get("/auth/me", headers=j["h"]).json()["has_password"] is True
    assert c.post("/auth/logout", headers=j["h"]).status_code == 204

    r = password_login(c, addr, PASSWORD)
    assert r.status_code == 200, r.text
    out = r.json()
    assert out["is_new_user"] is False and out["user"]["id"] == j["user"]["id"]
    assert out["user"]["has_password"] is True
    # Wrong password and unknown email look the same.
    bad = password_login(c, addr, "không phải mật khẩu")
    unknown = password_login(c, email("pw-unknown"), PASSWORD)
    assert bad.status_code == unknown.status_code == 401
    assert bad.json()["code"] == unknown.json()["code"] == "INVALID_CREDENTIALS"
    # Change needs the current password; other sessions are revoked.
    h = {"Authorization": f"Bearer {out['access_token']}"}
    other = password_login(c, addr, PASSWORD).json()
    r = c.post(
        "/me/password",
        headers=h,
        json={"password": NEW_PASSWORD, "current_password": "không phải mật khẩu"},
    )
    assert r.status_code == 400 and r.json()["code"] == "INVALID_PASSWORD"
    r = c.post(
        "/me/password", headers=h, json={"password": NEW_PASSWORD, "current_password": PASSWORD}
    )
    assert r.status_code == 204, r.text
    assert c.get("/auth/me", headers=h).status_code == 200
    rr = c.post("/auth/refresh", json={"refresh_token": other["refresh_token"]})
    assert rr.status_code == 401
    assert password_login(c, addr, NEW_PASSWORD).status_code == 200


def test_password_lock_after_five_failures(c):
    addr = email("pw-lock")
    j = login(c, addr)
    assert c.post("/me/password", headers=j["h"], json={"password": PASSWORD}).status_code == 204
    for _ in range(5):
        assert password_login(c, addr, "không phải mật khẩu").status_code == 401
    r = password_login(c, addr, PASSWORD)
    assert r.status_code == 429 and r.json()["code"] == "PASSWORD_LOCKED"
    assert r.json()["details"]["retry_after_s"] > 0


def test_forgot_password(c):
    addr = email("pw-reset")
    j = login(c, addr)
    assert c.post("/me/password", headers=j["h"], json={"password": PASSWORD}).status_code == 204
    ch = request_code(c, addr, "reset_password")
    assert wait_sent(c, ch["challenge_id"]) == "sent"
    r = c.post(
        "/auth/password/reset",
        json={
            "challenge_id": ch["challenge_id"],
            "code": ch["debug_code"],
            "password": NEW_PASSWORD,
            "device": device(),
        },
    )
    assert r.status_code == 200, r.text
    out = r.json()
    assert out["user"]["id"] == j["user"]["id"] and out["user"]["has_password"] is True
    # Every older session is revoked; the new one works.
    assert c.get("/auth/me", headers=j["h"]).status_code == 401
    assert c.post("/auth/refresh", json={"refresh_token": j["refresh_token"]}).status_code == 401
    new_h = {"Authorization": f"Bearer {out['access_token']}"}
    assert c.get("/auth/me", headers=new_h).status_code == 200
    assert password_login(c, addr, PASSWORD).status_code == 401
    assert password_login(c, addr, NEW_PASSWORD).status_code == 200


def test_forgot_password_unknown_email_looks_the_same(c):
    known = email("pw-known")
    login(c, known)
    a = request_code(c, known, "reset_password")
    b = request_code(c, email("pw-nobody"), "reset_password")
    assert set(a) == set(b)
    # The decoy code never resets anything.
    r = c.post(
        "/auth/password/reset",
        json={"challenge_id": b["challenge_id"], "code": b["debug_code"], "password": PASSWORD},
    )
    assert r.status_code == 400 and r.json()["code"] == "OTP_INVALID"


def test_protected_routes_require_a_valid_token(c):
    assert c.get("/auth/me").status_code == 401
    assert c.get("/auth/me", headers={"Authorization": "Bearer garbage"}).status_code == 401
