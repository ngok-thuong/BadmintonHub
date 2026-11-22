"""Identities (UC-01-07), step-up (UC-04-05, OTP method), account deletion (F02 UC-02-08)."""

from datetime import timedelta

from sqlalchemy import select, update

from app.core.db import utcnow
from app.models import PlayerProfile, User
from app.workers.jobs.accounts import purge_deleted_accounts
from tests.conftest import phone_login

A = "/api/v1/auth"
ME = "/api/v1/me"


async def step_up(client, sms, h, purpose):
    r = await client.post(f"{ME}/step-up", headers=h, json={"purpose": purpose})
    assert r.status_code == 201, r.text
    j = r.json()
    assert j["methods"] == ["otp"] and j["masked_phone"].startswith("+84")
    c = await client.post(
        f"{ME}/step-up/{j['challenge_id']}:complete", headers=h, json={"otp": sms.last_code}
    )
    assert c.status_code == 200, c.text
    return c.json()["step_up_token"]


async def test_identities_list_and_last_identity_guard(client, sms):
    j = await phone_login(client, sms)
    ids = (await client.get(f"{ME}/identities", headers=j["h"])).json()
    assert [i["provider"] for i in ids] == ["phone"] and ids[0]["display"] == "+84 901 ••• 567"
    tok = await step_up(client, sms, j["h"], "identity.unlink")
    r = await client.delete(
        f"{ME}/identities/{ids[0]['id']}", headers={**j["h"], "X-Step-Up-Token": tok}
    )
    assert r.status_code == 409 and r.json()["code"] == "LAST_IDENTITY"


async def test_unlink_requires_step_up_and_token_is_single_use(client, sms, verifiers):
    j = await phone_login(client, sms)
    verifiers["google"].add("tok-google-123", uid="g-9", email="x@gmail.com", email_verified=True)
    r = await client.post(
        f"{ME}/identities", headers=j["h"], json={"provider": "google", "token": "tok-google-123"}
    )
    assert r.status_code == 201 and {i["provider"] for i in r.json()} == {"phone", "google"}
    google = next(i for i in r.json() if i["provider"] == "google")
    no = await client.delete(f"{ME}/identities/{google['id']}", headers=j["h"])
    assert no.status_code == 403 and no.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, j["h"], "account.delete")  # wrong purpose
    wrong = await client.delete(
        f"{ME}/identities/{google['id']}", headers={**j["h"], "X-Step-Up-Token": tok}
    )
    assert wrong.status_code == 403
    tok = await step_up(client, sms, j["h"], "identity.unlink")
    ok = await client.delete(
        f"{ME}/identities/{google['id']}", headers={**j["h"], "X-Step-Up-Token": tok}
    )
    assert ok.status_code == 200 and [i["provider"] for i in ok.json()] == ["phone"]


async def test_link_google_owned_by_someone_else(client, sms, verifiers):
    verifiers["google"].add("tok-google-123", uid="g-1", email="a@gmail.com", email_verified=True)
    await client.post(f"{A}/social", json={"provider": "google", "token": "tok-google-123"})
    j = await phone_login(client, sms)
    r = await client.post(
        f"{ME}/identities", headers=j["h"], json={"provider": "google", "token": "tok-google-123"}
    )
    assert r.status_code == 409 and r.json()["code"] == "IDENTITY_IN_USE"


async def test_link_phone_to_social_account(client, sms, verifiers):
    verifiers["apple"].add(
        "tok-apple-1234", uid="a-1", email="z@privaterelay.appleid.com", email_verified=True
    )
    s = (
        await client.post(
            f"{A}/social",
            json={"provider": "apple", "token": "tok-apple-1234", "full_name": "Bích Phương"},
        )
    ).json()
    assert s["user"]["full_name"] == "Bích Phương"
    h = {"Authorization": f"Bearer {s['access_token']}"}
    r = await client.post(
        f"{A}/otp/request", headers=h, json={"phone_e164": "0912345386", "purpose": "link_phone"}
    )
    assert r.status_code == 200
    link = await client.post(
        f"{ME}/identities",
        headers=h,
        json={"provider": "phone", "challenge_id": r.json()["challenge_id"], "code": sms.last_code},
    )
    assert link.status_code == 201 and {i["provider"] for i in link.json()} == {"apple", "phone"}
    # Now the same phone logs into that account.
    again = await phone_login(client, sms, "+84912345386")
    assert again["user"]["id"] == s["user"]["id"]


async def test_link_phone_requires_auth(client):
    r = await client.post(
        f"{A}/otp/request", json={"phone_e164": "0912345386", "purpose": "link_phone"}
    )
    assert r.status_code == 401


async def test_delete_account_flow(client, sms, sessionmaker):
    j = await phone_login(client, sms)
    await client.put(
        f"{ME}/onboarding/profile",
        headers=j["h"],
        json={"full_name": "Tuấn Kiệt", "self_assessed_rating": 1350},
    )
    chk = (await client.get(f"{ME}/deletion-check", headers=j["h"])).json()
    assert chk["can_delete"] is True and chk["requires_step_up"] is True
    bad = await client.request("DELETE", ME, headers=j["h"], json={"confirm": "xoa"})
    assert bad.status_code == 422 and bad.json()["code"] == "CONFIRMATION_MISMATCH"
    no = await client.request("DELETE", ME, headers=j["h"], json={"confirm": "xoá"})
    assert no.status_code == 403 and no.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, j["h"], "account.delete")
    ok = await client.request(
        "DELETE", ME, headers={**j["h"], "X-Step-Up-Token": tok}, json={"confirm": "xoá"}
    )
    assert ok.status_code == 202
    assert (await client.get(ME, headers=j["h"])).status_code == 401  # sessions revoked
    # A3: same phone -> brand-new account.
    again = await phone_login(client, sms)
    assert again["is_new_user"] is True and again["user"]["id"] != j["user"]["id"]

    # 72 h later the job anonymises the old row.
    async with sessionmaker() as s:
        await s.execute(
            update(User)
            .where(User.id == j["user"]["id"])
            .values(deletion_requested_at=utcnow() - timedelta(hours=73))
        )
        await s.commit()
    assert await purge_deleted_accounts(sessionmaker) == 1
    async with sessionmaker() as s:
        old = await s.get(User, j["user"]["id"])
        assert old.anonymized_at is not None and old.full_name == "Người chơi đã xoá"
        p = await s.get(PlayerProfile, old.id)
        assert p.full_name == "Người chơi đã xoá"
        assert len((await s.scalars(select(User))).all()) == 2
    assert await purge_deleted_accounts(sessionmaker) == 0  # idempotent
