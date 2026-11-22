"""F08 UC-08-08 (monthly dues), UC-08-09 (debts, reminders, standing job) + fund jobs."""

from datetime import UTC, date, datetime, timedelta

from sqlalchemy import func, select, update

from app.models import Charge, Club, ClubMember, ExpenseRequest, Fund, FundHold, OutboxEvent
from app.services.fund.charges import ChargeService
from app.services.fund.debts import auto_remind_due
from app.services.fund.ledger import LedgerService
from app.workers.jobs.fund import (
    debt_auto_remind,
    debt_evaluate_standing,
    dues_generate,
    expense_ttl,
)
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import add_charge, check_invariants, fund_row, link_bank, u
from tests.test_fund_expenses import approve, canon_club, create, events
from tests.test_sessions_helpers import fast_user, idem

API = "/api/v1"
# 00:05 01/12/2026 Asia/Ho_Chi_Minh = 17:05 30/11 UTC.
DEC_1_0005 = datetime(2026, 11, 30, 17, 5, tzinfo=UTC)


async def set_monthly_dues(sm, club_id, amount: int) -> None:
    async with sm() as s:
        await s.execute(update(Club).where(Club.id == u(club_id)).values(monthly_dues=amount))
        await s.commit()


async def test_dues_job_canon(client, sessionmaker):
    """UC-08-08 KB1 (24 × 150.000, due 25/12, bank unchanged), KB2 (re-run), KB3 (credit)."""
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    members = [await fast_user(sessionmaker, f"Thành viên {i}") for i in range(23)]
    for m in members:
        await add_to_club(sessionmaker, club_id, m["id"])
    tk = members[0]
    left = await fast_user(sessionmaker, "Đã Rời")
    await add_to_club(sessionmaker, club_id, left["id"])
    async with sessionmaker() as s:
        await s.execute(
            update(ClubMember)
            .where(ClubMember.user_id == u(left["id"]))
            .values(status="left", left_at=DEC_1_0005)
        )
        await s.commit()
    await set_monthly_dues(sessionmaker, club_id, 150_000)
    fid = await link_bank(sessionmaker, club_id, balance=3_450_000)
    # A club whose fund is not linked yet gets nothing.
    other_cn = await fast_user(sessionmaker, "Chủ Nhiệm Khác")
    other = await make_club(sessionmaker, other_cn["id"], name="CLB Khác")
    await set_monthly_dues(sessionmaker, other, 100_000)
    # Tuấn Kiệt prepaid 65.000.
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        await ChargeService(s, ledger).receive(
            f, u(tk["id"]), 65_000, None, ref_type="test", ref_id=None, memo="trả trước"
        )
        await s.commit()
    # Not the dues day → nothing.
    assert await dues_generate(sessionmaker, now=DEC_1_0005 - timedelta(days=1)) == 0
    assert await dues_generate(sessionmaker, now=DEC_1_0005) == 24
    async with sessionmaker() as s:
        rows = list(
            (
                await s.scalars(
                    select(Charge).where(Charge.fund_id == fid, Charge.kind == "monthly_dues")
                )
            ).all()
        )
        assert len(rows) == 24 and sum(c.amount for c in rows) == 3_600_000
        assert {(c.period, c.due_date, c.title) for c in rows} == {
            ("2026-12", date(2026, 12, 25), "Quỹ tháng 12")
        }
        assert u(left["id"]) not in {c.user_id for c in rows}
        mine = next(c for c in rows if c.user_id == u(tk["id"]))
        assert (mine.status, mine.paid_amount, mine.outstanding) == (
            "partially_paid",
            65_000,
            85_000,
        )
        assert (
            await s.scalar(select(func.count()).select_from(Charge).where(Charge.fund_id != fid))
            == 0
        )
    assert (await fund_row(sessionmaker, fid)).balance_cache == 3_450_000 + 65_000
    assert len(await events(sessionmaker, "fund.dues_issued")) == 24
    # KB2: a re-run creates nothing.
    assert await dues_generate(sessionmaker, now=DEC_1_0005 + timedelta(minutes=3)) == 0
    # Overview progress "Quỹ tháng 12 · 0/24".
    async with sessionmaker() as s:
        n = await s.scalar(select(func.count()).select_from(Charge).where(Charge.fund_id == fid))
        assert n == 24
    await check_invariants(sessionmaker, fid)


