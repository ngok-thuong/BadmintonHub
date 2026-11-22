"""F08 UC-08-03 (bank webhook, matching A1–A8, EC-01/02, retry job) and UC-08-04 (manual
confirmation queue, assign / ignore / manual receipts)."""

import json
import time
from datetime import date, timedelta

from sqlalchemy import func, select, update

from app.core.config import settings
from app.core.db import utcnow
from app.models import BankTransaction, Charge, ClubMember, Fund, JournalEntry, PaymentIntent
from app.services.fund.charges import ChargeService
from app.services.fund.ledger import LedgerService
from app.services.fund.reconciliation import (
    ReconciliationService,
    find_codes,
    normalize_content,
)
from app.workers.jobs.fund_payments import retry_bank_reconcile
from tests.fund_helpers import add_charge, check_invariants, fund_row, u
from tests.fund_payment_helpers import (
    API,
    audit_actions,
    create_intent,
    events,
    fund_club,
    intent_row,
    txns,
    webhook,
    with_step_up,
)
from tests.test_clubs_helpers import set_standing
from tests.test_sessions_helpers import idem


def test_normalize_and_find_codes():
    """UC-08-03 step 4: bank-app variants of the content still yield the code."""
    assert normalize_content("CT SMQ7 K7P2QX Tuấn Kiệt đóng quỹ") == "CTSMQ7K7P2QXTUANKIETDONGQUY"
    assert normalize_content("Đặng Đức") == "DANGDUC"
    for content in (
        "MBVCB.123.SMQ7 K7P2QX.CT tu...",
        "smq7k7p2qx",
        "smq7-k7p2qx thanh toan",
        "SMQ7SMQ7K7P2QX",
    ):
        assert "K7P2QX" in find_codes("SMQ7", content), content
    assert find_codes("SMQ7", "chuyen tien quy") == []
    assert find_codes("SMQ7", "SMQ7 K7P2QX va SMQ7 R4M8TD") == ["K7P2QX", "R4M8TD"]
    assert find_codes("SMQ7", "SMQ7 K0P1QX") == []  # 0 and 1 are not in the alphabet


async def _paid_intent(client, c, amount=150_000, alloc=True):
    return (
        await create_intent(
            client, c["tk"]["h"], c["fid"], amount, {c["t11"]: 150_000} if alloc else None
        )
    ).json()


async def test_webhook_matches_canon(client, sessionmaker):
    """KB1 + KB2: exact amount → topup T1, charge paid, intent paid; resend = duplicate."""
    c = await fund_club(sessionmaker, balance=3_300_000)
    pi = await _paid_intent(client, c)
    content = f"CT {pi['transfer_content']} TUAN KIET"
    r = await webhook(client, 150_000, content, txn_id="casso-9001")
    assert r.status_code == 200 and r.json() == {"accepted": True, "duplicate": False}
    (t,) = await txns(sessionmaker, c["fid"])
    assert (t.match_status, t.direction, t.user_id) == ("matched", "in", u(c["tk"]["id"]))
    assert t.processed_at is not None and t.flags == []
    assert t.raw["provider_txn_id"] == "casso-9001"
    p = await intent_row(sessionmaker, pi["id"])
    assert (p.status, p.paid_amount, p.paid_late, p.bank_transaction_id) == (
        "paid",
        150_000,
        False,
        t.id,
    )
    async with sessionmaker() as s:
        ch = await s.get(Charge, c["t11"])
        assert (ch.status, ch.paid_amount) == ("paid", 150_000)
        e = await s.get(JournalEntry, t.entry_id)
        assert (e.kind, e.ref_type, e.memo) == ("topup", "bank_transaction", pi["transfer_content"])
        lines = sorted((a.type, v) for a, v in await LedgerService(s).lines_of(e.id))
        assert lines == [("bank", 150_000), ("member_receivable", -150_000)]
    f = await fund_row(sessionmaker, c["fid"])
    assert f.balance_cache == 3_450_000 and f.last_reconciled_at is not None
    # The member sees it paid when polling.
    g = (await client.get(f"{API}/payment-intents/{pi['id']}", headers=c["tk"]["h"])).json()
    assert g["status"] == "paid" and g["paid_amount"] == 150_000
    assert [e["user_id"] for e in await events(sessionmaker, "fund.topup_matched")] == [
        c["tk"]["id"]
    ]
    assert await events(sessionmaker, "fund.balance_changed")
    # KB2: same provider_txn_id again.
    r = await webhook(client, 150_000, content, txn_id="casso-9001")
    assert r.status_code == 200 and r.json()["duplicate"] is True
    assert len(await txns(sessionmaker, c["fid"])) == 1
    assert (await fund_row(sessionmaker, c["fid"])).balance_cache == 3_450_000
    await check_invariants(sessionmaker, c["fid"])


