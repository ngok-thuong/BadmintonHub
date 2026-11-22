"""F08 core: fund per club, ledger triggers, receipts + FIFO credit, standing, session holds
(BR-05-20…22) and settlement (F05 UC-05-10, F08 T5/T7')."""

from datetime import date, timedelta

import pytest
from sqlalchemy import select, text
from sqlalchemy.exc import DBAPIError

from app.core.db import utcnow
from app.models import Charge, ClubMember, Fund, FundHold, JournalEntry, Session
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.ledger import LedgerService
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import add_charge, check_invariants, fund_row, link_bank, u
from tests.test_clubs_helpers import create_club, step_up
from tests.test_sessions_core import CANON_EXPENSES
from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues, set_session

API = "/api/v1"


async def test_club_gets_a_fund_and_overview(client, sessionmaker, sms):
    cn = await fast_user(sessionmaker, "Minh Hoàng", 1500)
    club = await create_club(client, cn["h"])
    r = await client.get(f"{API}/clubs/{club['id']}/fund", headers=cn["h"])
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["bank_linked"] is False and j["bank"] is None
    assert (j["balance"], j["held"], j["available"]) == (0, 0, 0)
    assert j["caps"]["update_account"] and j["caps"]["approve_expense"]
    outsider = await fast_user(sessionmaker, "Người Ngoài")
    r = await client.get(f"{API}/clubs/{club['id']}/fund", headers=outsider["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"

    # Link the CANON account (L2 step-up) — prefix, mask, webhook secret shown once.
    body = {
        "bank_code": "ICB",
        "account_no": "108822468012",
        "account_holder": "clb smashers q7",
        "transfer_prefix": "SMQ7",
        "webhook_provider": "casso",
    }
    url = f"{API}/clubs/{club['id']}/fund/bank-account"
    r = await client.put(url, headers=cn["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, cn["h"], "fund.account.update")
    r = await client.put(url, headers={**cn["h"], "X-Step-Up-Token": tok}, json=body)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["webhook_secret"] and j["webhook_url"] == "/api/v1/webhooks/bank/casso"
    f = j["fund"]
    assert f["bank_linked"] and f["transfer_prefix"] == "SMQ7"
    assert f["bank"] == {
        "bank_code": "ICB",
        "bank_name": "VietinBank",
        "account_masked": "•••• 8012",
        "account_holder": "CLB SMASHERS Q7",
        "account_no": "108822468012",
    }
    # A member cannot link; T13 opening balance once.
    m = await fast_user(sessionmaker, "Văn Đức")
    await add_to_club(sessionmaker, club["id"], m["id"])
    r = await client.put(url, headers=m["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    ob = f"{API}/funds/{f['id']}/opening-balance"
    tok = await step_up(client, sms, cn["h"], "fund.opening_balance")
    r = await client.post(
        ob, headers={**cn["h"], "X-Step-Up-Token": tok}, json={"amount": 3_300_000}
    )
    assert r.status_code == 200, r.text
    assert r.json()["balance"] == 3_300_000 and r.json()["opening_balance_set"]
    tok = await step_up(client, sms, cn["h"], "fund.opening_balance")
    r = await client.post(ob, headers={**cn["h"], "X-Step-Up-Token": tok}, json={"amount": 1})
    assert r.status_code == 409 and r.json()["code"] == "OPENING_BALANCE_ALREADY_SET"
    # Ledger: one +3.300.000 row, visible to a plain member; no account number in it.
    r = await client.get(f"{API}/funds/{f['id']}/ledger", headers=m["h"])
    rows = r.json()["items"]
    assert [(x["kind"], x["amount"]) for x in rows] == [("opening_balance", 3_300_000)]
    detail = (await client.get(f"{API}/journal-entries/{rows[0]['id']}", headers=m["h"])).json()
    assert sorted(p["account_type"] for p in detail["postings"]) == ["bank", "equity"]
    await check_invariants(sessionmaker, f["id"])


async def test_ledger_triggers_reject_unbalanced_and_edits(sessionmaker):
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    fid = await link_bank(sessionmaker, club_id, balance=100_000)
    async with sessionmaker() as s:
        with pytest.raises(DBAPIError, match="LEDGER_IMMUTABLE"):
            await s.execute(text("UPDATE postings SET amount = amount + 1"))
    async with sessionmaker() as s:
        with pytest.raises(DBAPIError, match="LEDGER_IMMUTABLE"):
            await s.execute(text("DELETE FROM journal_entries"))
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        bank = await ledger.bank(fid)
        with pytest.raises(ValueError, match="unbalanced"):
            await ledger.post(f, "adjust", [(bank, 10), (await ledger.account(fid, "equity"), -9)])
        # Bypassing the service: the deferred trigger refuses the commit (I-05).
        e = JournalEntry(fund_id=fid, kind="adjust")
        s.add(e)
        await s.flush()
        await s.execute(
            text(
                "INSERT INTO postings (id, entry_id, account_id, amount) VALUES "
                "(gen_random_uuid(), :e, :a, 5)"
            ).bindparams(e=e.id, a=bank)
        )
        with pytest.raises(DBAPIError, match="LEDGER_UNBALANCED"):
            await s.commit()
    assert (await fund_row(sessionmaker, fid)).balance_cache == 100_000
    await check_invariants(sessionmaker, fid)


async def test_receipt_allocations_credit_and_fifo(sessionmaker):
    """T1/T2/T3/T6 + BR-08-12: allocations first, excess to prepaid credit, FIFO offset."""
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    hn = await fast_user(sessionmaker, "Hải Nam")
    club_id = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club_id, hn["id"])
    fid = await link_bank(sessionmaker, club_id)
    t10 = await add_charge(
        sessionmaker,
        fid,
        hn["id"],
        150_000,
        title="Quỹ T10",
        period="2026-10",
        due=date(2026, 10, 25),
    )
    t11 = await add_charge(sessionmaker, fid, hn["id"], 150_000)
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        charges = ChargeService(s, ledger)
        f = await ledger.fund(fid, lock=True)
        # 200.000 for T11 only: 150.000 pays T11, 50.000 → credit → FIFO pays part of T10.
        rec = await charges.receive(
            f,
            u(hn["id"]),
            200_000,
            {str(t11): 150_000},
            ref_type="test",
            ref_id=None,
            memo="SMQ7 TEST01",
        )
        assert rec.applied == {str(t11): 150_000} and rec.to_credit == 50_000
        assert rec.credit_applied == {str(t10): 50_000}
        await s.commit()
    async with sessionmaker() as s:
        c10, c11 = await s.get(Charge, t10), await s.get(Charge, t11)
        assert (c11.status, c11.paid_amount) == ("paid", 150_000)
        assert (c10.status, c10.outstanding) == ("partially_paid", 100_000)
        ledger = LedgerService(s)
        assert await ledger.credit_of(fid, u(hn["id"])) == 0
        f = await s.get(Fund, fid)
        assert f.balance_cache == 200_000
        # Prepaid with nothing open (T3) stays as credit; a later charge eats it.
        f = await ledger.fund(fid, lock=True)
        charges = ChargeService(s, ledger)
        await charges.receive(f, u(hn["id"]), 165_000, None, ref_type="test", ref_id=None, memo="x")
        assert await ledger.credit_of(fid, u(hn["id"])) == 65_000
        c = await charges.create(
            f, u(hn["id"]), "session_fee", "Buổi 19/11", 75_000, date(2026, 11, 22)
        )
        assert await charges.apply_credit(f, u(hn["id"])) == {str(c.id): 65_000}
        assert c.outstanding == 10_000 and await charges.debt(fid, u(hn["id"])) == 10_000
        await s.commit()
    await check_invariants(sessionmaker, fid)


async def test_standing_rule(sessionmaker):
    """BR-08-31 / UC-08-09 KB1–KB2: > 300.000 or > 2 months overdue → restricted."""
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    qa = await fast_user(sessionmaker, "Lê Quốc Anh")
    club_id = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club_id, qa["id"])
    fid = await link_bank(sessionmaker, club_id)
    today = date(2026, 11, 19)
    await add_charge(sessionmaker, fid, qa["id"], 150_000, period="2026-10", due=date(2026, 10, 25))
    await add_charge(sessionmaker, fid, qa["id"], 150_000, due=date(2026, 11, 25))

    async def standing() -> str | None:
        async with sessionmaker() as s:
            f = await s.get(Fund, fid)
            st = await StandingService(s).evaluate(f, u(qa["id"]), today=today)
            await s.commit()
            return st

    assert await standing() == "good"  # exactly 300.000 and 25 days overdue
    await add_charge(
        sessionmaker,
        fid,
        qa["id"],
        50_000,
        kind="session_fee",
        title="Buổi 12/11",
        period="2026-11",
        due=date(2026, 11, 15),
    )
    assert await standing() == "restricted"  # 350.000 > 300.000
    async with sessionmaker() as s:
        m = await s.scalar(select(ClubMember).where(ClubMember.user_id == u(qa["id"])))
        assert m.standing == "restricted"
    # Overdue more than 2 months, small debt → restricted too.
    other = await fast_user(sessionmaker, "Văn Đức")
    await add_to_club(sessionmaker, club_id, other["id"])
    await add_charge(
        sessionmaker, fid, other["id"], 20_000, period="2026-08", due=date(2026, 8, 25)
    )
    async with sessionmaker() as s:
        f = await s.get(Fund, fid)
        assert await StandingService(s).evaluate(f, u(other["id"]), today=today) == "restricted"
        await s.commit()


async def _session_club(client, sm, balance: int):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    tq = await fast_user(sm, "Lan Ngọc", 1350)
    await add_to_club(sm, club_id, tq["id"], role="treasurer")
    bcm = await fast_user(sm, "Tuấn Kiệt", 1350)
    await add_to_club(sm, club_id, bcm["id"], role="pro_committee")
    fid = await link_bank(sm, club_id, balance=balance)
    return club_id, fid, cn, tq, bcm


async def test_session_hold_lifecycle(client, sessionmaker):
    """BR-05-20…22, CANON: 3.300.000 − 670.000 held = 2.630.000 available."""
    club_id, fid, cn, _, bcm = await _session_club(client, sessionmaker, 3_300_000)
    j = await new_session(
        client, sessionmaker, bcm["h"], club_id, expenses=CANON_EXPENSES, fund_subsidy=150_000
    )
    o = (await client.get(f"{API}/clubs/{club_id}/fund", headers=cn["h"])).json()
    assert (o["balance"], o["held"], o["available"]) == (3_300_000, 670_000, 2_630_000)
    holds = (await client.get(f"{API}/funds/{fid}/holds", headers=cn["h"])).json()
    assert [(h["amount"], h["label"]) for h in holds] == [(670_000, j["title"])]
    # Changing costs replaces the hold (old one released, never updated in place).
    url = f"{API}/sessions/{j['id']}/expenses"
    r = await client.put(
        url, headers=bcm["h"], json={"items": CANON_EXPENSES[:1], "fund_subsidy": 0}
    )
    assert r.status_code == 200, r.text
    async with sessionmaker() as s:
        rows = (
            await s.execute(select(FundHold.amount, FundHold.status).order_by(FundHold.created_at))
        ).all()
        assert rows == [(670_000, "released"), (480_000, "active")]
    # Too big for what is available → 409 and nothing changes.
    big = [{"category": "court", "label": "Giải", "amount": 3_400_000}]  # +2.920.000 > 2.820.000
    r = await client.put(url, headers=bcm["h"], json={"items": big, "fund_subsidy": 0})
    assert r.status_code == 409 and r.json()["code"] == "FUND_INSUFFICIENT_AVAILABLE"
    assert (await fund_row(sessionmaker, fid)).held_cache == 480_000
    r = await client.post(
        f"{API}/sessions/{j['id']}/cancel", headers=bcm["h"], json={"reason": "Mưa"}
    )
    assert r.status_code == 200, r.text
    assert (await fund_row(sessionmaker, fid)).held_cache == 0
    # A one-off session larger than the available balance cannot be created.
    r = await client.post(
        f"{API}/clubs/{club_id}/sessions",
        headers=bcm["h"],
        json={
            "title": "Giải nội bộ",
            "venue_id": j["venue"]["id"],
            "court_ids": [c["id"] for c in j["courts"]],
            "start_at": (utcnow() + timedelta(days=2)).isoformat(),
            "end_at": (utcnow() + timedelta(days=2, hours=2)).isoformat(),
            "expenses": [{"category": "court", "label": "Sân", "amount": 5_000_000}],
        },
    )
    assert r.status_code == 409 and r.json()["code"] == "FUND_INSUFFICIENT_AVAILABLE"
    await check_invariants(sessionmaker, fid)


async def test_settle_session_canon(client, sessionmaker, sms):
    """UC-05-10 KB1–KB3: 7 checked in × 75.000, 670.000 paid out, hold consumed, credit used."""
    club_id, fid, cn, tq, bcm = await _session_club(client, sessionmaker, 3_300_000)
    j = await new_session(
        client, sessionmaker, bcm["h"], club_id, expenses=CANON_EXPENSES, fund_subsidy=150_000
    )
    sid = j["id"]
    players = [await fast_user(sessionmaker, f"Người {i}") for i in range(7)]
    regs = []
    for p in players:
        await add_to_club(sessionmaker, club_id, p["id"])
        regs.append((await register(client, p["h"], sid)).json())
    no_show = await fast_user(sessionmaker, "Văn Đức")
    await add_to_club(sessionmaker, club_id, no_show["id"])
    assert (await register(client, no_show["h"], sid)).status_code == 201
    # Minh Quân (players[0]) prepaid 100.000 earlier.
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        await ChargeService(s, ledger).receive(
            f, u(players[0]["id"]), 100_000, None, ref_type="test", ref_id=None, memo="trả trước"
        )
        await s.commit()
    await set_session(
        sessionmaker,
        sid,
        start_at=utcnow() + timedelta(minutes=20),
        end_at=utcnow() + timedelta(hours=2),
        registration_closes_at=utcnow(),
    )
    for reg in regs:
        r = await client.post(
            f"{API}/sessions/{sid}/registrations/{reg['id']}/check-in", headers=bcm["h"]
        )
        assert r.status_code == 200, r.text
    url = f"{API}/sessions/{sid}/settle"
    idem = {"Idempotency-Key": "settle-1"}
    # Not finished yet.
    tok = await step_up(client, sms, tq["h"], "session.settle")
    r = await client.post(url, headers={**tq["h"], **idem, "X-Step-Up-Token": tok}, json={})
    assert r.status_code == 409 and r.json()["code"] == "SESSION_NOT_FINISHED"
    await set_session(
        sessionmaker,
        sid,
        start_at=utcnow() - timedelta(hours=3),
        end_at=utcnow() - timedelta(hours=1),
    )
    r = await client.post(f"{API}/sessions/{sid}/finish", headers=bcm["h"])
    assert r.status_code in (200, 409), r.text
    # BCM cannot settle (session.settle is CN/TQ).
    r = await client.post(url, headers={**bcm["h"], "Idempotency-Key": "b"}, json={})
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(url, headers={**tq["h"], "Idempotency-Key": "settle-2"}, json={})
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    tok = await step_up(client, sms, tq["h"], "session.settle")
    r = await client.post(
        url, headers={**tq["h"], "Idempotency-Key": "settle-3", "X-Step-Up-Token": tok}, json={}
    )
    assert r.status_code == 200, r.text
    out = r.json()
    assert (out["total"], out["per_head"], out["chargeable_count"]) == (670_000, 75_000, 7)
    fees = [c for c in out["charges"] if c["kind"] == "session_fee"]
    penalties = [c for c in out["charges"] if c["kind"] == "session_penalty"]
    assert len(fees) == 7 and all(c["amount"] == 75_000 for c in fees)
    assert [c["user_id"] for c in penalties] == [no_show["id"]]  # BR-05-18
    mq = next(c for c in fees if c["user_id"] == players[0]["id"])
    assert (mq["paid_from_credit"], mq["outstanding"]) == (75_000, 0)
    # Replaying the same key returns the same result; a new key is refused.
    r2 = await client.post(
        url, headers={**tq["h"], "Idempotency-Key": "settle-3", "X-Step-Up-Token": tok}, json={}
    )
    assert r2.status_code == 200 and r2.json() == out
    tok = await step_up(client, sms, tq["h"], "session.settle")
    r = await client.post(
        url, headers={**tq["h"], "Idempotency-Key": "settle-4", "X-Step-Up-Token": tok}, json={}
    )
    assert r.status_code == 409 and r.json()["code"] == "SESSION_ALREADY_SETTLED"
    # Fund: 3.300.000 + 100.000 prepaid − 670.000 = 2.730.000, nothing held; credit left 25.000.
    f = await fund_row(sessionmaker, fid)
    assert (f.balance_cache, f.held_cache) == (2_730_000, 0)
    async with sessionmaker() as s:
        assert await LedgerService(s).credit_of(fid, u(players[0]["id"])) == 25_000
        assert (await s.get(Session, u(sid))).status == "settled"
        hold = await s.scalar(select(FundHold).where(FundHold.session_id == u(sid)))
        assert hold.status == "consumed"
    ledger = (
        await client.get(f"{API}/funds/{fid}/ledger?type=out", headers=players[1]["h"])
    ).json()
    assert [(x["kind"], x["amount"]) for x in ledger["items"]] == [("expense_payout", -670_000)]
    me = (await client.get(f"{API}/clubs/{club_id}/fund", headers=players[1]["h"])).json()["me"]
    assert me == {"debt": 75_000, "credit": 0, "standing": "good", "open_charges": 1}
    ch = (
        await client.get(f"{API}/funds/{fid}/charges?open_only=true", headers=players[1]["h"])
    ).json()
    assert [(c["kind"], c["outstanding"]) for c in ch["items"]] == [("session_fee", 75_000)]
    r = await client.get(
        f"{API}/funds/{fid}/charges?user_id={players[2]['id']}", headers=players[1]["h"]
    )
    assert r.status_code == 403
    await check_invariants(sessionmaker, fid)


async def test_settle_skips_costs_paid_by_linked_expense(client, sessionmaker, sms):
    """UC-08-07 A1: the court (480.000) was paid through a request linked to the session;
    settlement only books the remaining 190.000 out of the bank."""
    from app.models import ExpenseRequest

    club_id, fid, cn, tq, bcm = await _session_club(client, sessionmaker, 3_300_000)
    j = await new_session(client, sessionmaker, bcm["h"], club_id, expenses=CANON_EXPENSES)
    sid = j["id"]
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        er = ExpenseRequest(
            fund_id=fid,
            code="EXP-1001",
            title="Tiền sân",
            category="court",
            amount=480_000,
            requested_by=u(bcm["id"]),
            required_approvals=1,
            status="paid",
            session_id=u(sid),
        )
        s.add(er)
        await s.flush()
        await ledger.post(
            f,
            "expense_payout",
            [
                (await ledger.account(fid, "expense", None, "court"), 480_000),
                (await ledger.bank(fid), -480_000),
            ],
            ref_type="expense_request",
            ref_id=er.id,
        )
        hold = await ledger.active_hold(session_id=u(sid))
        await ledger.close_hold(f, hold, "consumed")
        await s.commit()
    p = await fast_user(sessionmaker, "Người 1")
    await add_to_club(sessionmaker, club_id, p["id"])
    reg = (await register(client, p["h"], sid)).json()
    await set_session(
        sessionmaker,
        sid,
        start_at=utcnow() + timedelta(minutes=20),
        registration_closes_at=utcnow(),
    )
    await client.post(f"{API}/sessions/{sid}/registrations/{reg['id']}/check-in", headers=bcm["h"])
    await set_session(
        sessionmaker,
        sid,
        start_at=utcnow() - timedelta(hours=3),
        end_at=utcnow() - timedelta(hours=1),
    )
    await client.post(f"{API}/sessions/{sid}/finish", headers=bcm["h"])
    tok = await step_up(client, sms, tq["h"], "session.settle")
    r = await client.post(
        f"{API}/sessions/{sid}/settle",
        headers={**tq["h"], "Idempotency-Key": "s1", "X-Step-Up-Token": tok},
        json={},
    )
    assert r.status_code == 200, r.text
    assert r.json()["per_head"] == 670_000  # one player carries the whole cost
    f = await fund_row(sessionmaker, fid)
    assert (f.balance_cache, f.held_cache) == (3_300_000 - 670_000, 0)
    await check_invariants(sessionmaker, fid)
