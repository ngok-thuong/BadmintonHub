"""F08 UC-08-05…07: expense requests, 1- / 2-step approval, payout (§10 acceptance criteria)."""

import hashlib
import secrets
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import select, update

from app.core.db import utcnow
from app.models import (
    AuditLog,
    BankTransaction,
    ClubMember,
    ClubMemberRole,
    ExpenseApproval,
    ExpenseRequest,
    Fund,
    FundHold,
    OutboxEvent,
)
from app.models.rbac import StepUpChallenge
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import check_invariants, fund_row, link_bank, u
from tests.test_clubs_helpers import set_standing, step_up
from tests.test_sessions_core import CANON_EXPENSES
from tests.test_sessions_helpers import fast_user, idem, new_session, seed_venues

API = "/api/v1"
RECEIPT = "0193a000-0000-7000-8000-00000000aaaa"


async def set_scope(sm, club_id, user_id, **scope: Any) -> None:
    async with sm() as s:
        mid = await s.scalar(
            select(ClubMember.id).where(
                ClubMember.club_id == u(club_id), ClubMember.user_id == u(user_id)
            )
        )
        role = await s.scalar(
            select(ClubMemberRole).where(
                ClubMemberRole.club_member_id == mid, ClubMemberRole.revoked_at.is_(None)
            )
        )
        assert role is not None
        role.scope = {**(role.scope or {}), **scope}
        await s.commit()


async def canon_club(sm, *, balance: int = 2_780_000, seq: int = 1041) -> dict[str, Any]:
    """Smashers Q7: Minh Hoàng (CN), Lan Ngọc (TQ, limit 2.000.000), Tuấn Kiệt and Bích Phương
    (BCM), Văn Đức (member). ``expense_seq`` so the next code is EXP-1042."""
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    tq = await fast_user(sm, "Lan Ngọc")
    await add_to_club(sm, club_id, tq["id"], role="treasurer")
    await set_scope(sm, club_id, tq["id"], approval_limit=2_000_000)
    tk = await fast_user(sm, "Tuấn Kiệt")
    await add_to_club(sm, club_id, tk["id"], role="pro_committee")
    bp = await fast_user(sm, "Bích Phương")
    await add_to_club(sm, club_id, bp["id"], role="pro_committee")
    vd = await fast_user(sm, "Văn Đức")
    await add_to_club(sm, club_id, vd["id"])
    fid = await link_bank(sm, club_id, balance=balance)
    async with sm() as s:
        await s.execute(update(Fund).where(Fund.id == fid).values(expense_seq=seq))
        await s.commit()
    return {"club_id": club_id, "fid": fid, "cn": cn, "tq": tq, "tk": tk, "bp": bp, "vd": vd}


def body(amount: int, **over: Any) -> dict[str, Any]:
    b: dict[str, Any] = {
        "title": "Mua 2 hộp cầu AS40",
        "description": "Cầu cho tháng 12",
        "category": "shuttle",
        "amount": amount,
        "payout_mode": "direct_payee",
        "beneficiary": {"name": "Shop Cầu Lông Q7", "bank_code": "VCB", "account_no": "0071003391"},
        "receipt_media_ids": [RECEIPT],
        "submit": True,
    }
    b.update(over)
    return b


async def create(client, h, fid, amount: int, **over: Any):
    return await client.post(
        f"{API}/funds/{fid}/expense-requests", headers=idem(h), json=body(amount, **over)
    )


async def quick_step_up(sm, who: dict[str, Any], purpose: str) -> str:
    """A passed step-up straight in the DB (the OTP flow allows 5 SMS per phone per hour);
    ``test_step_up_through_otp`` covers the real flow."""
    token = secrets.token_urlsafe(32)
    async with sm() as s:
        s.add(
            StepUpChallenge(
                user_id=u(who["id"]),
                purpose=purpose,
                method="otp",
                status="passed",
                expires_at=utcnow() + timedelta(minutes=5),
                token_hash=hashlib.sha256(token.encode()).hexdigest(),
                token_expires_at=utcnow() + timedelta(minutes=5),
            )
        )
        await s.commit()
    return token