async def test_webhook_security(client, sessionmaker, monkeypatch):
    """KB5 / E1: bad signature, unknown account, wrong provider, skew, schema, IP → nothing
    stored."""
    c = await fund_club(sessionmaker)
    r = await webhook(client, 150_000, "x", signature="sha256=" + "0" * 64)
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    r = await webhook(client, 150_000, "x", secret="wrong")
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    r = await webhook(client, 150_000, "x", account_no="999999999")
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    r = await webhook(client, 150_000, "x", provider="sepay")
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    r = await webhook(client, 150_000, "x", ts=int(time.time()) - 301)
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_TIMESTAMP_SKEW"
    r = await webhook(client, 150_000, "x", ts=int(time.time()) + 400)
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_TIMESTAMP_SKEW"
    r = await webhook(client, 150_000, "x", raw=b"{not json")
    assert r.status_code == 400 and r.json()["code"] == "WEBHOOK_PAYLOAD_INVALID"
    r = await webhook(client, 150_000, "x", raw=json.dumps({"amount": 1}).encode())
    assert r.status_code == 400
    r = await webhook(client, 0, "x")
    assert r.status_code == 400
    monkeypatch.setattr(settings, "bank_webhook_ip_allowlist", ["10.1.2.3"])
    r = await webhook(client, 150_000, "x")
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    monkeypatch.setattr(settings, "bank_webhook_ip_allowlist", ["127.0.0.1"])
    assert (await webhook(client, 150_000, "x")).status_code == 200
    assert len(await txns(sessionmaker, c["fid"])) == 1
    # A fund with no webhook configured refuses everything.
    async with sessionmaker() as s:
        await s.execute(update(Fund).values(webhook_provider=None, webhook_secret_enc=None))
        await s.commit()
    assert (await webhook(client, 150_000, "y")).status_code == 401


async def test_amount_mismatch_short_and_over(client, sessionmaker):
    """KB3 / A1: 100.000 for 150.000 → mismatch, charge partially paid, 50.000 short.
    A2: 200.000 → allocations paid, 50.000 prepaid, FIFO into the oldest open charge."""
    c = await fund_club(sessionmaker)
    pi = await _paid_intent(client, c)
    await webhook(client, 100_000, pi["transfer_content"])
    p = await intent_row(sessionmaker, pi["id"])
    assert (p.status, p.paid_amount) == ("mismatch", 100_000)
    async with sessionmaker() as s:
        ch = await s.get(Charge, c["t11"])
        assert (ch.status, ch.paid_amount) == ("partially_paid", 100_000)
    (ev,) = await events(sessionmaker, "fund.topup_mismatch")
    assert (ev["shortfall"], ev["excess"]) == (50_000, 0)
    # A2 for Minh Quân: T11 150.000 + an older 30.000 session fee.
    t11 = await add_charge(sessionmaker, c["fid"], c["mq"]["id"], 150_000)
    old = await add_charge(
        sessionmaker,
        c["fid"],
        c["mq"]["id"],
        30_000,
        kind="session_fee",
        title="Buổi 05/11",
        period=None,
        due=date(2026, 11, 8),
    )
    pi2 = (await create_intent(client, c["mq"]["h"], c["fid"], 150_000, {t11: 150_000})).json()
    await webhook(client, 200_000, f"{pi2['transfer_content']} hai nam")
    p2 = await intent_row(sessionmaker, pi2["id"])
    assert (p2.status, p2.paid_amount) == ("mismatch", 200_000)
    async with sessionmaker() as s:
        assert (await s.get(Charge, t11)).status == "paid"
        assert (await s.get(Charge, old)).status == "paid"  # FIFO offset of the excess
        assert await LedgerService(s).credit_of(u(c["fid"]), u(c["mq"]["id"])) == 20_000
    ev = (await events(sessionmaker, "fund.topup_mismatch"))[-1]
    assert (ev["shortfall"], ev["excess"]) == (0, 50_000)
    await check_invariants(sessionmaker, c["fid"])


