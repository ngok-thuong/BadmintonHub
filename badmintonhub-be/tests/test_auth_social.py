import httpx as _httpx
from sqlalchemy import select

from app.core.config import settings
from app.models import User, UserIdentity

_REAL_ASYNC_CLIENT = _httpx.AsyncClient
P = "/api/v1/auth"


def body(provider, token="tok-1234567890"):
    return {"provider": provider, "token": token}


async def test_google_creates_user_then_logs_in_same_user(client, verifiers):
    verifiers["google"].add(
        "tok-1234567890",
        uid="g-1",
        email="G@Example.com",
        email_verified=True,
        name="Gia Gia",
        picture="http://img/p.png",
    )
    r = await client.post(f"{P}/social", json=body("google"))
    assert r.status_code == 200
    j = r.json()
    assert j["is_new_user"] is True and j["user"]["email"] == "g@example.com"
    assert j["user"]["providers"] == ["google"]
    assert j["user"]["email_verified"] is True and j["user"]["full_name"] == "Gia Gia"
    again = await client.post(f"{P}/social", json=body("google"))
    assert again.json()["is_new_user"] is False
    assert again.json()["user"]["id"] == j["user"]["id"]
    me = await client.get(f"{P}/me", headers={"Authorization": f"Bearer {j['access_token']}"})
    assert me.status_code == 200


async def test_facebook_without_email_creates_emailless_user(client, verifiers):
    verifiers["facebook"].add("tok-1234567890", uid="fb-9", name="Fb User")
    r = await client.post(f"{P}/social", json=body("facebook"))
    j = r.json()
    assert (
        r.status_code == 200
        and j["user"]["email"] is None
        and j["user"]["providers"] == ["facebook"]
    )


async def test_invalid_social_token_rejected(client):
    r = await client.post(f"{P}/social", json=body("google", "unknown-token-xyz"))
    assert r.status_code == 401 and r.json()["code"] == "SOCIAL_TOKEN_INVALID"


async def test_unsupported_provider_422(client):
    r = await client.post(f"{P}/social", json=body("myspace"))
    assert r.status_code == 422


async def test_links_to_existing_user_by_verified_email(client, verifiers, sessionmaker):
    verifiers["google"].add("tok-1234567890", uid="g-7", email="k@example.com", email_verified=True)
    verifiers["facebook"].add(
        "tok-fb-1234567", uid="f-7", email="K@example.com", email_verified=True
    )
    g = await client.post(f"{P}/social", json=body("google"))
    f = await client.post(f"{P}/social", json=body("facebook", "tok-fb-1234567"))
    assert g.json()["user"]["id"] == f.json()["user"]["id"]
    assert f.json()["is_new_user"] is False
    assert f.json()["user"]["providers"] == ["facebook", "google"]
    async with sessionmaker() as s:
        assert len((await s.scalars(select(User))).all()) == 1
        assert len((await s.scalars(select(UserIdentity))).all()) == 2


async def test_unverified_provider_email_never_links(client, verifiers):
    verifiers["google"].add("tok-1234567890", uid="g-u", email="u@example.com", email_verified=True)
    g = await client.post(f"{P}/social", json=body("google"))
    verifiers["facebook"].add(
        "tok-fb-1234567", uid="f-u", email="u@example.com", email_verified=False
    )
    r = await client.post(f"{P}/social", json=body("facebook", "tok-fb-1234567"))
    assert r.json()["user"]["id"] != g.json()["user"]["id"]
    assert r.json()["user"]["email"] is None


async def test_removed_login_methods_are_gone(client):
    """F01 scope: no Sign in with Apple; email + password lives at /auth/password/login only
    (no /register: accounts are created by email OTP)."""
    r = await client.post(f"{P}/social", json=body("apple"))
    assert r.status_code == 422
    for path in ("/register", "/login"):
        r = await client.post(f"{P}{path}", json={"email": "a@b.co", "password": "x" * 10})
        assert r.status_code in (404, 405)


async def test_suspended_user_blocked(client, verifiers, sessionmaker):
    verifiers["google"].add("tok-1234567890", uid="g-s", email="s@example.com", email_verified=True)
    await client.post(f"{P}/social", json=body("google"))
    async with sessionmaker() as s:
        u = (await s.scalars(select(User))).one()
        u.status = "suspended"
        await s.commit()
    r = await client.post(f"{P}/social", json=body("google"))
    assert r.status_code == 403 and r.json()["code"] == "ACCOUNT_SUSPENDED"


# ---- real verifier classes, with network mocked / config absent -------------
async def test_google_not_configured_fails_clearly(monkeypatch):
    from app.core.errors import AppError
    from app.services.identity.social import GoogleVerifier

    monkeypatch.setattr(settings, "google_client_id", "")
    try:
        await GoogleVerifier().verify("x" * 20)
    except AppError as e:
        assert e.status_code == 503 and e.code == "PROVIDER_NOT_CONFIGURED"
    else:
        raise AssertionError("expected AppError")