async def approve(client, sm, who, eid, *, token: bool = True):
    hh = idem(who["h"])
    if token:
        hh["X-Step-Up-Token"] = await quick_step_up(sm, who, f"expense.approve:{eid}")
    return await client.post(f"{API}/expense-requests/{eid}/approve", headers=hh, json={})


async def mark_paid(client, sm, who, eid, **over: Any):
    tok = await quick_step_up(sm, who, f"expense.pay:{eid}")
    hh = {**idem(who["h"]), "X-Step-Up-Token": tok}
    b = {"receipt_media_id": RECEIPT, **over}
    return await client.post(f"{API}/expense-requests/{eid}/mark-paid", headers=hh, json=b)


async def events(sm, type_: str) -> list[dict[str, Any]]:
    async with sm() as s:
        rows = await s.scalars(
            select(OutboxEvent.payload)
            .where(OutboxEvent.event_type == type_)
            .order_by(OutboxEvent.created_at)
        )
        return list(rows.all())


async def test_create_submit_one_step_canon(client, sessionmaker):
    """UC-08-05 KB1, E1, E2, E4, BR-08-40: #EXP-1042 1.240.000 → 1 approver."""
    c = await canon_club(sessionmaker)
    fid, tk = c["fid"], c["tk"]
    url = f"{API}/funds/{fid}/expense-requests"
    h = idem(tk["h"], "exp-1042")
    r = await client.post(url, headers=h, json=body(1_240_000))
    assert r.status_code == 201, r.text
    j = r.json()
    assert (j["code"], j["status"], j["required_approvals"]) == ("EXP-1042", "pending", 1)
    assert j["beneficiary"] == {
        "name": "Shop Cầu Lông Q7",
        "bank_code": "VCB",
        "bank_name": "Vietcombank",
        "account_masked": "•••• 3391",
    }
    assert j["available"] == 2_780_000 and j["available_after"] == 1_540_000
    flow = {(a["user_id"], a["role"]) for a in j["approver_flow"]}
    assert flow == {(c["cn"]["id"], "chairman"), (c["tq"]["id"], "treasurer")}
    assert j["can_approve"] is False  # the creator never sees the button
    # Same key + same body → same answer; same key + other body → refused.
    r2 = await client.post(url, headers=h, json=body(1_240_000))
    assert r2.status_code == 201 and r2.json()["id"] == j["id"]
    r3 = await client.post(url, headers=h, json=body(1_250_000))
    assert r3.status_code == 422 and r3.json()["code"] == "IDEMPOTENCY_MISMATCH"
    # Only the masked number is stored.
    async with sessionmaker() as s:
        req = await s.get(ExpenseRequest, u(j["id"]))
        assert "account_no" not in req.beneficiary and "0071003391" not in str(req.beneficiary)
        assert (await s.get(Fund, fid)).expense_seq == 1042
    ev = await events(sessionmaker, "expense.submitted")
    assert len(ev) == 1 and set(ev[0]["approver_ids"]) == {c["cn"]["id"], c["tq"]["id"]}
    # E1 / E2.
    for amount in (0, 999, 100_000_001):
        r = await create(client, tk["h"], fid, amount)
        assert r.status_code == 422 and r.json()["code"] == "EXPENSE_AMOUNT_INVALID", amount
    r = await create(client, tk["h"], fid, 100_000, category=None)
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await create(client, tk["h"], fid, 100_000, title="x" * 81)
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await create(client, tk["h"], fid, 100_000, beneficiary=None)
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    # A plain member has no fund.expense.create.
    r = await create(client, c["vd"]["h"], fid, 100_000)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # Approver sees the request with can_approve; the public list shows it to members too.
    lst = (await client.get(url, headers=c["tq"]["h"])).json()["items"]
    assert [(x["code"], x["can_approve"]) for x in lst] == [("EXP-1042", True)]
    lst = (await client.get(url + "?status=pending", headers=c["vd"]["h"])).json()["items"]
    assert [x["code"] for x in lst] == ["EXP-1042"]
    # Overview banner (UC-08-01 step 5).
    o = (await client.get(f"{API}/clubs/{c['club_id']}/fund", headers=c["tq"]["h"])).json()
    assert o["pending_approvals"] == {"count": 1, "amount": 1_240_000}
    await check_invariants(sessionmaker, fid)