async def test_manual_charges(client, sessionmaker):
    """UC-08-08 A2: the treasurer adds dues for a late joiner; CHARGE_ALREADY_EXISTS."""
    c = await canon_club(sessionmaker)
    fid, tq, vd = c["fid"], c["tq"], c["vd"]
    url = f"{API}/funds/{fid}/charges"
    b = {
        "user_ids": [vd["id"]],
        "kind": "monthly_dues",
        "title": "Quỹ tháng 11",
        "amount": 150_000,
        "period": "2026-11",
        "due_date": "2026-11-25",
    }
    r = await client.post(url, headers=vd["h"], json=b)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(url, headers=idem(tq["h"]), json=b)
    assert r.status_code == 201, r.text
    assert [(x["kind"], x["outstanding"], x["status"]) for x in r.json()] == [
        ("monthly_dues", 150_000, "open")
    ]
    r = await client.post(url, headers=tq["h"], json=b)
    assert r.status_code == 409 and r.json()["code"] == "CHARGE_ALREADY_EXISTS"
    r = await client.post(url, headers=tq["h"], json={**b, "period": None})
    assert r.status_code == 422
    outsider = await fast_user(sessionmaker, "Người Ngoài")
    r = await client.post(url, headers=tq["h"], json={**b, "user_ids": [outsider["id"]]})
    assert r.status_code == 422 and r.json()["code"] == "MEMBER_NOT_FOUND"
    r = await client.post(
        url,
        headers=tq["h"],
        json={
            **b,
            "kind": "other",
            "title": "Áo CLB",
            "amount": 200_000,
            "period": None,
            "user_ids": [vd["id"], c["tk"]["id"]],
        },
    )
    assert r.status_code == 201 and len(r.json()) == 2
    async with sessionmaker() as s:
        m = await s.scalar(select(ClubMember).where(ClubMember.user_id == u(vd["id"])))
        assert m.standing == "restricted"  # 350.000 > 300.000
    await check_invariants(sessionmaker, fid)