async def test_late_payment(client, sessionmaker):
    """KB4 / A3: intent expired, right code and amount later → paid + late."""
    c = await fund_club(sessionmaker)
    pi = await _paid_intent(client, c)
    async with sessionmaker() as s:
        await s.execute(
            update(PaymentIntent)
            .where(PaymentIntent.id == u(pi["id"]))
            .values(status="expired", expires_at=utcnow() - timedelta(minutes=25))
        )
        await s.commit()
    await webhook(client, 150_000, pi["transfer_content"])
    p = await intent_row(sessionmaker, pi["id"])
    assert (p.status, p.paid_late) == ("paid", True)
    (t,) = await txns(sessionmaker, c["fid"])
    assert t.match_status == "matched" and "late" in t.flags
    assert (await events(sessionmaker, "fund.topup_matched"))[0]["late"] is True
    # A3: the allocated charge was paid some other way meanwhile → that part becomes credit.
    t2 = await add_charge(sessionmaker, c["fid"], c["mq"]["id"], 150_000)
    pi2 = (await create_intent(client, c["mq"]["h"], c["fid"], 150_000, {t2: 150_000})).json()
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(u(c["fid"]), lock=True)
        await ChargeService(s, ledger).receive(
            f, u(c["mq"]["id"]), 150_000, {str(t2): 150_000}, ref_type="t", ref_id=None, memo=""
        )
        await s.commit()
    await webhook(client, 150_000, pi2["transfer_content"])
    async with sessionmaker() as s:
        assert await LedgerService(s).credit_of(u(c["fid"]), u(c["mq"]["id"])) == 150_000
    assert (await intent_row(sessionmaker, pi2["id"])).status == "paid"
    await check_invariants(sessionmaker, c["fid"])


async def test_unmatched_no_code(client, sessionmaker):
    """KB6 / A4: "chuyen tien quy" → unmatched, nothing booked, treasurer notified."""
    c = await fund_club(sessionmaker, balance=1_000_000)
    r = await webhook(client, 200_000, "chuyen tien quy")
    assert r.status_code == 200 and r.json()["accepted"]
    (t,) = await txns(sessionmaker, c["fid"])
    assert (t.match_status, t.flags, t.entry_id) == ("unmatched", ["no_code"], None)
    assert t.processed_at is not None
    assert (await fund_row(sessionmaker, c["fid"])).balance_cache == 1_000_000
    (ev,) = await events(sessionmaker, "fund.txn_unmatched")
    assert ev["amount"] == 200_000
    # Shows on the overview for the treasurer (UC-08-01 A3).
    o = (await client.get(f"{API}/clubs/{c['club_id']}/fund", headers=c["tq"]["h"])).json()
    assert o["unmatched"] == {"count": 1, "amount": 200_000}
    await check_invariants(sessionmaker, c["fid"])