async def test_threshold_and_restricted_creator(client, sessionmaker):
    """UC-08-05 KB2 (exactly 2.000.000 → 2 approvers), KB3 (restricted → 403)."""
    c = await canon_club(sessionmaker)
    r = await create(client, c["bp"]["h"], c["fid"], 2_000_000)
    assert r.status_code == 201, r.text
    assert r.json()["required_approvals"] == 2
    r = await create(client, c["bp"]["h"], c["fid"], 1_999_999)
    assert r.json()["required_approvals"] == 1
    qa = await fast_user(sessionmaker, "Lê Quốc Anh")
    await add_to_club(sessionmaker, c["club_id"], qa["id"], role="pro_committee")
    await set_standing(sessionmaker, c["club_id"], qa["id"], "restricted")
    r = await create(client, qa["h"], c["fid"], 100_000)
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_RESTRICTED_DEBT"
    r = await create(client, qa["h"], c["fid"], 100_000, submit=False)
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_RESTRICTED_DEBT"


async def test_draft_patch_submit_cancel(client, sessionmaker):
    """UC-08-05 A1 (draft private, PATCH), submit, A4 cancel; EXPENSE_NOT_DRAFT."""
    c = await canon_club(sessionmaker)
    fid, tk = c["fid"], c["tk"]
    r = await create(client, tk["h"], fid, 300_000, submit=False)
    assert r.status_code == 201
    d = r.json()
    assert (d["status"], d["code"]) == ("draft", None)
    eid = d["id"]
    url = f"{API}/funds/{fid}/expense-requests"
    assert (await client.get(url, headers=c["tq"]["h"])).json()["items"] == []
    r = await client.get(f"{API}/expense-requests/{eid}", headers=c["tq"]["h"])
    assert r.status_code == 404
    assert [x["id"] for x in (await client.get(url, headers=tk["h"])).json()["items"]] == [eid]
    r = await client.patch(
        f"{API}/expense-requests/{eid}",
        headers=tk["h"],
        json={"amount": 320_000, "category": "water", "title": "Nước tháng 12"},
    )
    assert r.status_code == 200, r.text
    assert (r.json()["amount"], r.json()["category"]) == (320_000, "water")
    r = await client.patch(f"{API}/expense-requests/{eid}", headers=tk["h"], json={"amount": 5})
    assert r.status_code == 422 and r.json()["code"] == "EXPENSE_AMOUNT_INVALID"
    r = await client.post(f"{API}/expense-requests/{eid}/submit", headers=tk["h"])
    assert r.status_code == 200, r.text
    assert (r.json()["status"], r.json()["code"]) == ("pending", "EXP-1042")
    r = await client.patch(f"{API}/expense-requests/{eid}", headers=tk["h"], json={"amount": 1})
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_DRAFT"
    r = await client.post(f"{API}/expense-requests/{eid}/submit", headers=tk["h"])
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_DRAFT"
    r = await client.post(f"{API}/expense-requests/{eid}/cancel", headers=c["tq"]["h"])
    assert r.status_code == 403
    r = await client.post(f"{API}/expense-requests/{eid}/cancel", headers=tk["h"])
    assert r.status_code == 200 and r.json()["status"] == "cancelled"
    r = await client.post(f"{API}/expense-requests/{eid}/cancel", headers=tk["h"])
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_PENDING"


