"""F04 UC-04-06/07 (read side) — audit log list, detail, verify."""

import uuid
from datetime import timedelta
from urllib.parse import quote

from sqlalchemy import text

from app.core.db import utcnow
from app.models import User
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, create_club


async def _club_with_history(client, sms, sessionmaker, extra: int = 0):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    tq = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    tv = await onboarded(client, sms, "+84903333333", "Hải Nam")
    club = await create_club(client, cn["h"])  # seq 1 club.create, seq 2 invite.create
    await add_to_club(sessionmaker, club["id"], tq["user"]["id"], role="treasurer")
    await add_to_club(sessionmaker, club["id"], tv["user"]["id"])
    if extra:
        async with sessionmaker() as s:
            ids = []
            for i in range(extra):
                u = User(phone_e164=f"+8491200{i:04d}")
                s.add(u)
                await s.flush()
                ids.append(u.id)
            await s.commit()
        for uid in ids:
            await add_to_club(sessionmaker, club["id"], uid)
    return cn, tq, tv, club


async def test_list_pagination_filters_and_permissions(client, sms, sessionmaker):
    cn, tq, tv, club = await _club_with_history(client, sms, sessionmaker, extra=21)
    url = f"{API}/clubs/{club['id']}/audit-logs"
    assert (await client.get(url, headers=tv["h"])).json()["code"] == "PERMISSION_DENIED"
    p1 = (await client.get(url, headers=tq["h"])).json()
    assert len(p1["items"]) == 20 and p1["next_cursor"]
    seqs = [i["seq"] for i in p1["items"]]
    assert seqs == sorted(seqs, reverse=True) and seqs[0] == 25  # newest first
    assert p1["items"][0]["code"] == "#AUD-25" and p1["items"][0]["category"] == "members"
    p2 = (await client.get(f"{url}?cursor={p1['next_cursor']}", headers=tq["h"])).json()
    assert [i["seq"] for i in p2["items"]] == [5, 4, 3, 2, 1] and p2["next_cursor"] is None
    mine = (await client.get(f"{url}?actor_id={cn['user']['id']}", headers=tq["h"])).json()
    assert {i["action"] for i in mine["items"]} == {"club.create", "invite.create"}
    roles = (await client.get(f"{url}?category=roles", headers=tq["h"])).json()
    assert roles["items"] == []
    # BR-04-22: free plan only sees the last 30 days
    old = quote((utcnow() - timedelta(days=60)).isoformat())
    r = await client.get(f"{url}?from={old}", headers=tq["h"])
    assert r.status_code == 402 and r.json()["code"] == "PLAN_FEATURE_REQUIRED"
    frm = quote((utcnow() - timedelta(days=10)).isoformat())
    to = quote((utcnow() + timedelta(days=100)).isoformat())
    r = await client.get(f"{url}?from={frm}&to={to}", headers=tq["h"])
    assert r.status_code == 422 and r.json()["code"] == "RANGE_TOO_LARGE"


async def test_detail_and_neighbours(client, sms, sessionmaker):
    cn, tq, tv, club = await _club_with_history(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/audit-logs"
    items = (await client.get(url, headers=cn["h"])).json()["items"]
    mid = next(i for i in items if i["seq"] == 2)
    d = (await client.get(f"{url}/{mid['id']}", headers=tq["h"])).json()
    assert d["previous"]["seq"] == 1 and d["next"]["seq"] == 3
    assert len(d["hash"]) == 64 and d["hash_short"] == f"{d['hash'][:4]}…{d['hash'][-4:]}"
    h1 = next(i for i in items if i["seq"] == 1)["hash_short"]
    assert d["prev_hash"][:4] == h1[:4] and d["prev_hash"][-4:] == h1[-4:]
    assert d["ip_masked"] == "127.0.xx.xx" and d["actor_name"] == "Hoàng"
    other = await create_club(client, cn["h"], name="CLB Khác")
    r = await client.get(f"{API}/clubs/{other['id']}/audit-logs/{mid['id']}", headers=cn["h"])
    assert r.status_code == 404 and r.json()["code"] == "AUDIT_NOT_FOUND"
    r = await client.get(f"{url}/{uuid.uuid4()}", headers=cn["h"])
    assert r.status_code == 404


async def test_verify_chain_and_detect_tampering(client, sms, sessionmaker):
    cn, tq, tv, club = await _club_with_history(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/audit-logs/verify"
    r = await client.post(url, headers=tq["h"], json={})
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"  # TQ cannot verify
    r = await client.post(url, headers=cn["h"], json={})
    assert r.json() == {"valid": True, "checked": 4, "broken_at_seq": None, "checkpoint_date": None}
    assert (await client.post(url, headers=cn["h"], json={"to_seq": 2})).json()["checked"] == 2
    async with sessionmaker() as s:
        await s.execute(text("ALTER TABLE audit_logs DISABLE TRIGGER trg_audit_immutable"))
        await s.execute(
            text("UPDATE audit_logs SET action = 'member.hacked' WHERE club_id = :c AND seq = 3"),
            {"c": uuid.UUID(club["id"])},
        )
        await s.execute(text("ALTER TABLE audit_logs ENABLE TRIGGER trg_audit_immutable"))
        await s.commit()
    r = await client.post(url, headers=cn["h"], json={})
    assert r.json()["valid"] is False and r.json()["broken_at_seq"] == 3
