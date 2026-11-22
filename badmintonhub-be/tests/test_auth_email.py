import jwt
from sqlalchemy import select

from app.core.config import settings
from app.models import AuthSession

P = "/api/v1/auth"
CREDS = {"email": "Kiet@Example.com", "password": "s3cret-pass", "full_name": "Kiệt Nguyễn"}


async def register(client, **over):
    return await client.post(f"{P}/register", json={**CREDS, **over})


def bearer(res):
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


async def test_register_returns_tokens_and_normalises_email(client):
    r = await register(client)
    assert r.status_code == 201
    j = r.json()
    assert j["is_new_user"] is True
    assert j["user"]["email"] == "kiet@example.com"
    assert j["user"]["has_password"] is True
    assert (
        j["token_type"] == "bearer" and j["expires_in"] == settings.access_token_expire_minutes * 60
    )
    claims = jwt.decode(j["access_token"], settings.jwt_secret, algorithms=["HS256"])
    assert claims["sub"] == j["user"]["id"] and claims["typ"] == "access"
    assert "password_hash" not in str(j) and "s3cret" not in str(j)


async def test_register_duplicate_email_conflict(client):
    await register(client)
    r = await register(client, email="kiet@example.com")
    assert r.status_code == 409 and r.json()["code"] == "EMAIL_TAKEN"


async def test_register_validation_envelope(client):
    r = await register(client, password="short")
    assert r.status_code == 422
    assert r.json()["code"] == "VALIDATION_ERROR" and r.json()["details"]["fields"]


async def test_password_is_hashed_with_argon2(client, sessionmaker):
    await register(client)
    from app.models import User

    async with sessionmaker() as s:
        u = (await s.scalars(select(User))).one()
    assert u.password_hash.startswith("$argon2id$") and "s3cret" not in u.password_hash


async def test_login_ok_and_wrong_password_and_unknown_user(client):
    await register(client)
    ok = await client.post(
        f"{P}/login", json={"email": "kiet@example.com", "password": "s3cret-pass"}
    )
    assert ok.status_code == 200 and ok.json()["is_new_user"] is False
    bad = await client.post(
        f"{P}/login", json={"email": "kiet@example.com", "password": "nope-nope"}
    )
    ghost = await client.post(
        f"{P}/login", json={"email": "no@example.com", "password": "nope-nope"}
    )
    assert bad.status_code == ghost.status_code == 401
    assert bad.json()["code"] == ghost.json()["code"] == "INVALID_CREDENTIALS"


async def test_me_requires_and_accepts_token(client):
    assert (await client.get(f"{P}/me")).status_code == 401
    assert (await client.get(f"{P}/me", headers={"Authorization": "Bearer junk"})).json()[
        "code"
    ] == "TOKEN_INVALID"
    r = await register(client)
    me = await client.get(f"{P}/me", headers=bearer(r))
    assert me.status_code == 200 and me.json()["email"] == "kiet@example.com"


async def test_expired_access_token_rejected(client):
    r = await register(client)
    claims = jwt.decode(r.json()["access_token"], settings.jwt_secret, algorithms=["HS256"])
    claims["exp"] = 1
    old = jwt.encode(claims, settings.jwt_secret, algorithm="HS256")
    me = await client.get(f"{P}/me", headers={"Authorization": f"Bearer {old}"})
    assert me.status_code == 401 and me.json()["code"] == "TOKEN_EXPIRED"


async def test_refresh_rotates_and_old_token_reuse_revokes_session(client, redis):
    r1 = (await register(client)).json()
    r2 = await client.post(f"{P}/refresh", json={"refresh_token": r1["refresh_token"]})
    assert r2.status_code == 200
    j2 = r2.json()
    assert j2["refresh_token"] != r1["refresh_token"]
    h2 = {"Authorization": f"Bearer {j2['access_token']}"}
    assert (await client.get(f"{P}/me", headers=h2)).status_code == 200

    # BR-01-23: replay inside the grace window gets the same successor (concurrent refresh).
    grace = await client.post(f"{P}/refresh", json={"refresh_token": r1["refresh_token"]})
    assert grace.status_code == 200 and grace.json()["refresh_token"] == j2["refresh_token"]

    # After the grace window, replaying the rotated token = theft signal -> session revoked.
    await redis.flushall()
    reuse = await client.post(f"{P}/refresh", json={"refresh_token": r1["refresh_token"]})
    assert reuse.status_code == 401 and reuse.json()["code"] == "REFRESH_TOKEN_REUSED"
    again = await client.post(f"{P}/refresh", json={"refresh_token": j2["refresh_token"]})
    assert again.status_code == 401
    assert (await client.get(f"{P}/me", headers=h2)).status_code == 401


async def test_refresh_unknown_and_expired(client, sessionmaker):
    assert (await client.post(f"{P}/refresh", json={"refresh_token": "x" * 40})).status_code == 401
    r = (await register(client)).json()
    from datetime import UTC, datetime, timedelta

    async with sessionmaker() as s:
        sess = (await s.scalars(select(AuthSession))).one()
        sess.expires_at = datetime.now(UTC) - timedelta(seconds=1)
        await s.commit()
    e = await client.post(f"{P}/refresh", json={"refresh_token": r["refresh_token"]})
    assert e.status_code == 401 and e.json()["code"] == "REFRESH_TOKEN_INVALID"


async def test_logout_revokes_session(client):
    r = await register(client)
    h = bearer(r)
    assert (await client.post(f"{P}/logout", headers=h)).status_code == 204
    assert (await client.get(f"{P}/me", headers=h)).status_code == 401
    rf = await client.post(f"{P}/refresh", json={"refresh_token": r.json()["refresh_token"]})
    assert rf.status_code == 401


async def test_logout_all_revokes_every_device(client):
    await register(client)
    a = await client.post(
        f"{P}/login", json={"email": "kiet@example.com", "password": "s3cret-pass"}
    )
    b = await client.post(
        f"{P}/login", json={"email": "kiet@example.com", "password": "s3cret-pass"}
    )
    assert (await client.post(f"{P}/logout-all", headers=bearer(a))).status_code == 204
    assert (await client.get(f"{P}/me", headers=bearer(b))).status_code == 401


async def test_missing_jwt_secret_fails_clearly(client, monkeypatch):
    monkeypatch.setattr(settings, "jwt_secret", "")
    r = await register(client)
    assert r.status_code == 500 and r.json()["code"] == "SERVER_MISCONFIGURED"