async def test_approvers_unavailable(client, sessionmaker):
    """UC-08-05 A3, BR-08-22/23, Q-09."""
    c = await canon_club(sessionmaker)
    fid, cn = c["fid"], c["cn"]
    # Chairman's own 2.400.000 with a single treasurer: nobody to make the second step.
    r = await create(client, cn["h"], fid, 2_400_000)
    assert r.status_code == 422 and r.json()["code"] == "EXPENSE_APPROVERS_UNAVAILABLE"
    # Chairman's own 1-step above the treasurer's limit.
    await set_scope(sessionmaker, c["club_id"], c["tq"]["id"], approval_limit=500_000)
    r = await create(client, cn["h"], fid, 800_000)
    assert r.status_code == 422 and r.json()["code"] == "EXPENSE_APPROVERS_UNAVAILABLE"
    r = await create(client, cn["h"], fid, 800_000, submit=False)
    assert r.status_code == 201  # a draft is fine
    hn = await fast_user(sessionmaker, "Hải Nam")
    await add_to_club(sessionmaker, c["club_id"], hn["id"], role="treasurer")
    await set_scope(sessionmaker, c["club_id"], hn["id"], approval_limit=1_000_000, is_backup=True)
    r = await create(client, cn["h"], fid, 800_000)
    assert r.status_code == 201 and r.json()["required_approvals"] == 1
    assert [a["user_id"] for a in r.json()["approver_flow"]] == [hn["id"]]
    r = await create(client, cn["h"], fid, 2_400_000)
    assert r.status_code == 201 and r.json()["required_approvals"] == 2


