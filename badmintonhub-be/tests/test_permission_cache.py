"""Redis cache of PermissionService.context (app/core/permission_cache.py): every mutation that
changes a member context must be visible to the very next request, Redis trouble falls back to
the DB, and a session never reads or publishes its own uncommitted state."""

import asyncio
import uuid
from datetime import date

import pytest
from sqlalchemy import select, text, update

from app.core import permission_cache as pc
from app.core.config import settings
from app.models import ClubFinancePolicy, ClubMember, ClubMemberRole
from app.services.fund.charges import StandingService
from app.services.fund.ledger import LedgerService
from app.services.rbac.permissions import PermissionService
from tests.conftest import add_to_club, onboarded
from tests.fund_helpers import add_charge, fund_of
from tests.test_clubs_helpers import API, create_club, member_id, set_standing, step_up


def U(x) -> uuid.UUID:
    return uuid.UUID(str(x))


async def _club(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    hn = await onboarded(client, sms, "+84903333333", "Hải Nam")
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], hn["user"]["id"])
    return cn, hn, club


async def _me(client, club, who):
    return await client.get(f"{API}/clubs/{club['id']}/permissions/me", headers=who["h"])


async def _cached(redis, club, who) -> bool:
    return await redis.get(pc.entry_key(club["id"], who["user"]["id"])) is not None


async def _warm(client, redis, club, who) -> dict:
    r = await _me(client, club, who)
    assert await _cached(redis, club, who)
    return r.json()


async def test_second_read_is_served_from_redis(client, sms, sessionmaker, redis):
    _, hn, club = await _club(client, sms, sessionmaker)
    assert (await _warm(client, redis, club, hn))["role"] == "member"
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    async with sessionmaker() as s:  # raw SQL: invisible to the listeners on purpose
        await s.execute(
            text("UPDATE club_member_roles SET role = 'treasurer' WHERE club_member_id = :m"),
            {"m": mid},
        )
        await s.commit()
    assert (await _me(client, club, hn)).json()["role"] == "member"  # cache hit
    async with sessionmaker() as s:  # the explicit hint for raw SQL
        pc.invalidate_member(s.sync_session, U(club["id"]), U(hn["user"]["id"]))
        await s.commit()
    assert (await _me(client, club, hn)).json()["role"] == "treasurer"