async def test_unknown_code_retried_then_unmatched(client, sessionmaker):
    """EC-01: a well-formed code that does not exist (yet) is retried before the queue;
    if the intent appears meanwhile the retry matches it."""
    c = await fund_club(sessionmaker)
    await webhook(client, 150_000, "SMQ7 ABCDEF")
    (t,) = await txns(sessionmaker, c["fid"])
    assert t.processed_at is None and t.match_status == "unmatched"
    later = utcnow() + timedelta(seconds=10)
    assert await retry_bank_reconcile(sessionmaker, now=later) == {
        "processed": 0,
        "deferred": 1,
        "failed": 0,
    }
    # The intent commits late (race) → next retry matches.
    async with sessionmaker() as s:
        s.add(
            PaymentIntent(
                fund_id=u(c["fid"]),
                user_id=u(c["tk"]["id"]),
                amount=150_000,
                code="ABCDEF",
                transfer_content="SMQ7 ABCDEF",
                allocations={str(c["t11"]): 150_000},
                status="pending",
                expires_at=utcnow() + timedelta(minutes=15),
            )
        )
        await s.commit()
    out = await retry_bank_reconcile(sessionmaker, now=later)
    assert out["processed"] == 1
    (t,) = await txns(sessionmaker, c["fid"])
    assert t.match_status == "matched" and t.attempts == 2
    # Another unknown code: after 3 attempts it lands in the queue.
    await webhook(client, 50_000, "SMQ7 ZZZZZZ")
    for _ in range(3):
        await retry_bank_reconcile(sessionmaker, now=utcnow() + timedelta(seconds=10))
    t2 = (await txns(sessionmaker, c["fid"]))[-1]
    assert (t2.match_status, t2.flags, t2.attempts) == ("unmatched", ["no_code"], 3)
    assert t2.processed_at is not None
    assert await retry_bank_reconcile(sessionmaker, now=utcnow() + timedelta(seconds=10)) == {
        "processed": 0,
        "deferred": 0,
        "failed": 0,
    }
    await check_invariants(sessionmaker, c["fid"])


async def test_duplicate_ambiguous_out_cancelled(client, sessionmaker):
    """A5 duplicate payment → credit + flag; A6 two codes → ambiguous; A7 money out;
    A8 cancelled intent still credits the payer and offsets FIFO."""
    c = await fund_club(sessionmaker, balance=500_000)
    pi = await _paid_intent(client, c)
    await webhook(client, 150_000, pi["transfer_content"])
    later = utcnow() + timedelta(minutes=5)
    await webhook(client, 150_000, pi["transfer_content"], booked_at=later)
    t = (await txns(sessionmaker, c["fid"]))[-1]
    assert t.match_status == "matched" and t.flags == ["duplicate"]
    assert (await intent_row(sessionmaker, pi["id"])).status == "paid"
    async with sessionmaker() as s:
        assert await LedgerService(s).credit_of(u(c["fid"]), u(c["tk"]["id"])) == 150_000
    assert len(await events(sessionmaker, "fund.topup_duplicate")) == 1
    # A6: two existing codes in one content.
    a = (await create_intent(client, c["mq"]["h"], c["fid"], 50_000)).json()
    b = (await create_intent(client, c["vd"]["h"], c["fid"], 50_000)).json()
    await webhook(client, 50_000, f"{a['transfer_content']} {b['transfer_content']}")
    t = (await txns(sessionmaker, c["fid"]))[-1]
    assert (t.match_status, t.flags, t.entry_id) == ("unmatched", ["ambiguous"], None)
    # A7: money out is never booked automatically.
    await webhook(client, -1_240_000, "CK mua cau AS40")
    t = (await txns(sessionmaker, c["fid"]))[-1]
    assert (t.match_status, t.direction, t.entry_id) == ("unmatched", "out", None)
    # A8: Văn Đức cancelled but paid with the old QR; he owes 100.000 → offset.
    vd_charge = await add_charge(sessionmaker, c["fid"], c["vd"]["id"], 100_000)
    await client.post(f"{API}/payment-intents/{b['id']}/cancel", headers=c["vd"]["h"])
    await webhook(client, 50_000, b["transfer_content"])
    t = (await txns(sessionmaker, c["fid"]))[-1]
    assert (t.match_status, t.user_id, t.flags) == ("matched", u(c["vd"]["id"]), ["cancelled_paid"])
    assert (await intent_row(sessionmaker, b["id"])).status == "cancelled"
    async with sessionmaker() as s:
        ch = await s.get(Charge, vd_charge)
        assert (ch.status, ch.paid_amount) == ("partially_paid", 50_000)
    f = await fund_row(sessionmaker, c["fid"])
    assert f.balance_cache == 500_000 + 150_000 + 150_000 + 50_000
    await check_invariants(sessionmaker, c["fid"])