async def test_one_step_approve_and_pay_canon(client, sessionmaker, sms):
    """UC-08-06 KB1, KB5, A3, E2; UC-08-07 KB1, KB3, A2, A3, E3; KB2 of UC-08-07 with #1043."""
    c = await canon_club(sessionmaker)
    fid, tk, tq, cn = c["fid"], c["tk"], c["tq"], c["cn"]
    e42 = (await create(client, tk["h"], fid, 1_240_000)).json()["id"]
    # KB1: the creator cannot approve (checked before the permission itself).
    r = await approve(client, sessionmaker, tk, e42, token=False)
    assert r.status_code == 403 and r.json()["code"] == "EXPENSE_SELF_APPROVAL_FORBIDDEN"
    r = await approve(client, sessionmaker, c["bp"], e42)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # KB5: no step-up.
    r = await approve(client, sessionmaker, tq, e42, token=False)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    # E2: a treasurer above her limit.
    await set_scope(sessionmaker, c["club_id"], tq["id"], approval_limit=1_000_000)
    r = await approve(client, sessionmaker, tq, e42)
    assert r.status_code == 403 and r.json()["code"] == "EXPENSE_APPROVER_LIMIT_EXCEEDED"
    await set_scope(sessionmaker, c["club_id"], tq["id"], approval_limit=2_000_000)
    # Lan Ngọc approves → approved + hold 1.240.000 (BR-08-26).
    r = await approve(client, sessionmaker, tq, e42)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["status"] == "approved" and j["approvals_done"] == 1
    assert [(a["approver_id"], a["step"], a["decision"]) for a in j["approvals"]] == [
        (tq["id"], 1, "approve")
    ]
    f = await fund_row(sessionmaker, fid)
    assert (f.balance_cache, f.held_cache) == (2_780_000, 1_240_000)
    # A3: the chairman was a second late.
    r = await approve(client, sessionmaker, cn, e42)
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_ALREADY_DECIDED"
    assert r.json()["details"]["approved_by"][0]["user_id"] == tq["id"]
    assert "Ngọc" in r.json()["message"]
    # UC-08-07 E2 / A3 / step-up.
    hh = idem(tq["h"])
    r = await client.post(f"{API}/expense-requests/{e42}/mark-paid", headers=hh, json={})
    assert r.status_code == 422 and r.json()["code"] == "EXPENSE_RECEIPT_REQUIRED"
    r = await mark_paid(client, sessionmaker, tq, e42, amount=1_200_000)
    assert r.status_code == 422 and r.json()["code"] == "EXPENSE_PAID_AMOUNT_MISMATCH"
    r = await client.post(
        f"{API}/expense-requests/{e42}/mark-paid",
        headers=idem(tq["h"]),
        json={"receipt_media_id": RECEIPT},
    )
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await mark_paid(client, sessionmaker, c["vd"], e42)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # A2: the bank debit notice already arrived through the webhook.
    async with sessionmaker() as s:
        txn = BankTransaction(
            fund_id=fid,
            provider="casso",
            provider_txn_id="out-1",
            amount=-1_240_000,
            direction="out",
            content="CK SMQ7 EXP-1042",
            booked_at=utcnow(),
            match_status="unmatched",
        )
        s.add(txn)
        await s.commit()
        txn_id = txn.id
    # KB1: paid; Dr expense(shuttle) / Cr bank; balance 1.540.000; hold consumed.
    r = await mark_paid(
        client, sessionmaker, tq, e42, amount=1_240_000, bank_transaction_id=str(txn_id)
    )
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["status"] == "paid" and j["paid_by"]["user_id"] == tq["id"]
    assert j["payout_receipt_media_id"] == RECEIPT and j["paid_entry_id"]
    f = await fund_row(sessionmaker, fid)
    assert (f.balance_cache, f.held_cache) == (1_540_000, 0)
    async with sessionmaker() as s:
        h = await s.scalar(select(FundHold).where(FundHold.expense_request_id == u(e42)))
        assert h.status == "consumed"
        t = await s.get(BankTransaction, txn_id)
        assert (t.match_status, t.entry_id) == ("matched", u(j["paid_entry_id"]))
        actions = list(
            (await s.scalars(select(AuditLog.action).order_by(AuditLog.created_at))).all()
        )
        assert "expense.approve" in actions and "expense.pay" in actions
    detail = (
        await client.get(f"{API}/journal-entries/{j['paid_entry_id']}", headers=c["vd"]["h"])
    ).json()
    assert sorted((p["account_type"], p["category"], p["amount"]) for p in detail["postings"]) == [
        ("bank", None, -1_240_000),
        ("expense", "shuttle", 1_240_000),
    ]
    out = (await client.get(f"{API}/funds/{fid}/ledger?type=out", headers=c["vd"]["h"])).json()
    assert [(x["amount"], x["ref_label"], x["has_receipt"]) for x in out["items"]] == [
        (-1_240_000, "#EXP-1042", True)
    ]
    # E3: already paid.
    r = await mark_paid(client, sessionmaker, tq, e42)
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_APPROVED"
    assert len(await events(sessionmaker, "expense.paid")) == 1

    # #EXP-1043 2.400.000 by Bích Phương: Minh Hoàng then Lan Ngọc (UC-08-06 KB2).
    e43 = (await create(client, c["bp"]["h"], fid, 2_400_000, category="court")).json()
    assert e43["code"] == "EXP-1043" and e43["required_approvals"] == 2
    r = await approve(client, sessionmaker, cn, e43["id"])
    assert r.status_code == 200 and r.json()["status"] == "pending"
    assert [a["user_id"] for a in r.json()["approver_flow"]] == [tq["id"]]
    assert len(await events(sessionmaker, "expense.step_approved")) == 1
    r = await approve(client, sessionmaker, tq, e43["id"])
    assert r.status_code == 200 and r.json()["status"] == "approved"
    assert [a["step"] for a in r.json()["approvals"]] == [1, 2]
    async with sessionmaker() as s:
        h = await s.scalar(
            select(FundHold).where(
                FundHold.expense_request_id == u(e43["id"]), FundHold.status == "active"
            )
        )
        assert h.amount == 2_400_000  # approving is never blocked by money (BR-08-26)
    # 1.540.000 + its own hold is still not 2.400.000.
    r = await mark_paid(client, sessionmaker, tq, e43["id"])
    assert r.status_code == 409 and r.json()["code"] == "FUND_INSUFFICIENT_AVAILABLE"
    assert r.json()["details"] == {"available": 1_540_000, "needed": 2_400_000}
    # UC-08-07 KB2: legacy data without a hold.
    async with sessionmaker() as s:
        await s.execute(
            update(FundHold)
            .where(FundHold.expense_request_id == u(e43["id"]))
            .values(status="released")
        )
        await s.commit()
    r = await mark_paid(client, sessionmaker, tq, e43["id"])
    assert r.status_code == 409 and r.json()["code"] == "FUND_INSUFFICIENT_AVAILABLE"
    assert r.json()["details"]["available"] == 1_540_000
    await check_invariants(sessionmaker, fid)