async def test_google_verifier_maps_claims(monkeypatch):
    from app.services.identity import social

    monkeypatch.setattr(settings, "google_client_id", "cid-1.apps.googleusercontent.com, cid-2")
    seen = {}

    def fake_verify(token, request, audience):
        seen["aud"] = audience
        return {
            "iss": "https://accounts.google.com",
            "sub": "123",
            "email": "a@b.co",
            "email_verified": True,
            "name": "A B",
            "picture": "p",
            "nonce": "n1",
        }

    monkeypatch.setattr(social.google_id_token, "verify_oauth2_token", fake_verify)
    p = await social.GoogleVerifier().verify("t" * 20, nonce="n1")
    assert (
        p.uid == "123"
        and p.email_verified
        and seen["aud"] == ["cid-1.apps.googleusercontent.com", "cid-2"]
    )
    import pytest

    from app.core.errors import AppError

    with pytest.raises(AppError):
        await social.GoogleVerifier().verify("t" * 20, nonce="other")

    def boom(*a, **k):
        raise ValueError("Wrong number of segments")

    monkeypatch.setattr(social.google_id_token, "verify_oauth2_token", boom)
    with pytest.raises(AppError) as ei:
        await social.GoogleVerifier().verify("t" * 20)
    assert ei.value.code == "SOCIAL_TOKEN_INVALID"


def _fb_client(monkeypatch, routes):
    import httpx

    from app.services.identity import social

    real = _REAL_ASYNC_CLIENT

    def handler(req: httpx.Request) -> httpx.Response:
        for suffix, resp in routes.items():
            if req.url.path.endswith(suffix):
                return resp(req) if callable(resp) else resp
        return httpx.Response(404)

    monkeypatch.setattr(
        social.httpx, "AsyncClient", lambda **kw: real(transport=httpx.MockTransport(handler), **kw)
    )


async def test_facebook_verifier_happy_and_wrong_app(monkeypatch):
    import httpx
    import pytest

    from app.core.errors import AppError
    from app.services.identity.social import FacebookVerifier

    monkeypatch.setattr(settings, "facebook_app_id", "APP1")
    monkeypatch.setattr(settings, "facebook_app_secret", "shh")
    me = {"id": "42", "name": "Fb", "email": "f@b.co", "picture": {"data": {"url": "u"}}}
    _fb_client(
        monkeypatch,
        {
            "/debug_token": httpx.Response(
                200, json={"data": {"is_valid": True, "app_id": "APP1", "user_id": "42"}}
            ),
            "/me": lambda req: (
                httpx.Response(200, json=me)
                if "appsecret_proof" in req.url.params
                else httpx.Response(400)
            ),
        },
    )
    p = await FacebookVerifier().verify("tok" * 10)
    assert (p.uid, p.email, p.email_verified, p.picture) == ("42", "f@b.co", True, "u")

    _fb_client(
        monkeypatch,
        {
            "/debug_token": httpx.Response(
                200, json={"data": {"is_valid": True, "app_id": "OTHER", "user_id": "42"}}
            ),
        },
    )
    with pytest.raises(AppError) as ei:
        await FacebookVerifier().verify("tok" * 10)
    assert ei.value.code == "SOCIAL_TOKEN_INVALID"

    _fb_client(
        monkeypatch,
        {
            "/debug_token": httpx.Response(200, json={"data": {"is_valid": False}}),
        },
    )
    with pytest.raises(AppError):
        await FacebookVerifier().verify("tok" * 10)


async def test_facebook_not_configured(monkeypatch):
    import pytest

    from app.core.errors import AppError
    from app.services.identity.social import FacebookVerifier

    monkeypatch.setattr(settings, "facebook_app_id", "")
    with pytest.raises(AppError) as ei:
        await FacebookVerifier().verify("t" * 20)
    assert ei.value.status_code == 503


def _limited_token(key, **claims):
    import time

    import jwt as pyjwt

    now = int(time.time())
    base = {
        "iss": "https://www.facebook.com",
        "aud": "APP1",
        "sub": "fb-ios-1",
        "iat": now,
        "exp": now + 600,
        "name": "Minh Quân",
        "email": "mq@example.com",
        "picture": "https://pic",
        "nonce": "n" * 32,
    }
    base.update(claims)
    return pyjwt.encode(base, key, algorithm="RS256", headers={"kid": "k1"})


async def test_facebook_limited_login_ios(monkeypatch):
    """iOS Limited Login: OIDC JWT verified against Facebook's JWKS, nonce required, the email
    is kept unverified (never used to merge accounts)."""
    import pytest
    from cryptography.hazmat.primitives.asymmetric import rsa

    from app.core.errors import AppError
    from app.services.identity.social import FacebookVerifier

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    class _Key:
        def __init__(self, k):
            self.key = k

    monkeypatch.setattr(settings, "facebook_app_id", "APP1")
    monkeypatch.setattr(settings, "facebook_app_secret", "")  # not needed for Limited Login
    monkeypatch.setattr(
        FacebookVerifier._jwks, "get_signing_key_from_jwt", lambda t: _Key(key.public_key())
    )
    v = FacebookVerifier()
    p = await v.verify(_limited_token(key), "n" * 32)
    assert (p.provider, p.uid, p.name, p.email, p.email_verified) == (
        "facebook",
        "fb-ios-1",
        "Minh Quân",
        "mq@example.com",
        False,
    )
    import hashlib

    hashed = hashlib.sha256(b"raw-nonce-value-123").hexdigest()
    p = await v.verify(_limited_token(key, nonce=hashed), "raw-nonce-value-123")
    assert p.uid == "fb-ios-1"
    for tok, nonce in [
        (_limited_token(key), None),  # nonce is mandatory
        (_limited_token(key), "other-nonce"),
        (_limited_token(key, aud="OTHER_APP"), "n" * 32),
        (_limited_token(key, iss="https://evil.example"), "n" * 32),
        (_limited_token(key, exp=1), "n" * 32),
    ]:
        with pytest.raises(AppError) as ei:
            await v.verify(tok, nonce)
        assert ei.value.code == "SOCIAL_TOKEN_INVALID"