async def test_debts_and_reminders(client, sessionmaker):
    """UC-08-09 KB1 (Lê Quốc Anh 350.000 restricted, sorted list), KB3 (429), E2, A1, EC-03."""
    c = await canon_club(sessionmaker)
    fid, tq, vd, cn = c["fid"], c["tq"], c["vd"], c["cn"]
    qa = await fast_user(sessionmaker, "Lê Quốc Anh")
    await add_to_club(sessionmaker, c["club_id"], qa["id"])
    await add_charge(
        sessionmaker,
        fid,
        qa["id"],
        150_000,
        title="Quỹ T10",
        period="2026-10",
        due=date(2026, 10, 25),
    )
    await add_charge(sessionmaker, fid, qa["id"], 150_000)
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
    await add_charge(sessionmaker, fid, vd["id"], 150_000)
    gone = await fast_user(sessionmaker, "Hữu Tài")
    await add_to_club(sessionmaker, c["club_id"], gone["id"])
    await add_charge(sessionmaker, fid, gone["id"], 100_000)
    async with sessionmaker() as s:
        await s.execute(
            update(ClubMember).where(ClubMember.user_id == u(gone["id"])).values(status="left")
        )
        await s.commit()
    # Nightly standing job (00:10 VN 19/11).
    changed = await debt_evaluate_standing(
        sessionmaker, now=datetime(2026, 11, 18, 17, 10, tzinfo=UTC)
    )
    assert changed == 1
    url = f"{API}/funds/{fid}/debts"
    r = await client.get(url, headers=vd["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    rows = (await client.get(url, headers=tq["h"])).json()
    assert [(x["name"], x["debt"], x["standing"], x["left_club"]) for x in rows] == [
        ("Anh", 350_000, "restricted", False),
        ("Đức", 150_000, "good", False),
        ("Tài", 100_000, "good", True),
    ]
    assert rows[0]["oldest_due"] == "2026-10-25" and rows[0]["overdue"] is True
    assert rows[0]["open_charges"] == 3 and rows[0]["grace"] is None
    me = (await client.get(f"{API}/funds/{fid}/debts/me", headers=qa["h"])).json()
    assert (me["debt"], me["standing"], len(me["charges"])) == (350_000, "restricted", 3)
    # Reminders: rate limit 1 / member / 24 h; others still sent.
    rurl = f"{API}/funds/{fid}/reminders"
    r = await client.post(rurl, headers=vd["h"], json={"user_ids": [qa["id"]]})
    assert r.status_code == 403
    r = await client.post(rurl, headers=tq["h"], json={"user_ids": [qa["id"]]})
    assert r.status_code == 200 and r.json() == {"sent": [qa["id"]], "skipped": []}
    r = await client.post(rurl, headers=cn["h"], json={"user_ids": [qa["id"]]})
    assert r.status_code == 429 and r.json()["code"] == "REMINDER_RATE_LIMITED"
    r = await client.post(rurl, headers=tq["h"], json={"user_ids": [qa["id"], vd["id"], cn["id"]]})
    assert r.status_code == 200
    assert r.json() == {
        "sent": [vd["id"]],
        "skipped": [
            {"user_id": qa["id"], "code": "REMINDER_RATE_LIMITED"},
            {"user_id": cn["id"], "code": "NO_DEBT"},
        ],
    }
    ev = await events(sessionmaker, "fund.debt_reminder")
    assert [(e["user_id"], e["debt"], e["source"]) for e in ev] == [
        (qa["id"], 350_000, "manual"),
        (vd["id"], 150_000, "manual"),
    ]
    await check_invariants(sessionmaker, fid)


def test_auto_remind_schedule():
    due = date(2026, 11, 25)
    hits = {d: auto_remind_due(due, due + timedelta(days=d)) for d in range(-5, 30)}
    assert {d for d, v in hits.items() if v} == {-3, 0, 7, 14, 21, 28}
    assert hits[-3] == "before_due" and hits[0] == "due_today" and hits[7] == "overdue"


async def test_auto_remind_job(client, sessionmaker):
    """BR-08-33: D−3 (22/11), D0 (25/11), every 7 days overdue; one event per member per day."""
    c = await canon_club(sessionmaker)
    fid, vd = c["fid"], c["vd"]
    await add_charge(sessionmaker, fid, vd["id"], 150_000)  # due 25/11
    await add_charge(
        sessionmaker,
        fid,
        vd["id"],
        50_000,
        kind="session_fee",
        title="Buổi 18/11",
        due=date(2026, 11, 18),
    )  # 7 days overdue on 25/11
    at = lambda d: datetime(2026, 11, d, 2, 0, tzinfo=UTC)  # noqa: E731 - 09:00 VN
    assert await debt_auto_remind(sessionmaker, now=at(21)) == 0
    assert await debt_auto_remind(sessionmaker, now=at(22)) == 1
    assert await debt_auto_remind(sessionmaker, now=at(22)) == 0  # same day re-run
    assert await debt_auto_remind(sessionmaker, now=at(25)) == 1
    ev = await events(sessionmaker, "fund.debt_reminder")
    assert [len(e["charges"]) for e in ev] == [1, 2]
    assert ev[1]["debt"] == 200_000 and ev[1]["day"] == "2026-11-25"


async def test_expense_ttl_job(client, sessionmaker, sms):
    """§5.4: pending > 14 days → cancelled; approved > 7 days → nudge once; > 30 → cancelled,
    hold released (UC-08-07 A4)."""
    c = await canon_club(sessionmaker)
    fid = c["fid"]
    old = (await create(client, c["tk"]["h"], fid, 100_000)).json()["id"]
    fresh = (await create(client, c["tk"]["h"], fid, 110_000)).json()["id"]
    paid_late = (await create(client, c["tk"]["h"], fid, 120_000)).json()["id"]
    assert (await approve(client, sessionmaker, c["tq"], paid_late)).json()["status"] == "approved"
    now = datetime.now(UTC)
    async with sessionmaker() as s:
        await s.execute(
            update(ExpenseRequest)
            .where(ExpenseRequest.id == u(old))
            .values(submitted_at=now - timedelta(days=15))
        )
        await s.execute(
            update(ExpenseRequest)
            .where(ExpenseRequest.id == u(paid_late))
            .values(decided_at=now - timedelta(days=8))
        )
        await s.commit()
    out = await expense_ttl(sessionmaker, now=now)
    assert out == {"pending_cancelled": 1, "approved_cancelled": 0, "payout_reminded": 1}
    assert (await expense_ttl(sessionmaker, now=now))["payout_reminded"] == 0
    async with sessionmaker() as s:
        assert (await s.get(ExpenseRequest, u(old))).status == "cancelled"
        assert (await s.get(ExpenseRequest, u(fresh))).status == "pending"
        await s.execute(
            update(ExpenseRequest)
            .where(ExpenseRequest.id == u(paid_late))
            .values(decided_at=now - timedelta(days=31))
        )
        await s.commit()
    assert (await fund_row(sessionmaker, fid)).held_cache == 120_000
    out = await expense_ttl(sessionmaker, now=now)
    assert out["approved_cancelled"] == 1
    async with sessionmaker() as s:
        assert (await s.get(ExpenseRequest, u(paid_late))).status == "cancelled"
        h = await s.scalar(select(FundHold).where(FundHold.expense_request_id == u(paid_late)))
        assert h.status == "released"
        n = await s.scalar(
            select(func.count())
            .select_from(OutboxEvent)
            .where(OutboxEvent.event_type == "fund.expense_payout_overdue")
        )
        assert n == 1
    assert (await fund_row(sessionmaker, fid)).held_cache == 0
    async with sessionmaker() as s:
        assert (await s.get(Fund, fid)).balance_cache == 2_780_000
    await check_invariants(sessionmaker, fid)
