"""F08 UC-08-13 refunds (T8b) and reversals (BR-08-05/06, T10)."""

from datetime import date

from sqlalchemy import select

from app.models import (
    BankTransaction,
    Charge,
    ExpenseRequest,
    FundHold,
    JournalEntry,
)
from app.services.fund.charges import ChargeService
from app.services.fund.ledger import LedgerService
from tests.fund_helpers import add_charge, check_invariants, fund_row, u
from tests.fund_payment_helpers import (
    API,
    audit_actions,
    create_intent,
    fund_club,
    intent_row,
    txns,
    webhook,
    with_step_up,
)
from tests.test_sessions_helpers import idem

RECEIPT = "99999999-2222-3333-4444-555555555555"


async def _credit(sm, fid, uid) -> int:
    async with sm() as s:
        return await LedgerService(s).credit_of(u(fid), u(uid))


async def _reverse(client, sms, h, entry_id, reason="Gán nhầm người nộp tiền"):
    hh = await with_step_up(client, sms, h, "fund.entry.reverse")
    return await client.post(
        f"{API}/journal-entries/{entry_id}/reverse", headers=hh, json={"reason": reason}
    )


async def test_refund_duplicate_payment(client, sessionmaker, sms):
    """UC-08-13 main flow (CANON Hồng Đào): a second T11 payment sits as credit; the treasurer
    sends it back and records T8b with the receipt."""
    c = await fund_club(sessionmaker, balance=1_000_000)
    pi = (await create_intent(client, c["tk"]["h"], c["fid"], 150_000, {c["t11"]: 150_000})).json()
    await webhook(client, 150_000, pi["transfer_content"])
    await webhook(client, 150_000, pi["transfer_content"], txn_id="second-transfer")
    assert await _credit(sessionmaker, c["fid"], c["tk"]["id"]) == 150_000
    url = f"{API}/funds/{c['fid']}/refunds"
    body = {"user_id": c["tk"]["id"], "amount": 150_000, "reason": "Hoàn tiền chuyển trùng"}
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.refund")
    r = await client.post(url, headers=idem(h), json=body)
    assert r.status_code == 422 and r.json()["code"] == "REFUND_RECEIPT_REQUIRED"
    body["receipt_media_id"] = RECEIPT
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.refund")
    r = await client.post(url, headers=idem(h), json={**body, "amount": 200_000})
    assert r.status_code == 422 and r.json()["code"] == "REFUND_EXCEEDS_CREDIT"
    assert r.json()["details"]["credit"] == 150_000
    r = await client.post(url, headers=idem(c["tq"]["h"]), json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await client.post(url, headers=idem(c["mq"]["h"]), json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(url, headers=c["tq"]["h"], json=body)
    assert r.status_code == 422 and r.json()["code"] == "IDEMPOTENCY_KEY_REQUIRED"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.refund")
    r = await client.post(url, headers=idem(h, "refund-1"), json=body)
    assert r.status_code == 201, r.text
    j = r.json()
    assert (j["amount"], j["credit_left"], j["balance"]) == (150_000, 0, 1_150_000)
    r2 = await client.post(url, headers=idem(h, "refund-1"), json=body)
    assert r2.status_code == 201 and r2.json() == j
    async with sessionmaker() as s:
        e = await s.get(JournalEntry, u(j["entry_id"]))
        assert e.kind == "refund"
        lines = sorted((a.type, v) for a, v in await LedgerService(s).lines_of(e.id))
        assert lines == [("bank", -150_000), ("member_credit", 150_000)]
        t = await s.get(BankTransaction, e.ref_id)
        assert (t.direction, t.amount, t.proof_media_id) == ("out", -150_000, u(RECEIPT))
    assert await _credit(sessionmaker, c["fid"], c["tk"]["id"]) == 0
    led = (
        await client.get(f"{API}/funds/{c['fid']}/ledger?type=refund", headers=c["mq"]["h"])
    ).json()
    assert [(x["kind"], x["amount"], x["has_receipt"]) for x in led["items"]] == [
        ("refund", -150_000, True)
    ]
    assert "fund.refund" in await audit_actions(sessionmaker, c["club_id"])
    # Reversing the refund puts the credit back (mirror re-credits member_credit).
    r = await _reverse(client, sms, c["tq"]["h"], j["entry_id"], "Ghi nhầm khoản hoàn tiền")
    assert r.status_code == 200, r.text
    assert await _credit(sessionmaker, c["fid"], c["tk"]["id"]) == 150_000
    assert (await fund_row(sessionmaker, c["fid"])).balance_cache == 1_300_000
    await check_invariants(sessionmaker, c["fid"])


async def test_reverse_topup_and_reassign_t10(client, sessionmaker, sms):
    """CANON T10: Minh Quân's 150.000 assigned to Văn Đức by mistake → reverse (Văn Đức's
    charge re-opened, transaction back in the queue) → assign to Minh Quân."""
    c = await fund_club(sessionmaker, balance=1_000_000)
    vd_t11 = await add_charge(sessionmaker, c["fid"], c["vd"]["id"], 150_000)
    mq_t11 = await add_charge(sessionmaker, c["fid"], c["mq"]["id"], 150_000)
    await webhook(client, 150_000, "chuyen tien quy thang 11")
    (t,) = await txns(sessionmaker, c["fid"])
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(
        f"{API}/bank-transactions/{t.id}/assign",
        headers=h,
        json={"user_id": c["vd"]["id"], "allocations": {str(vd_t11): 150_000}, "note": "VĐ"},
    )
    assert r.status_code == 200, r.text
    entry_id = r.json()["entry_id"]
    # Rules first: reason ≥ 10 chars, permission, step-up.
    hh = await with_step_up(client, sms, c["tq"]["h"], "fund.entry.reverse")
    r = await client.post(
        f"{API}/journal-entries/{entry_id}/reverse", headers=hh, json={"reason": "nhầm"}
    )
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await client.post(
        f"{API}/journal-entries/{entry_id}/reverse",
        headers=c["tq"]["h"],
        json={"reason": "Gán nhầm người nộp tiền"},
    )
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await _reverse(client, sms, c["mq"]["h"], entry_id)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await _reverse(client, sms, c["tq"]["h"], entry_id)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["reopened"] == {str(vd_t11): 150_000} and j["adjustment_charge_id"] is None
    assert j["bank_transaction_id"] == str(t.id) and j["balance"] == 1_000_000
    async with sessionmaker() as s:
        ch = await s.get(Charge, vd_t11)
        assert (ch.status, ch.paid_amount) == ("open", 0)
        tt = await s.get(BankTransaction, t.id)
        assert (tt.match_status, tt.user_id, tt.entry_id) == ("unmatched", None, None)
        assert "reversed" in tt.flags
        rev = await s.get(JournalEntry, u(j["entry_id"]))
        assert (rev.kind, rev.reverses_id) == ("reversal", u(entry_id))
    # BR-08-05: once only; a reversal itself cannot be reversed.
    r = await _reverse(client, sms, c["tq"]["h"], entry_id)
    assert r.status_code == 409 and r.json()["code"] == "ENTRY_ALREADY_REVERSED"
    r = await _reverse(client, sms, c["tq"]["h"], j["entry_id"])
    assert r.status_code == 409 and r.json()["code"] == "ENTRY_NOT_REVERSIBLE"
    # Reassign to the right person.
    h = await with_step_up(client, sms, c["cn"]["h"], "fund.payment.confirm")
    r = await client.post(
        f"{API}/bank-transactions/{t.id}/assign",
        headers=h,
        json={"user_id": c["mq"]["id"], "allocations": {str(mq_t11): 150_000}, "note": "MQ"},
    )
    assert r.status_code == 200, r.text
    async with sessionmaker() as s:
        assert (await s.get(Charge, mq_t11)).status == "paid"
        assert (await s.get(Charge, vd_t11)).status == "open"
    assert (await fund_row(sessionmaker, c["fid"])).balance_cache == 1_150_000
    # Ledger (UC-08-12 KB2): both rows, the original marked reversed.
    led = (await client.get(f"{API}/funds/{c['fid']}/ledger", headers=c["vd"]["h"])).json()
    by_id = {x["id"]: x for x in led["items"]}
    assert by_id[entry_id]["reversed"] is True
    assert by_id[j["entry_id"]]["reverses_id"] == entry_id
    assert "fund.entry.reverse" in await audit_actions(sessionmaker, c["club_id"])
    await check_invariants(sessionmaker, c["fid"])


async def test_reverse_webhook_topup_intent_back_to_expired(client, sessionmaker, sms):
    """BR-08-06: a matched intent goes back to ``expired``; its transaction to the queue."""
    c = await fund_club(sessionmaker)
    pi = (await create_intent(client, c["tk"]["h"], c["fid"], 150_000, {c["t11"]: 150_000})).json()
    await webhook(client, 150_000, pi["transfer_content"])
    (t,) = await txns(sessionmaker, c["fid"])
    r = await _reverse(client, sms, c["cn"]["h"], t.entry_id)
    assert r.status_code == 200, r.text
    assert r.json()["payment_intent_id"] == pi["id"]
    p = await intent_row(sessionmaker, pi["id"])
    assert (p.status, p.paid_amount, p.bank_transaction_id) == ("expired", None, None)
    (t,) = await txns(sessionmaker, c["fid"])
    assert t.match_status == "unmatched" and "reversed" in t.flags
    async with sessionmaker() as s:
        assert (await s.get(Charge, c["t11"])).status == "open"
    await check_invariants(sessionmaker, c["fid"])


async def test_reverse_topup_whose_credit_was_spent(client, sessionmaker, sms):
    """A prepaid topup (T3) whose credit FIFO already used on a session fee: the spent part
    becomes an "Điều chỉnh đảo bút toán" charge so receivable = Σ open charges."""
    c = await fund_club(sessionmaker, balance=500_000)
    # Minh Quân prepays 165.000 (no allocation): all of it is credit.
    pi = (await create_intent(client, c["mq"]["h"], c["fid"], 165_000)).json()
    await webhook(client, 165_000, pi["transfer_content"])
    assert await _credit(sessionmaker, c["fid"], c["mq"]["id"]) == 165_000
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(u(c["fid"]), lock=True)
        charges = ChargeService(s, ledger)
        fee = await charges.create(
            f, u(c["mq"]["id"]), "session_fee", "Buổi 19/11", 75_000, date(2026, 11, 22)
        )
        await charges.apply_credit(f, u(c["mq"]["id"]))
        await s.commit()
    assert await _credit(sessionmaker, c["fid"], c["mq"]["id"]) == 90_000
    (t,) = await txns(sessionmaker, c["fid"])
    r = await _reverse(client, sms, c["tq"]["h"], t.entry_id, "Tiền này không phải của MQ")
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["details"] == {"paid": 0, "prepaid": 165_000, "credit_spent": 75_000}
    async with sessionmaker() as s:
        adj = await s.get(Charge, u(j["adjustment_charge_id"]))
        assert (adj.kind, adj.title, adj.amount, adj.status) == (
            "other",
            "Điều chỉnh đảo bút toán",
            75_000,
            "open",
        )
        assert (await s.get(Charge, fee.id)).status == "paid"
        assert await ChargeService(s).debt(u(c["fid"]), u(c["mq"]["id"])) == 75_000
        rev_lines = sorted(
            (a.type, v) for a, v in await LedgerService(s).lines_of(u(j["entry_id"]))
        )
        assert rev_lines == [
            ("bank", -165_000),
            ("member_credit", 90_000),
            ("member_receivable", 75_000),
        ]
    assert await _credit(sessionmaker, c["fid"], c["mq"]["id"]) == 0
    await check_invariants(sessionmaker, c["fid"])


async def test_reversal_rules_by_kind(client, sessionmaker, sms):
    """ENTRY_NOT_REVERSIBLE for charges / waivers / session payouts / "other" charges;
    opening balance can be re-entered after its reversal; an expense payout goes back to
    ``approved`` with a new hold."""
    c = await fund_club(sessionmaker, balance=3_300_000)
    async with sessionmaker() as s:
        dues = await s.scalar(select(JournalEntry).where(JournalEntry.kind == "dues_charge"))
        opening = await s.scalar(select(JournalEntry).where(JournalEntry.kind == "opening_balance"))
    r = await _reverse(client, sms, c["tq"]["h"], dues.id)
    assert r.status_code == 409 and r.json()["code"] == "ENTRY_NOT_REVERSIBLE"
    other = await add_charge(
        sessionmaker, c["fid"], c["mq"]["id"], 20_000, kind="other", title="Phạt", period=None
    )
    async with sessionmaker() as s:
        oe = await s.scalar(
            select(JournalEntry).where(
                JournalEntry.ref_type == "charge", JournalEntry.ref_id == other
            )
        )
        assert oe.kind == "adjust"
    r = await _reverse(client, sms, c["tq"]["h"], oe.id)
    assert r.status_code == 409 and r.json()["details"]["reason"] == "receivable"
    # Session payout and an expense payout.
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(u(c["fid"]), lock=True)
        exp_acc = await ledger.account(f.id, "expense", category="shuttle")
        sp = await ledger.post(
            f,
            "expense_payout",
            [(exp_acc, 670_000), (await ledger.bank(f.id), -670_000)],
            ref_type="session",
            ref_id=f.id,
        )
        req = ExpenseRequest(
            fund_id=f.id,
            code="EXP-1042",
            title="2 hộp cầu AS40",
            category="shuttle",
            amount=1_240_000,
            requested_by=u(c["tq"]["id"]),
            required_approvals=1,
            status="paid",
        )
        s.add(req)
        await s.flush()
        ep = await ledger.post(
            f,
            "expense_payout",
            [(exp_acc, 1_240_000), (await ledger.bank(f.id), -1_240_000)],
            ref_type="expense_request",
            ref_id=req.id,
        )
        req.paid_entry_id = ep.id
        await s.commit()
    r = await _reverse(client, sms, c["tq"]["h"], sp.id)
    assert r.status_code == 409 and r.json()["code"] == "ENTRY_NOT_REVERSIBLE"
    r = await _reverse(client, sms, c["tq"]["h"], ep.id, "Biên lai sai số tiền")
    assert r.status_code == 200, r.text
    async with sessionmaker() as s:
        rq = await s.get(ExpenseRequest, req.id)
        assert (rq.status, rq.paid_entry_id) == ("approved", None)
        hold = await s.scalar(
            select(FundHold).where(
                FundHold.expense_request_id == req.id, FundHold.status == "active"
            )
        )
        assert hold.amount == 1_240_000
    f = await fund_row(sessionmaker, c["fid"])
    assert (f.balance_cache, f.held_cache) == (3_300_000 - 670_000, 1_240_000)
    # Opening balance (T13) can be corrected: reversed, then entered again.
    r = await _reverse(client, sms, c["cn"]["h"], opening.id, "Số dư đầu kỳ nhập sai")
    assert r.status_code == 200, r.text
    assert (await fund_row(sessionmaker, c["fid"])).opening_balance_at is None
    hh = await with_step_up(client, sms, c["cn"]["h"], "fund.opening_balance")
    r = await client.post(
        f"{API}/funds/{c['fid']}/opening-balance", headers=hh, json={"amount": 3_200_000}
    )
    assert r.status_code == 200, r.text
    r = await _reverse(client, sms, c["tq"]["h"], "00000000-0000-0000-0000-000000000001")
    assert r.status_code == 404
    await check_invariants(sessionmaker, c["fid"])