async def test_soft_duplicate_flag(client, sessionmaker):
    """EC-02: same amount + content within 60 s under another id → suspected_duplicate."""
    c = await fund_club(sessionmaker)
    pi = await _paid_intent(client, c)
    at = utcnow()
    await webhook(client, 150_000, pi["transfer_content"], txn_id="a-1", booked_at=at)
    await webhook(
        client, 150_000, pi["transfer_content"], txn_id="b-1", booked_at=at + timedelta(seconds=30)
    )
    first, second = await txns(sessionmaker, c["fid"])
    assert "suspected_duplicate" not in first.flags
    assert set(second.flags) == {"suspected_duplicate", "duplicate"}
    assert second.match_status == "matched"  # still booked (BR-08-11)
    await check_invariants(sessionmaker, c["fid"])


async def test_inline_failure_retried(client, sessionmaker, monkeypatch):
    """E2: processing fails after the row is stored → 200 anyway, the retry job books it."""
    c = await fund_club(sessionmaker)
    pi = await _paid_intent(client, c)
    real = ReconciliationService.process

    async def boom(self, txn_id):
        raise RuntimeError("db hiccup")

    monkeypatch.setattr(ReconciliationService, "process", boom)
    r = await webhook(client, 150_000, pi["transfer_content"])
    assert r.status_code == 200 and r.json()["accepted"]
    (t,) = await txns(sessionmaker, c["fid"])
    assert t.processed_at is None
    # Too fresh for the job (5 s), then failing again counts the attempt.
    assert (await retry_bank_reconcile(sessionmaker))["processed"] == 0
    assert (await retry_bank_reconcile(sessionmaker, now=utcnow() + timedelta(seconds=6))) == {
        "processed": 0,
        "deferred": 0,
        "failed": 1,
    }
    monkeypatch.setattr(ReconciliationService, "process", real)
    out = await retry_bank_reconcile(sessionmaker, now=utcnow() + timedelta(seconds=6))
    assert out["processed"] == 1
    (t,) = await txns(sessionmaker, c["fid"])
    assert (t.match_status, t.attempts) == ("matched", 2)
    assert (await intent_row(sessionmaker, pi["id"])).status == "paid"
    # Processing twice changes nothing.
    async with sessionmaker() as s:
        assert await ReconciliationService(s).process(t.id) == "skipped"
    await check_invariants(sessionmaker, c["fid"])


async def test_payment_lifts_restriction(client, sessionmaker):
    """UC-08-03 step 6: standing is re-evaluated after the money is booked."""
    c = await fund_club(sessionmaker)
    extra = await add_charge(
        sessionmaker, c["fid"], c["tk"]["id"], 200_000, title="Phạt", period=None
    )
    await set_standing(sessionmaker, c["club_id"], c["tk"]["id"], "restricted")
    pi = (
        await create_intent(
            client, c["tk"]["h"], c["fid"], 350_000, {c["t11"]: 150_000, extra: 200_000}
        )
    ).json()
    await webhook(client, 350_000, pi["transfer_content"])
    async with sessionmaker() as s:
        m = await s.scalar(select(ClubMember).where(ClubMember.user_id == u(c["tk"]["id"])))
        assert m.standing == "good"
    await check_invariants(sessionmaker, c["fid"])


