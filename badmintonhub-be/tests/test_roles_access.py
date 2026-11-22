"""F04 UC-04-01 (+ P0 part of UC-04-02/03): permissions catalogue and member access."""

from sqlalchemy import select

from app.models import AuditLog, ClubMemberRole
from tests.conftest import add_to_club, onboarded
from tests.test_clubs_helpers import API, create_club, member_id, set_standing, step_up


async def _club(client, sms, sessionmaker):
    cn = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    bcm = await onboarded(client, sms, "+84902222222", "Tuấn Kiệt")
    hn = await onboarded(client, sms, "+84903333333", "Hải Nam")
    club = await create_club(client, cn["h"])
    await add_to_club(sessionmaker, club["id"], bcm["user"]["id"], role="pro_committee")
    await add_to_club(sessionmaker, club["id"], hn["user"]["id"])
    return cn, bcm, hn, club


def _url(club, mid) -> str:
    return f"{API}/clubs/{club['id']}/members/{mid}/access"


async def test_catalogue_and_my_permissions(client, sms, sessionmaker):
    cn, bcm, hn, club = await _club(client, sms, sessionmaker)
    cat = (await client.get(f"{API}/permissions", headers=hn["h"])).json()
    ra = next(p for p in cat if p["key"] == "roles.assign")
    assert ra["roles"] == ["chairman"] and ra["step_up"] == "L2" and ra["overridable"] is False
    me = (await client.get(f"{API}/clubs/{club['id']}/permissions/me", headers=bcm["h"])).json()
    assert me["role"] == "pro_committee" and me["scope"] == {
        "max_bracket_pairs": 8,
        "can_adjust_elo": False,
    }
    assert "session.create" in me["permissions"] and "members.approve" not in me["permissions"]
    outsider = await onboarded(client, sms, "+84909999999")
    r = await client.get(f"{API}/clubs/{club['id']}/permissions/me", headers=outsider["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"


async def test_grant_treasurer_with_step_up(client, sms, sessionmaker):
    cn, _, hn, club = await _club(client, sms, sessionmaker)
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    acc = (await client.get(_url(club, mid), headers=cn["h"])).json()
    assert acc["role"] == "member" and acc["version"] == 1
    opts = {o["role"]: o for o in acc["roles"]}
    assert opts["chairman"]["lock_reason"] == "requires_transfer"
    assert opts["treasurer"]["selectable"] is True
    body = {"role": "treasurer", "reason": "Thủ quỹ mới"}
    r = await client.put(_url(club, mid), headers=cn["h"], json=body)
    assert r.status_code == 428
    h = {**cn["h"], "If-Match": "1"}
    r = await client.put(_url(club, mid), headers=h, json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, cn["h"], "roles.assign")
    r = await client.put(_url(club, mid), headers={**h, "X-Step-Up-Token": tok}, json=body)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["role"] == "treasurer" and j["scope"] == {
        "approval_limit": 1000000,
        "is_backup": False,
    }
    assert j["version"] == 2 and "members.approve" in j["permissions"]
    async with sessionmaker() as s:
        rows = list(
            (
                await s.scalars(
                    select(ClubMemberRole)
                    .where(ClubMemberRole.club_member_id == mid)
                    .order_by(ClubMemberRole.granted_at)
                )
            ).all()
        )
        assert [(r.role, r.revoked_at is None) for r in rows] == [
            ("member", False),
            ("treasurer", True),
        ]
        audit = await s.scalar(select(AuditLog).where(AuditLog.action == "role.grant"))
        assert audit is not None and audit.auth_method == "otp" and audit.step_up_id
        assert audit.before["role"] == "member" and audit.after["role"] == "treasurer"
    # the new treasurer can approve right away
    me = (await client.get(f"{API}/clubs/{club['id']}/permissions/me", headers=hn["h"])).json()
    assert "members.approve" in me["permissions"]
    # stale version → 412 (UC-04-01 AC5)
    tok = await step_up(client, sms, cn["h"], "roles.assign")
    r = await client.put(
        _url(club, mid), headers={**h, "X-Step-Up-Token": tok}, json={"role": "member"}
    )
    assert r.status_code == 412 and r.json()["code"] == "VERSION_CONFLICT"
    r = await client.put(
        _url(club, mid),
        headers={**cn["h"], "If-Match": "2", "X-Step-Up-Token": tok},
        json={"role": "member"},
    )
    assert r.status_code == 200 and r.json()["role"] == "member"
    async with sessionmaker() as s:
        assert await s.scalar(select(AuditLog.id).where(AuditLog.action == "role.revoke"))


async def test_debt_blocks_admin_role(client, sms, sessionmaker):
    cn, _, hn, club = await _club(client, sms, sessionmaker)
    await set_standing(sessionmaker, club["id"], hn["user"]["id"], "restricted")
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    acc = (await client.get(_url(club, mid), headers=cn["h"])).json()
    opts = {o["role"]: o["lock_reason"] for o in acc["roles"]}
    assert opts["treasurer"] == opts["pro_committee"] == "debt_outstanding"
    for role in ("treasurer", "pro_committee"):
        r = await client.put(
            _url(club, mid), headers={**cn["h"], "If-Match": "1"}, json={"role": role}
        )
        assert r.status_code == 409 and r.json()["code"] == "MEMBER_HAS_DEBT"
    async with sessionmaker() as s:
        active = await s.scalar(
            select(ClubMemberRole.role).where(
                ClubMemberRole.club_member_id == mid, ClubMemberRole.revoked_at.is_(None)
            )
        )
        assert active == "member"


async def test_chairman_requires_transfer(client, sms, sessionmaker):
    cn, bcm, hn, club = await _club(client, sms, sessionmaker)
    mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    r = await client.put(
        _url(club, mid), headers={**cn["h"], "If-Match": "1"}, json={"role": "chairman"}
    )
    assert r.status_code == 409 and r.json()["code"] == "ROLE_REQUIRES_TRANSFER"


async def test_self_change_and_non_chairman_are_denied_and_audited(client, sms, sessionmaker):
    cn, bcm, hn, club = await _club(client, sms, sessionmaker)
    cn_mid = await member_id(sessionmaker, club["id"], cn["user"]["id"])
    bcm_mid = await member_id(sessionmaker, club["id"], bcm["user"]["id"])
    hn_mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    r = await client.put(
        _url(club, cn_mid), headers={**cn["h"], "If-Match": "1"}, json={"role": "member"}
    )
    assert r.status_code == 403 and r.json()["code"] == "SELF_PRIVILEGE_CHANGE"
    for mid in (bcm_mid, hn_mid):  # UC-04-01 AC4
        r = await client.put(
            _url(club, mid), headers={**bcm["h"], "If-Match": "1"}, json={"role": "treasurer"}
        )
        assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.get(_url(club, hn_mid), headers=bcm["h"])
    assert r.status_code == 403
    async with sessionmaker() as s:
        denied = list(
            (await s.scalars(select(AuditLog).where(AuditLog.action == "role.grant.denied"))).all()
        )
        assert len(denied) == 3
        assert {str(d.actor_id) for d in denied} == {cn["user"]["id"], bcm["user"]["id"]}
    r = await client.post(f"{API}/clubs/{club['id']}/audit-logs/verify", headers=cn["h"], json={})
    assert r.json()["valid"] is True


async def test_scope_rules(client, sms, sessionmaker):
    cn, bcm, hn, club = await _club(client, sms, sessionmaker)
    bcm_mid = await member_id(sessionmaker, club["id"], bcm["user"]["id"])
    hn_mid = await member_id(sessionmaker, club["id"], hn["user"]["id"])
    h = {**cn["h"], "If-Match": "1"}
    r = await client.put(
        _url(club, hn_mid),
        headers=h,
        json={"role": "treasurer", "scope": {"approval_limit": 3_000_000}},
    )
    assert r.status_code == 422 and r.json()["code"] == "LIMIT_ABOVE_THRESHOLD"
    for bad in ({"approval_limit": 1_500_500}, {"approval_limit": -1000}, {"foo": 1}):
        r = await client.put(
            _url(club, hn_mid), headers=h, json={"role": "treasurer", "scope": bad}
        )
        assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR", bad
    r = await client.put(
        _url(club, bcm_mid),
        headers=h,
        json={"role": "pro_committee", "scope": {"max_bracket_pairs": 12}},
    )
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    # no-op needs no step-up
    r = await client.put(_url(club, bcm_mid), headers=h, json={"role": "pro_committee"})
    assert r.status_code == 200 and r.json()["version"] == 1
    # scope-only change: purpose roles.scope.update, audit scope.change
    body = {"role": "pro_committee", "scope": {"max_bracket_pairs": 16}}
    wrong = await step_up(client, sms, cn["h"], "roles.assign")
    r = await client.put(_url(club, bcm_mid), headers={**h, "X-Step-Up-Token": wrong}, json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, cn["h"], "roles.scope.update")
    r = await client.put(_url(club, bcm_mid), headers={**h, "X-Step-Up-Token": tok}, json=body)
    assert r.status_code == 200, r.text
    assert r.json()["scope"] == {"max_bracket_pairs": 16, "can_adjust_elo": False}
    async with sessionmaker() as s:
        row = await s.scalar(select(AuditLog).where(AuditLog.action == "scope.change"))
        assert row is not None
        assert row.before == {"max_bracket_pairs": 8}
        assert row.after["max_bracket_pairs"] == 16
