"""Sprint 2 foundation: permission matrix, audit hash chain, membership invariants."""

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError, IntegrityError

from app.core.permissions import PERMISSIONS, role_permissions
from app.models import AuditLog, ClubMember, ClubMemberRole
from app.services.rbac.audit import AuditService
from app.services.rbac.permissions import PermissionService
from tests.conftest import add_to_club, make_club, onboarded


def test_matrix_spot_checks():
    assert "members.approve" in role_permissions("treasurer")
    assert "members.approve" not in role_permissions("pro_committee")
    assert "session.create" in role_permissions("pro_committee")
    assert "session.create" not in role_permissions("member")
    assert "roles.assign" not in role_permissions("chairman", "restricted")  # BR-04-07 (b)
    assert "club.update" in role_permissions("chairman", "restricted")
    hc = role_permissions("member", "restricted")
    assert "session.register" not in hc and "fund.topup" in hc and "feed.post" in hc
    assert (
        PERMISSIONS["roles.assign"].step_up == "L2"
        and PERMISSIONS["members.remove"].step_up == "L1"
    )


async def test_context_and_require(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111", "Minh Hoàng")
    b = await onboarded(client, sms, "+84902222222", "Lan Ngọc")
    c = await onboarded(client, sms, "+84903333333", "Người Lạ")
    club_id = await make_club(sessionmaker, a["user"]["id"])
    await add_to_club(sessionmaker, club_id, b["user"]["id"], role="treasurer")
    async with sessionmaker() as s:
        svc = PermissionService(s)
        cn = await svc.context(club_id, a["user"]["id"])
        assert cn.role == "chairman" and cn.can("roles.assign")
        tq = await svc.context(club_id, b["user"]["id"])
        assert tq.can("members.approve") and not tq.can("club.update")
        outsider = await svc.context(club_id, c["user"]["id"])
        assert not outsider.is_member and outsider.can("club.view_public")
        with pytest.raises(Exception) as e:
            outsider.require("club.view")
        assert e.value.code == "NOT_A_MEMBER"


async def test_one_chairman_and_one_active_role_per_member(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    b = await onboarded(client, sms, "+84902222222")
    club_id = await make_club(sessionmaker, a["user"]["id"])
    mid = await add_to_club(sessionmaker, club_id, b["user"]["id"])
    async with sessionmaker() as s:
        s.add(ClubMemberRole(club_id=club_id, club_member_id=mid, role="chairman"))
        with pytest.raises(IntegrityError):
            await s.flush()  # I-15 (and I-01)


async def test_audit_chain_is_linked_and_append_only(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    b = await onboarded(client, sms, "+84902222222")
    club_id = await make_club(sessionmaker, a["user"]["id"])
    await add_to_club(sessionmaker, club_id, b["user"]["id"])
    async with sessionmaker() as s:
        rows = list(
            (
                await s.scalars(
                    select(AuditLog).where(AuditLog.club_id == club_id).order_by(AuditLog.seq)
                )
            ).all()
        )
        assert [r.seq for r in rows] == [1, 2] and rows[0].action == "club.create"
        assert rows[0].prev_hash == bytes(32) and rows[1].prev_hash == rows[0].hash
        assert (await AuditService(s).verify(club_id))["valid"] is True
    async with sessionmaker() as s:
        with pytest.raises(DBAPIError):
            await s.execute(text("UPDATE audit_logs SET action = 'x'"))


async def test_primary_club_moves_when_leaving(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    b = await onboarded(client, sms, "+84902222222")
    c1 = await make_club(sessionmaker, a["user"]["id"], name="CLB Một")
    c2 = await make_club(sessionmaker, a["user"]["id"], name="CLB Hai")
    await add_to_club(sessionmaker, c1, b["user"]["id"])
    await add_to_club(sessionmaker, c2, b["user"]["id"])
    async with sessionmaker() as s:
        rows = {
            m.club_id: m
            for m in (
                await s.scalars(select(ClubMember).where(ClubMember.user_id == b["user"]["id"]))
            ).all()
        }
        assert rows[c1].is_primary and not rows[c2].is_primary  # BR-03-02: first club
        from app.services.clubs.membership import MembershipService

        await MembershipService(s).end_membership(rows[c1], "left")
        await s.commit()
        await s.refresh(rows[c2])
        assert rows[c2].is_primary


async def test_deletion_blocked_while_admin(client, sms, sessionmaker):
    a = await onboarded(client, sms, "+84901111111")
    await make_club(sessionmaker, a["user"]["id"])
    chk = (await client.get("/api/v1/me/deletion-check", headers=a["h"])).json()
    assert chk["can_delete"] is False and chk["blockers"][0]["role"] == "chairman"
    r = await client.request("DELETE", "/api/v1/me", headers=a["h"], json={"confirm": "XOÁ"})
    assert r.status_code == 409 and r.json()["code"] == "ROLE_TRANSFER_REQUIRED"
