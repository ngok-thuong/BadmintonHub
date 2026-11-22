"""Sessions, devices, logout (F01 UC-01-06; BR-01-22…27)."""

import uuid

from sqlalchemy import select

from app.core.config import settings
from app.models import AuthSession, Device, OutboxEvent
from tests.conftest import phone_login

A = "/api/v1/auth"
ME = "/api/v1/me"


def dev(platform="android", push=None, inst=None):
    return {
        "installation_id": str(inst or uuid.uuid4()),
        "platform": platform,
        "app_version": "1.0.0",
        "push_token": push,
        "timezone": "Asia/Ho_Chi_Minh",
        "locale": "vi",
    }


async def test_login_binds_device_and_lists_sessions(client, sms):
    j = await phone_login(client, sms, device=dev("ios", "push-1"))
    rows = (await client.get(f"{ME}/auth-sessions", headers=j["h"])).json()
    assert len(rows) == 1 and rows[0]["current"] is True and rows[0]["platform"] == "ios"


async def test_logout_all_revokes_live_access_tokens_and_push(client, sms, sessionmaker):
    ios = await phone_login(client, sms, device=dev("ios", "push-ios"))
    android = await phone_login(client, sms, device=dev("android", "push-and"))
    r = await client.post(f"{A}/logout-all", headers=ios["h"])
    assert r.status_code == 204
    me = await client.get(f"{A}/me", headers=android["h"])
    assert me.status_code == 401 and me.json()["code"] == "SESSION_REVOKED"
    async with sessionmaker() as s:
        assert all(d.push_token is None for d in (await s.scalars(select(Device))).all())


async def test_logout_clears_push_of_this_device_only(client, sms, sessionmaker):
    a = await phone_login(client, sms, device=dev("ios", "push-a"))
    await phone_login(client, sms, device=dev("android", "push-b"))
    assert (await client.post(f"{A}/logout", headers=a["h"])).status_code == 204
    async with sessionmaker() as s:
        tokens = {d.platform: d.push_token for d in (await s.scalars(select(Device))).all()}
    assert tokens == {"ios": None, "android": "push-b"}


async def test_revoke_single_session(client, sms):
    a = await phone_login(client, sms, device=dev("ios"))
    b = await phone_login(client, sms, device=dev("android"))
    sessions = (await client.get(f"{ME}/auth-sessions", headers=a["h"])).json()
    other = next(s for s in sessions if not s["current"])
    r = await client.delete(f"{ME}/auth-sessions/{other['id']}", headers=a["h"])
    assert r.status_code == 204
    assert (await client.get(f"{A}/me", headers=b["h"])).status_code == 401
    assert (
        await client.delete(f"{ME}/auth-sessions/{uuid.uuid4()}", headers=a["h"])
    ).status_code == 404


async def test_session_cap_revokes_oldest(client, sms, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "max_sessions_per_user", 3)
    first = await phone_login(client, sms)
    for _ in range(3):
        await phone_login(client, sms)
    assert (await client.get(f"{A}/me", headers=first["h"])).status_code == 401
    async with sessionmaker() as s:
        live = [x for x in (await s.scalars(select(AuthSession))).all() if x.revoked_at is None]
    assert len(live) == 3


async def test_relogin_same_installation_replaces_session(client, sms, sessionmaker):
    inst = uuid.uuid4()
    a = await phone_login(client, sms, device=dev(inst=inst))
    await phone_login(client, sms, device=dev(inst=inst))
    assert (await client.get(f"{A}/me", headers=a["h"])).status_code == 401


async def test_push_token_moves_to_new_user_on_shared_phone(client, sms, sessionmaker):
    inst = uuid.uuid4()
    await phone_login(client, sms, "+84901111111", device=dev(inst=inst, push="shared"))
    b = await phone_login(client, sms, "+84902222222", device=dev(inst=inst, push="shared"))
    async with sessionmaker() as s:
        d = (await s.scalars(select(Device))).one()
    assert str(d.user_id) == b["user"]["id"] and d.push_token == "shared"


async def test_put_device_upserts_and_moves_token(client, sms, sessionmaker):
    a = await phone_login(client, sms, "+84901111111")
    b = await phone_login(client, sms, "+84902222222")
    inst_a, inst_b = uuid.uuid4(), uuid.uuid4()
    body = {"platform": "android", "push_token": "tok-x", "app_version": "1.2.0"}
    r = await client.put(f"{ME}/devices/{inst_a}", headers=a["h"], json=body)
    assert r.status_code == 200 and r.json()["has_push_token"] is True
    await client.put(f"{ME}/devices/{inst_b}", headers=b["h"], json=body)
    async with sessionmaker() as s:
        by_inst = {d.installation_id: d.push_token for d in (await s.scalars(select(Device))).all()}
    assert by_inst == {inst_a: None, inst_b: "tok-x"}  # one push token -> one user


async def test_new_device_login_emits_security_event(client, sms, sessionmaker):
    await phone_login(client, sms, device=dev("ios"))
    await phone_login(client, sms, device=dev("android"))
    async with sessionmaker() as s:
        types = [e.event_type for e in (await s.scalars(select(OutboxEvent))).all()]
    assert types.count("auth.new_device_login") == 1  # BR-01-27, not for the very first device
    assert "user.registered" in types and types.count("user.logged_in") == 2


async def test_trace_id_on_errors(client):
    r = await client.get(f"{A}/me")
    assert r.status_code == 401
    assert r.json()["trace"] == f"SC-401-{r.headers['x-trace-id']}"