async def test_two_step_rules(client, sessionmaker, sms):
    """UC-08-06 E1, E3 (KB3), E4; BR-08-23 when the chairman is the creator."""
    c = await canon_club(sessionmaker, balance=10_000_000)
    fid, cn, tq = c["fid"], c["cn"], c["tq"]
    hn = await fast_user(sessionmaker, "Hải Nam")
    await add_to_club(sessionmaker, c["club_id"], hn["id"], role="treasurer")
    await set_scope(sessionmaker, c["club_id"], hn["id"], is_backup=True)
    eid = (await create(client, c["bp"]["h"], fid, 2_400_000)).json()["id"]
    r = await approve(client, sessionmaker, tq, eid)
    assert r.status_code == 200 and r.json()["status"] == "pending"
    # E4: Lan Ngọc again.
    r = await approve(client, sessionmaker, tq, eid)
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_DUPLICATE_APPROVER"
    # KB3: the backup treasurer would make two non-chairmen.
    r = await approve(client, sessionmaker, hn, eid)
    assert r.status_code == 403 and r.json()["code"] == "EXPENSE_CHAIRMAN_REQUIRED"
    detail = (await client.get(f"{API}/expense-requests/{eid}", headers=hn["h"])).json()
    assert detail["can_approve"] is False
    assert [a["user_id"] for a in detail["approver_flow"]] == [cn["id"]]
    r = await approve(client, sessionmaker, cn, eid)
    assert r.status_code == 200 and r.json()["status"] == "approved"
    # The chairman's own request: Lan Ngọc + Hải Nam, and he cannot approve it (E1).
    own = (await create(client, cn["h"], fid, 3_000_000)).json()
    assert own["required_approvals"] == 2
    r = await approve(client, sessionmaker, cn, own["id"])
    assert r.status_code == 403 and r.json()["code"] == "EXPENSE_SELF_APPROVAL_FORBIDDEN"
    assert (await approve(client, sessionmaker, hn, own["id"])).json()["status"] == "pending"
    r = await approve(client, sessionmaker, tq, own["id"])
    assert r.status_code == 200 and r.json()["status"] == "approved"
    # A chairman's small request with a 1-step approver who has the limit.
    small = (await create(client, cn["h"], fid, 150_000)).json()
    r = await approve(client, sessionmaker, hn, small["id"])
    assert r.status_code == 200 and r.json()["status"] == "approved"
    async with sessionmaker() as s:
        n = len(list((await s.scalars(select(ExpenseApproval))).all()))
        assert n == 5
    await check_invariants(sessionmaker, fid)


async def test_reject_and_copy(client, sessionmaker, sms):
    """UC-08-06 KB4 (one rejection after a first approval), A1, A2 (copy), E6."""
    c = await canon_club(sessionmaker)
    fid, cn, tq, bp = c["fid"], c["cn"], c["tq"], c["bp"]
    eid = (await create(client, bp["h"], fid, 2_400_000)).json()["id"]
    assert (await approve(client, sessionmaker, cn, eid)).status_code == 200
    url = f"{API}/expense-requests/{eid}/reject"
    r = await client.post(url, headers=tq["h"], json={"note": "?"})
    assert r.status_code == 422 and r.json()["code"] == "REJECT_REASON_REQUIRED"
    r = await client.post(url, headers=tq["h"], json={"reason_code": "bogus"})
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await client.post(url, headers=cn["h"], json={"reason_code": "other"})
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_DUPLICATE_APPROVER"
    r = await client.post(
        url, headers=tq["h"], json={"reason_code": "missing_receipt", "note": "Thiếu hoá đơn"}
    )
    assert r.status_code == 200, r.text
    j = r.json()
    assert (j["status"], j["reject_reason_code"]) == ("rejected", "missing_receipt")
    assert [(a["step"], a["decision"]) for a in j["approvals"]] == [(1, "approve"), (2, "reject")]
    ev = await events(sessionmaker, "expense.rejected")
    assert ev[0]["requested_by"] == bp["id"]
    assert (await fund_row(sessionmaker, fid)).held_cache == 0
    # E6.
    r = await approve(client, sessionmaker, tq, eid)
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_PENDING"
    r = await client.post(url, headers=tq["h"], json={"reason_code": "other"})
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_PENDING"
    # Creator cannot reject her own request (cancel instead).
    other = (await create(client, bp["h"], fid, 100_000)).json()["id"]
    r = await client.post(
        f"{API}/expense-requests/{other}/reject", headers=bp["h"], json={"reason_code": "other"}
    )
    assert r.status_code == 403
    # A2: copy into a new draft, new code on submit, approvals start over.
    r = await client.post(f"{API}/expense-requests/{other}/copy", headers=bp["h"])
    assert r.status_code == 409 and r.json()["code"] == "EXPENSE_NOT_REJECTED"
    r = await client.post(f"{API}/expense-requests/{eid}/copy", headers=tq["h"])
    assert r.status_code == 403
    r = await client.post(f"{API}/expense-requests/{eid}/copy", headers=bp["h"])
    assert r.status_code == 201, r.text
    cp = r.json()
    assert (cp["status"], cp["copied_from_id"], cp["approvals"]) == ("draft", eid, [])
    assert cp["beneficiary"]["account_masked"] == "•••• 3391"
    r = await client.post(f"{API}/expense-requests/{cp['id']}/submit", headers=bp["h"])
    assert r.json()["code"] == "EXP-1044"  # 1042 rejected, 1043 the small one