async def test_grant_and_revoke_visible_on_next_request(client, sms, sessionmaker, redis):
    cn, hn, club = await _club(client, sms, sessionmaker)
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    url = f"{API}/clubs/{club['id']}/members/{mid}/access"
    assert "members.approve" not in (await _warm(client, redis, club, hn))["permissions"]
    tok = await step_up(client, sms, cn["h"], "roles.assign")
    h = {**cn["h"], "If-Match": "1", "X-Step-Up-Token": tok}
    r = await client.put(url, headers=h, json={"role": "treasurer", "reason": "Thủ quỹ mới"})
    assert r.status_code == 200, r.text
    me = await _warm(client, redis, club, hn)
    assert me["role"] == "treasurer" and "members.approve" in me["permissions"]
    # revoke: the cached grant must not survive, not even for one request
    tok = await step_up(client, sms, cn["h"], "roles.assign")
    h = {**cn["h"], "If-Match": "2", "X-Step-Up-Token": tok}
    r = await client.put(url, headers=h, json={"role": "member"})
    assert r.status_code == 200, r.text
    me = (await _me(client, club, hn)).json()
    assert me["role"] == "member" and "members.approve" not in me["permissions"]
    r = await client.get(f"{API}/clubs/{club['id']}/join-requests", headers=hn["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"


async def test_join_approval_turns_cached_outsider_into_member(client, sms, sessionmaker, redis):
    cn, _, club = await _club(client, sms, sessionmaker)
    out = await onboarded(client, sms, "+84905555555", "Bích Phương")
    r = await _me(client, club, out)
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    assert await _cached(redis, club, out)  # non-members are cached too
    r = await client.post(f"{API}/clubs/{club['id']}/join-requests", headers=out["h"], json={})
    assert r.status_code in (200, 201), r.text
    rid = r.json()["request"]["id"]
    r = await client.post(f"{API}/clubs/{club['id']}/join-requests/{rid}:approve", headers=cn["h"])
    assert r.status_code == 200, r.text
    r = await _me(client, club, out)
    assert r.status_code == 200 and r.json()["role"] == "member"


async def test_leave_is_visible_on_next_request(client, sms, sessionmaker, redis):
    _, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    r = await client.delete(f"{API}/clubs/{club['id']}/members/me", headers=hn["h"])
    assert r.status_code == 204, r.text
    r = await _me(client, club, hn)
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"


@pytest.mark.parametrize("ban", [False, True])
async def test_remove_and_ban_visible_on_next_request(client, sms, sessionmaker, redis, ban):
    cn, hn, club = await _club(client, sms, sessionmaker)
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    await _warm(client, redis, club, hn)
    tok = await step_up(client, sms, cn["h"], "members.remove")
    r = await client.post(
        f"{API}/clubs/{club['id']}/members/{mid}:remove",
        headers={**cn["h"], "X-Step-Up-Token": tok},
        json={"reason": "Vi phạm nội quy", "ban": ban},
    )
    assert r.status_code == 204, r.text
    r = await _me(client, club, hn)
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    async with sessionmaker() as s:
        st = await s.scalar(select(ClubMember.status).where(ClubMember.id == mid))
    assert st == ("banned" if ban else "removed")


async def test_standing_change_via_orm_helper(client, sms, sessionmaker, redis):
    _, hn, club = await _club(client, sms, sessionmaker)
    assert "session.register" in (await _warm(client, redis, club, hn))["permissions"]
    await set_standing(sessionmaker, club["id"], hn["user"]["id"], "restricted")
    me = (await _me(client, club, hn)).json()
    assert me["standing"] == "restricted" and "session.register" not in me["permissions"]
    await set_standing(sessionmaker, club["id"], hn["user"]["id"], "good")
    assert "session.register" in (await _me(client, club, hn)).json()["permissions"]


async def test_standing_change_via_debt_evaluation(client, sms, sessionmaker, redis):
    """The real F08 path: an overdue debt above restrict_debt_over restricts the member."""
    _, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    fid = await fund_of(sessionmaker, club["id"])
    await add_charge(sessionmaker, fid, hn["user"]["id"], 500_000, due=date(2026, 8, 1))
    async with sessionmaker() as s:
        f = await LedgerService(s).fund(fid, lock=True)
        assert await StandingService(s).evaluate(f, U(hn["user"]["id"])) == "restricted"
        await s.commit()
    me = (await _me(client, club, hn)).json()
    assert me["standing"] == "restricted" and "session.register" not in me["permissions"]


async def _tokens(redis, club, who) -> list:
    return await redis.mget(pc.token_keys(club["id"], who["user"]["id"]))


async def test_finance_policy_change_bumps_the_club_token(client, sms, sessionmaker, redis):
    _, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    before = await _tokens(redis, club, hn)
    async with sessionmaker() as s:
        p = await s.get(ClubFinancePolicy, U(club["id"]))
        assert p is not None
        p.feed_blocked_when_restricted = False
        await s.commit()
    after = await _tokens(redis, club, hn)
    assert after[1] != before[1] and after[0] == before[0]  # club token only
    hit, _ = await pc.get(U(club["id"]), U(hn["user"]["id"]))
    assert hit is None


async def test_bulk_dml_without_hint_bumps_global_token(client, sms, sessionmaker, redis):
    _, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    before = await _tokens(redis, club, hn)
    async with sessionmaker() as s:
        await s.execute(
            update(ClubMember)
            .where(ClubMember.user_id == U(hn["user"]["id"]))
            .values(standing="restricted")
        )
        await s.commit()
    assert (await _tokens(redis, club, hn))[0] != before[0]
    assert (await _me(client, club, hn)).json()["standing"] == "restricted"


async def test_bulk_dml_with_hint_bumps_only_that_member(client, sms, sessionmaker, redis):
    cn, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    await _warm(client, redis, club, cn)
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    async with sessionmaker() as s:
        await s.execute(
            update(ClubMemberRole)
            .where(ClubMemberRole.club_member_id == mid, ClubMemberRole.revoked_at.is_(None))
            .values(role="pro_committee")
            .execution_options(perm_invalidate=(("cu", club["id"], hn["user"]["id"]),))
        )
        await s.commit()
    assert not await _cached(redis, club, hn)
    assert await _cached(redis, club, cn)  # untouched
    assert (await _me(client, club, hn)).json()["role"] == "pro_committee"


async def test_entry_built_before_commit_is_never_served(client, sms, sessionmaker, redis):
    """Race: request R read tokens + DB before the revoke committed and writes afterwards."""
    _, hn, club = await _club(client, sms, sessionmaker)
    cid, uid = U(club["id"]), U(hn["user"]["id"])
    _, tokens = await pc.get(cid, uid)
    async with sessionmaker() as s:
        stale = await PermissionService(s)._load(cid, uid)
    await set_standing(sessionmaker, club["id"], hn["user"]["id"], "restricted")
    await pc.put(cid, uid, tokens, stale)  # late write under the old tokens
    hit, _ = await pc.get(cid, uid)
    assert hit is None
    assert (await _me(client, club, hn)).json()["standing"] == "restricted"


async def test_session_with_own_changes_bypasses_cache(client, sms, sessionmaker, redis):
    _, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    cid, uid = U(club["id"]), U(hn["user"]["id"])
    key = pc.entry_key(cid, uid)
    cached = await redis.get(key)
    async with sessionmaker() as s:
        m = await s.scalar(
            select(ClubMember).where(ClubMember.club_id == cid, ClubMember.user_id == uid)
        )
        assert m is not None
        m.standing = "restricted"  # dirty, not flushed
        ctx = await PermissionService(s).context(cid, uid)
        assert ctx.restricted and not ctx.can("session.register")  # own state, not the cache
        assert await redis.get(key) == cached  # nothing published
        await s.rollback()
        ctx = await PermissionService(s).context(cid, uid)
        assert not ctx.restricted
    assert (await _me(client, club, hn)).json()["standing"] == "good"


class _Broken:
    def __getattr__(self, name):
        def boom(*a, **kw):
            raise ConnectionError("redis down")

        return boom


class _Slow:
    async def mget(self, *a, **kw):
        await asyncio.sleep(5)

    async def set(self, *a, **kw):
        await asyncio.sleep(5)

    def pipeline(self, *a, **kw):
        return self

    def delete(self, *a, **kw):
        return self

    async def execute(self):
        await asyncio.sleep(5)


@pytest.mark.parametrize("bad", [_Broken, _Slow])
async def test_redis_trouble_falls_back_to_db(client, sms, sessionmaker, redis, monkeypatch, bad):
    cn, hn, club = await _club(client, sms, sessionmaker)
    await _warm(client, redis, club, hn)
    monkeypatch.setattr(pc, "redis_client", lambda: bad())
    await set_standing(sessionmaker, club["id"], hn["user"]["id"], "restricted")  # commit OK
    me = (await _me(client, club, hn)).json()
    assert me["standing"] == "restricted"  # from the DB, not the stale entry


async def test_disabled_cache_never_touches_redis(client, sms, sessionmaker, redis, monkeypatch):
    _, hn, club = await _club(client, sms, sessionmaker)
    monkeypatch.setattr(settings, "permission_cache_ttl_seconds", 0)
    assert (await _me(client, club, hn)).status_code == 200
    assert not await _cached(redis, club, hn)
