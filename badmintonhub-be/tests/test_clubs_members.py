"""F03 UC-03-08, 09 — member directory, stats, leave and remove / ban."""

import uuid

from sqlalchemy import select, update

from app.models import AuditLog, ClubMember, PlayerProfile, User, UserSettings
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, create_club, member_id, set_standing, step_up


async def _club(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng", rating=1500)
    tq = await onboarded(client, sms, "+84902222222", "Lan Ngọc", rating=1350)
    tv = await onboarded(client, sms, "+84903333333", "Hải Nam", rating=1200)
    qa = await onboarded(client, sms, "+84904444444", "Lê Quốc Anh", rating=1000)
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], tq["user"]["id"], role="treasurer")
    await add_to_club(sessionmaker, club["id"], tv["user"]["id"])
    await add_to_club(sessionmaker, club["id"], qa["user"]["id"])
    await set_standing(sessionmaker, club["id"], qa["user"]["id"], "restricted")
    return cn, tq, tv, qa, club


async def test_directory_sort_filters_search_and_privacy(client, sms, sessionmaker):
    cn, tq, tv, qa, club = await _club(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/members"
    async with sessionmaker() as s:
        await s.execute(
            update(UserSettings)
            .where(UserSettings.user_id == uuid.UUID(tq["user"]["id"]))
            .values(phone_visible_to_club=True)
        )
        await s.commit()
    r = await client.get(url, headers=tv["h"])
    assert r.status_code == 200
    items = r.json()["items"]
    assert [i["role"] for i in items] == ["chairman", "treasurer", "member", "member"]
    assert [i["display_name"] for i in items[2:]] == ["Nam", "Anh"]  # Elo desc inside role
    by_name = {i["display_name"]: i for i in items}
    assert by_name["Anh"]["restricted"] is True and "debt" not in by_name["Anh"]
    assert by_name["Ngọc"]["phone_e164"] == "+84902222222"  # opted in
    assert by_name["Hoàng"]["phone_e164"] is None
    assert by_name["Nam"]["is_me"] and by_name["Nam"]["phone_e164"] == "+84903333333"
    admins = (await client.get(f"{url}?filter=admins", headers=tv["h"])).json()["items"]
    assert {i["role"] for i in admins} == {"chairman", "treasurer"}
    r = await client.get(f"{url}?filter=debt", headers=tv["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    debt = (await client.get(f"{url}?filter=debt", headers=tq["h"])).json()["items"]
    assert [i["display_name"] for i in debt] == ["Anh"]
    found = (await client.get(f"{url}?q=quoc anh", headers=tv["h"])).json()["items"]
    assert [i["full_name"] for i in found] == ["Lê Quốc Anh"]  # UC-03-08 AC3 (no accents)
    r = await client.get(f"{url}?filter=pending", headers=tv["h"])
    assert r.status_code == 403
    outsider = await onboarded(client, sms, "+84905555555")
    r = await client.get(url, headers=outsider["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"


async def test_directory_cursor_pagination(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111")
    club = await create_club(client, cn["h"])
    async with sessionmaker() as s:
        ids = []
        for i in range(24):
            u = User(phone_e164=f"+8491100{i:04d}")
            s.add(u)
            await s.flush()
            s.add(PlayerProfile(user_id=u.id, display_name=f"TV {i:02d}", full_name=f"TV {i}"))
            ids.append(u.id)
        await s.commit()
    for uid in ids:
        await add_to_club(sessionmaker, club["id"], uid)
    seen: list[str] = []
    cursor = None
    pages = 0
    while True:
        q = f"?limit=10&cursor={cursor}" if cursor else "?limit=10"
        j = (await client.get(f"{API}/clubs/{club['id']}/members{q}", headers=cn["h"])).json()
        seen += [i["user_id"] for i in j["items"]]
        pages += 1
        cursor = j["next_cursor"]
        if not cursor:
            break
    assert pages == 3 and len(seen) == 25 == len(set(seen))
    r = await client.get(f"{API}/clubs/{club['id']}/members?cursor=bad!", headers=cn["h"])
    assert r.status_code == 422 and r.json()["code"] == "CURSOR_INVALID"


async def test_stats(client, sms, sessionmaker):
    cn, tq, tv, _, club = await _club(client, sms, sessionmaker)
    s = (await client.get(f"{API}/clubs/{club['id']}/members/stats", headers=tv["h"])).json()
    assert s["total"] == 4 and s["restricted"] == 1
    assert s["by_role"] == {"chairman": 1, "treasurer": 1, "pro_committee": 0, "member": 2}
    assert s["pending_join_requests"] is None
    s = (await client.get(f"{API}/clubs/{club['id']}/members/stats", headers=tq["h"])).json()
    assert s["pending_join_requests"] == 0 and s["member_limit"]["exceeded"] is False


async def test_leave(client, sms, sessionmaker):
    cn, _, tv, _, club = await _club(client, sms, sessionmaker)
    url = f"{API}/clubs/{club['id']}/members/me"
    r = await client.delete(url, headers=cn["h"])
    assert r.status_code == 409 and r.json()["code"] == "CHAIRMAN_MUST_TRANSFER"
    assert (await client.delete(url, headers=tv["h"])).status_code == 204
    r = await client.delete(url, headers=tv["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    async with sessionmaker() as s:
        m = await s.scalar(
            select(ClubMember).where(ClubMember.user_id == uuid.UUID(tv["user"]["id"]))
        )
        assert m.status == "left" and m.left_at is not None
        row = await s.scalar(select(AuditLog).where(AuditLog.action == "member.leave"))
        assert row is not None and row.target_id == m.id
    r = await client.get(f"{API}/clubs/{club['id']}", headers=tv["h"])
    assert r.status_code == 403
    # leaving does not block coming back (no cooldown)
    r = await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=tv["h"], json={})
    assert r.status_code == 201


async def test_remove_and_ban_with_step_up(client, sms, sessionmaker):
    cn, tq, tv, qa, club = await _club(client, sms, sessionmaker)
    cid = club["id"]
    tv_mid = await member_id(sessionmaker, cid, tv["user"]["id"])
    cn_mid = await member_id(sessionmaker, cid, cn["user"]["id"])
    body = {"reason": "Vi phạm nội quy", "ban": True}
    r = await client.post(f"{API}/clubs/{cid}/members/{tv_mid}:remove", headers=tq["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(f"{API}/clubs/{cid}/members/{tv_mid}:remove", headers=cn["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    assert r.json()["details"]["purpose"] == "members.remove"
    tok = await step_up(client, sms, cn["h"], "members.remove")
    h = {**cn["h"], "X-Step-Up-Token": tok}
    r = await client.post(f"{API}/clubs/{cid}/members/{cn_mid}:remove", headers=h, json=body)
    assert r.status_code == 409 and r.json()["code"] == "CANNOT_REMOVE_CHAIRMAN"
    r = await client.post(f"{API}/clubs/{cid}/members/{tv_mid}:remove", headers=h, json=body)
    assert r.status_code == 204, r.text
    async with sessionmaker() as s:
        assert (await s.get(ClubMember, tv_mid)).status == "banned"
        row = await s.scalar(select(AuditLog).where(AuditLog.action == "member.ban"))
        assert row is not None and row.auth_method == "otp" and row.step_up_id is not None
    # UC-03-09 AC3: a banned member cannot come back
    r = await client.post(f"{API}/clubs/{cid}/join-requests", headers=tv["h"], json={})
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_BANNED"
    # token is single use
    qa_mid = await member_id(sessionmaker, cid, qa["user"]["id"])
    r = await client.post(
        f"{API}/clubs/{cid}/members/{qa_mid}:remove", headers=h, json={"reason": "x"}
    )
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