# ================================================================ UC-08-04
async def test_manual_assign_canon(client, sessionmaker, sms):
    """KB1: Lan Ngọc gives an unmatched 200.000 to Minh Quân (step-up) → manual + topup +
    audit. KB2: assigning again → 409. Queue shows suggestions."""
    c = await fund_club(sessionmaker, balance=1_000_000)
    mq_t11 = await add_charge(sessionmaker, c["fid"], c["mq"]["id"], 150_000)
    pi = (await create_intent(client, c["mq"]["h"], c["fid"], 200_000)).json()
    await webhook(client, 200_000, "MINH QUAN chuyen tien")
    q = await client.get(
        f"{API}/funds/{c['fid']}/bank-transactions?match_status=unmatched", headers=c["tq"]["h"]
    )
    assert q.status_code == 200, q.text
    (row,) = q.json()["items"]
    assert row["amount"] == 200_000 and row["processed"] and row["flags"] == ["no_code"]
    assert [s["intent_id"] for s in row["suggestions"]] == [pi["id"]]
    assert row["suggestions"][0]["user_name"]
    r = await client.get(f"{API}/funds/{c['fid']}/bank-transactions", headers=c["tk"]["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    url = f"{API}/bank-transactions/{row['id']}/assign"
    body = {"user_id": c["mq"]["id"], "allocations": {str(mq_t11): 150_000}, "note": "MQ báo"}
    r = await client.post(url, headers=c["tq"]["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await client.post(url, headers=c["tk"]["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    # E2 / E4.
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=h, json={**body, "allocations": {str(mq_t11): 250_000}})
    assert r.status_code == 422 and r.json()["code"] == "CHARGE_NOT_OPEN"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    second = await add_charge(
        sessionmaker, c["fid"], c["mq"]["id"], 100_000, title="Phạt", period=None
    )
    r = await client.post(
        url,
        headers=h,
        json={**body, "allocations": {str(mq_t11): 150_000, str(second): 100_000}},
    )
    assert r.status_code == 422 and r.json()["code"] == "ALLOCATION_EXCEEDS_AMOUNT"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(
        url, headers=h, json={**body, "user_id": c["tq"]["id"], "allocations": {}}
    )
    assert r.status_code == 403 and r.json()["code"] == "SELF_CONFIRM_FORBIDDEN"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=h, json=body)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["bank_transaction"]["match_status"] == "manual"
    assert j["applied"] == {str(mq_t11): 150_000} and j["to_credit"] == 50_000
    assert j["credit_applied"] == {str(second): 50_000}  # FIFO of the 50.000 rest
    async with sessionmaker() as s:
        e = await s.get(JournalEntry, u(j["entry_id"]))
        assert (e.kind, e.ref_type, e.created_by) == ("topup", "bank_transaction", u(c["tq"]["id"]))
        t = await s.get(BankTransaction, u(row["id"]))
        assert (t.assigned_by, t.note, t.user_id) == (u(c["tq"]["id"]), "MQ báo", u(c["mq"]["id"]))
    assert "payment.manual_confirm" in await audit_actions(sessionmaker, c["club_id"])
    assert (await fund_row(sessionmaker, c["fid"])).balance_cache == 1_200_000
    # KB2: already assigned.
    h = await with_step_up(client, sms, c["cn"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=h, json=body)
    assert r.status_code == 409 and r.json()["code"] == "BANK_TXN_ALREADY_MATCHED"
    await check_invariants(sessionmaker, c["fid"])


async def test_income_other_and_ignore(client, sessionmaker, sms):
    """A3: "Thu khác" → Dr bank / Cr income_other; a test webhook is ignored with a reason."""
    c = await fund_club(sessionmaker)
    await webhook(client, 500_000, "TAI TRO GIAI NOI BO")
    await webhook(client, 10_000, "test webhook")
    await webhook(client, -20_000, "phi SMS")
    sponsor, test_txn, out_txn = await txns(sessionmaker, c["fid"])
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(
        f"{API}/bank-transactions/{sponsor.id}/assign",
        headers=h,
        json={"income_other": True, "note": "Tài trợ giải"},
    )
    assert r.status_code == 200, r.text
    async with sessionmaker() as s:
        lines = sorted(
            (a.type, v) for a, v in await LedgerService(s).lines_of(u(r.json()["entry_id"]))
        )
        assert lines == [("bank", 500_000), ("income_other", -500_000)]
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(
        f"{API}/bank-transactions/{out_txn.id}/assign",
        headers=h,
        json={"user_id": c["mq"]["id"], "note": "x"},
    )
    assert r.status_code == 409 and r.json()["code"] == "BANK_TXN_NOT_INCOMING"
    url = f"{API}/bank-transactions/{test_txn.id}/ignore"
    r = await client.post(url, headers=c["tq"]["h"], json={"reason": "Webhook thử"})
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=h, json={"reason": "Webhook thử"})
    assert r.status_code == 200 and r.json()["match_status"] == "ignored"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=h, json={"reason": "Webhook thử"})
    assert r.status_code == 409 and r.json()["code"] == "BANK_TXN_ALREADY_MATCHED"
    actions = await audit_actions(sessionmaker, c["club_id"])
    assert {"payment.manual_confirm", "payment.ignore"} <= set(actions)
    q = (
        await client.get(
            f"{API}/funds/{c['fid']}/bank-transactions?match_status=ignored&limit=1",
            headers=c["cn"]["h"],
        )
    ).json()
    assert [x["id"] for x in q["items"]] == [str(test_txn.id)] and q["next_cursor"] is None
    # Pagination over all three.
    seen, cursor = [], None
    while True:
        qs = f"?limit=1&cursor={cursor}" if cursor else "?limit=1"
        p = (
            await client.get(f"{API}/funds/{c['fid']}/bank-transactions{qs}", headers=c["cn"]["h"])
        ).json()
        seen += [x["id"] for x in p["items"]]
        cursor = p["next_cursor"]
        if not cursor:
            break
    assert len(seen) == 3 and len(set(seen)) == 3
    assert (await fund_row(sessionmaker, c["fid"])).balance_cache == 500_000
    await check_invariants(sessionmaker, c["fid"])


async def test_manual_receipt(client, sessionmaker, sms):
    """A1: cash paid in by Tuấn Kiệt, recorded by Lan Ngọc with proof."""
    c = await fund_club(sessionmaker, provider=None)
    url = f"{API}/funds/{c['fid']}/manual-receipts"
    body = {
        "user_id": c["tk"]["id"],
        "amount": 150_000,
        "booked_at": utcnow().isoformat(),
        "allocations": {str(c["t11"]): 150_000},
        "note": "Nộp tiền mặt, đã gửi vào TK CLB",
    }
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=idem(h), json=body)
    assert r.status_code == 422 and r.json()["code"] == "PROOF_REQUIRED"
    body["proof_media_id"] = "11111111-2222-3333-4444-555555555555"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=idem(h), json={**body, "user_id": c["tq"]["id"]})
    assert r.status_code == 403 and r.json()["code"] == "SELF_CONFIRM_FORBIDDEN"
    h = await with_step_up(client, sms, c["tq"]["h"], "fund.payment.confirm")
    r = await client.post(url, headers=idem(h, "mr-1"), json=body)
    assert r.status_code == 201, r.text
    j = r.json()
    t = j["bank_transaction"]
    assert (t["provider"], t["match_status"], t["proof_media_id"]) == (
        "manual",
        "manual",
        body["proof_media_id"],
    )
    async with sessionmaker() as s:
        row = await s.get(BankTransaction, u(t["id"]))
        assert row.provider_txn_id.startswith("manual:")
        assert (await s.get(Charge, c["t11"])).status == "paid"
    # Replay returns the same receipt, no second entry.
    r2 = await client.post(url, headers=idem(h, "mr-1"), json=body)
    assert r2.status_code == 201 and r2.json()["entry_id"] == j["entry_id"]
    async with sessionmaker() as s:
        n = await s.scalar(
            select(func.count()).select_from(JournalEntry).where(JournalEntry.kind == "topup")
        )
        assert n == 1
    # Receipt shows on the public ledger.
    led = (await client.get(f"{API}/funds/{c['fid']}/ledger", headers=c["mq"]["h"])).json()
    assert led["items"][0]["has_receipt"] and led["items"][0]["amount"] == 150_000
    assert "payment.manual_receipt" in await audit_actions(sessionmaker, c["club_id"])
    await check_invariants(sessionmaker, c["fid"])