async def test_session_linked_expense_uses_session_hold(client, sessionmaker, sms):
    """UC-08-07 A1: no extra hold when the linked session already holds its costs."""
    await seed_venues(sessionmaker)
    c = await canon_club(sessionmaker, balance=3_300_000)
    fid, tq, tk = c["fid"], c["tq"], c["tk"]
    s = await new_session(
        client, sessionmaker, tk["h"], c["club_id"], expenses=CANON_EXPENSES, fund_subsidy=150_000
    )
    assert (await fund_row(sessionmaker, fid)).held_cache == 670_000
    eid = (
        await create(
            client, tk["h"], fid, 670_000, category="court", session_id=s["id"], title="Sân 19/11"
        )
    ).json()["id"]
    r = await approve(client, sessionmaker, tq, eid)
    assert r.status_code == 200 and r.json()["status"] == "approved"
    f = await fund_row(sessionmaker, fid)
    assert (f.balance_cache, f.held_cache) == (3_300_000, 670_000)  # no second hold
    r = await mark_paid(client, sessionmaker, tq, eid)
    assert r.status_code == 200, r.text
    f = await fund_row(sessionmaker, fid)
    assert (f.balance_cache, f.held_cache) == (2_630_000, 0)
    async with sessionmaker() as db:
        h = await db.scalar(select(FundHold).where(FundHold.session_id == u(s["id"])))
        assert h.status == "consumed"
    # A session of another club cannot be linked.
    r = await create(client, tk["h"], fid, 10_000, session_id=str(uuid.uuid4()))
    assert r.status_code == 404 and r.json()["code"] == "SESSION_NOT_FOUND"
    await check_invariants(sessionmaker, fid)


async def test_step_up_through_otp(client, sessionmaker, sms):
    """BR-08-25: the real OTP step-up, bound to ``expense.approve:<id>``, single use."""
    c = await canon_club(sessionmaker)
    eid = (await create(client, c["tk"]["h"], c["fid"], 120_000)).json()["id"]
    url = f"{API}/expense-requests/{eid}/approve"
    wrong = await step_up(client, sms, c["tq"]["h"], "expense.approve:other")
    r = await client.post(url, headers={**idem(c["tq"]["h"]), "X-Step-Up-Token": wrong}, json={})
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, c["tq"]["h"], f"expense.approve:{eid}")
    h = {**idem(c["tq"]["h"], "approve-1"), "X-Step-Up-Token": tok}
    r = await client.post(url, headers=h, json={})
    assert r.status_code == 200 and r.json()["status"] == "approved"
    # Replay of the same Idempotency-Key returns the stored answer.
    r2 = await client.post(url, headers=h, json={})
    assert r2.status_code == 200 and r2.json()["id"] == eid
    async with sessionmaker() as s:
        a = await s.scalar(select(ExpenseApproval))
        assert a.step_up_id is not None
