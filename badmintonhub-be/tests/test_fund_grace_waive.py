"""F08 UC-08-10 (grace + guarantee, BR-08-35…39) and UC-08-11 (waive, T9)."""

from datetime import UTC, date, datetime, time, timedelta
from typing import Any

from sqlalchemy import select

from app.models import AuditLog, Charge, ClubMember, GracePeriod, JournalEntry
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.ledger import LedgerService, vn_today
from app.services.sessions.rules import VN_TZ
from app.workers.jobs.fund import grace_expire
from tests.conftest import add_to_club
from tests.fund_helpers import add_charge, check_invariants, u
from tests.test_clubs_helpers import member_id, set_standing
from tests.test_fund_expenses import canon_club, events, quick_step_up
from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues

API = "/api/v1"


async def debtor_club(sm) -> dict[str, Any]:
    """CANON: Lê Quốc Anh owes Quỹ T10 150.000 + Quỹ T11 150.000 + Buổi 12/11 50.000."""
    c = await canon_club(sm)
    qa = await fast_user(sm, "Lê Quốc Anh")
    await add_to_club(sm, c["club_id"], qa["id"])
    fid = c["fid"]
    c["t10"] = await add_charge(
        sm, fid, qa["id"], 150_000, title="Quỹ T10", period="2026-10", due=date(2026, 10, 25)
    )
    c["t11"] = await add_charge(sm, fid, qa["id"], 150_000)
    c["s12"] = await add_charge(
        sm,
        fid,
        qa["id"],
        50_000,
        kind="session_fee",
        title="Buổi 12/11",
        period="2026-11",
        due=date(2026, 11, 15),
    )
    async with sm() as s:
        f = await LedgerService(s).fund(fid)
        assert await StandingService(s).evaluate(f, u(qa["id"])) == "restricted"
        await s.commit()
    c["qa"] = qa
    c["qa_mid"] = await member_id(sm, c["club_id"], qa["id"])
    return c


async def grant(client, sm, c, who, mid, body: dict[str, Any] | None = None, *, token=True):
    h = dict(who["h"])
    if token:
        h["X-Step-Up-Token"] = await quick_step_up(sm, who, "fund.grace.grant")
    return await client.post(
        f"{API}/clubs/{c['club_id']}/members/{mid}/grace-periods",
        headers=h,
        json=body if body is not None else {"commit": True, "note": "Chấn thương, hứa trả"},
    )


async def standing_of(sm, club_id, user_id) -> str:
    async with sm() as s:
        m = await s.scalar(
            select(ClubMember).where(
                ClubMember.club_id == u(club_id), ClubMember.user_id == u(user_id)
            )
        )
        return m.standing


async def test_grace_errors_and_grant(client, sessionmaker):
    """UC-08-10 E1…E5, BR-08-35/36/37, A2 (cancel), GRACE_NOT_ACTIVE."""
    c = await debtor_club(sessionmaker)
    cn, tq, vd, qa, mid = c["cn"], c["tq"], c["vd"], c["qa"], c["qa_mid"]
    # E4: not the chairman / the chairman for himself.
    r = await grant(client, sessionmaker, c, tq, mid)
    assert r.status_code == 403 and r.json()["code"] == "GUARANTOR_MUST_BE_CHAIRMAN"
    cn_mid = await member_id(sessionmaker, c["club_id"], cn["id"])
    r = await grant(client, sessionmaker, c, cn, cn_mid)
    assert r.status_code == 403 and r.json()["code"] == "GUARANTOR_MUST_BE_CHAIRMAN"
    outsider = await fast_user(sessionmaker, "Người Ngoài")
    r = await grant(client, sessionmaker, c, outsider, mid)
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    # E3: the box must be ticked.
    r = await grant(client, sessionmaker, c, cn, mid, {"commit": False})
    assert r.status_code == 422 and r.json()["code"] == "GRACE_COMMIT_REQUIRED"
    # E2: not restricted (Văn Đức owes 150.000).
    await add_charge(sessionmaker, c["fid"], vd["id"], 150_000)
    vd_mid = await member_id(sessionmaker, c["club_id"], vd["id"])
    r = await grant(client, sessionmaker, c, cn, vd_mid)
    assert r.status_code == 422 and r.json()["code"] == "GRACE_NOT_ELIGIBLE"
    # E5: nothing owed any more (stale restricted flag).
    tk_mid = await member_id(sessionmaker, c["club_id"], c["tk"]["id"])
    await set_standing(sessionmaker, c["club_id"], c["tk"]["id"], "restricted")
    r = await grant(client, sessionmaker, c, cn, tk_mid)
    assert r.status_code == 409 and r.json()["code"] == "DEBT_ALREADY_SETTLED"
    # Step-up is required (fund.grace.grant, L2).
    r = await grant(client, sessionmaker, c, cn, mid, token=False)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    # Grant: 350.000 covered, 3 charges, ends 23:59:59 VN of today + 7, standing good.
    r = await grant(client, sessionmaker, c, cn, mid)
    assert r.status_code == 201, r.text
    g = r.json()
    assert (g["status"], g["covered_amount"], g["guarantor_id"]) == ("active", 350_000, cn["id"])
    assert set(g["charge_ids"]) == {str(c["t10"]), str(c["t11"]), str(c["s12"])}
    assert g["standing"] == "good"
    ends = datetime.fromisoformat(g["ends_at"]).astimezone(VN_TZ)
    assert (ends.date(), ends.time()) == (vn_today() + timedelta(days=7), time(23, 59, 59))
    assert await standing_of(sessionmaker, c["club_id"], qa["id"]) == "good"
    # E1: already active.
    r = await grant(client, sessionmaker, c, cn, mid)
    assert r.status_code == 409 and r.json()["code"] == "GRACE_ALREADY_ACTIVE"
    # The debt list shows the grace.
    rows = (await client.get(f"{API}/funds/{c['fid']}/debts", headers=tq["h"])).json()
    qa_row = next(x for x in rows if x["user_id"] == qa["id"])
    assert qa_row["grace"]["covered_amount"] == 350_000 and qa_row["standing"] == "good"
    assert len(await events(sessionmaker, "fund.grace_granted")) == 1
    # A2: cancel (treasurer cannot), standing back to restricted.
    url = f"{API}/grace-periods/{g['id']}/cancel"
    r = await client.post(url, headers=tq["h"])
    assert r.status_code == 403
    r = await client.post(url, headers=cn["h"])
    assert r.status_code == 200 and r.json()["status"] == "cancelled"
    assert r.json()["standing"] == "restricted"
    r = await client.post(url, headers=cn["h"])
    assert r.status_code == 409 and r.json()["code"] == "GRACE_NOT_ACTIVE"
    async with sessionmaker() as s:
        actions = set((await s.scalars(select(AuditLog.action))).all())
        assert {"fund.grace.grant", "fund.grace.cancel"} <= actions
    await check_invariants(sessionmaker, c["fid"])


async def test_grace_expiry_moves_debt_to_guarantor(client, sessionmaker):
    """BR-08-39 / T11 (D-05 proposal): 350.000 moves from Lê Quốc Anh to Minh Hoàng."""
    c = await debtor_club(sessionmaker)
    cn, qa = c["cn"], c["qa"]
    g = (await grant(client, sessionmaker, c, cn, c["qa_mid"])).json()
    ends = datetime.fromisoformat(g["ends_at"])
    assert await grace_expire(sessionmaker, now=ends - timedelta(minutes=1)) == 0
    now = ends + timedelta(minutes=1)
    assert await grace_expire(sessionmaker, now=now) == 1
    assert await grace_expire(sessionmaker, now=now) == 0
    async with sessionmaker() as s:
        gp = await s.get(GracePeriod, u(g["id"]))
        assert gp.status == "expired_guarantor_charged" and gp.guarantor_charge_id
        mine = list((await s.scalars(select(Charge).where(Charge.user_id == u(qa["id"])))).all())
        assert {x.status for x in mine} == {"written_off"}
        assert sum(x.paid_amount for x in mine) == 0
        gc = await s.get(Charge, gp.guarantor_charge_id)
        assert (gc.user_id, gc.kind, gc.amount, gc.status) == (
            u(cn["id"]),
            "other",
            350_000,
            "open",
        )
        assert gc.title == "Bảo lãnh cho Anh"
        assert gc.due_date == vn_today(now) + timedelta(days=3)
        e = await s.scalar(select(JournalEntry).where(JournalEntry.kind == "guarantee_transfer"))
        ledger = LedgerService(s)
        assert await ledger.receivable_of(c["fid"], u(qa["id"])) == 0
        assert await ledger.receivable_of(c["fid"], u(cn["id"])) == 350_000
        assert e.ref_id == u(g["id"])
        charges = ChargeService(s, ledger)
        assert await charges.debt(c["fid"], u(qa["id"])) == 0
    # Debtor back to good, guarantor now owes 350.000 > 300.000 (EC-05: no exception).
    assert await standing_of(sessionmaker, c["club_id"], qa["id"]) == "good"
    assert await standing_of(sessionmaker, c["club_id"], cn["id"]) == "restricted"
    ev = await events(sessionmaker, "fund.guarantor_charged")
    assert [(x["guarantor_id"], x["amount"]) for x in ev] == [(cn["id"], 350_000)]
    await check_invariants(sessionmaker, c["fid"])


async def test_grace_partial_payment_and_settled(client, sessionmaker):
    """UC-08-10 A1: paid 220.000 during the grace → only 130.000 moves; paying everything
    settles the grace at once."""
    c = await debtor_club(sessionmaker)
    cn, qa, fid = c["cn"], c["qa"], c["fid"]
    g = (await grant(client, sessionmaker, c, cn, c["qa_mid"])).json()
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        await ChargeService(s, ledger).receive(
            f, u(qa["id"]), 220_000, None, ref_type="test", ref_id=None, memo="trả một phần"
        )
        await StandingService(s).evaluate(f, u(qa["id"]))
        await s.commit()
    # New charge during the grace is not guaranteed (BR-08-37).
    await add_charge(
        sessionmaker, fid, qa["id"], 75_000, kind="session_fee", title="Buổi 20/11", period=None
    )
    now = datetime.fromisoformat(g["ends_at"]) + timedelta(seconds=1)
    assert await grace_expire(sessionmaker, now=now) == 1
    async with sessionmaker() as s:
        gp = await s.get(GracePeriod, u(g["id"]))
        gc = await s.get(Charge, gp.guarantor_charge_id)
        assert gc.amount == 130_000
        # FIFO by due date: T10 and the 12/11 session paid, T11 partly (20.000 kept).
        assert (await s.get(Charge, c["t10"])).status == "paid"
        assert (await s.get(Charge, c["s12"])).status == "paid"
        t11 = await s.get(Charge, c["t11"])
        assert (t11.status, t11.paid_amount) == ("written_off", 20_000)
        assert await ChargeService(s).debt(fid, u(qa["id"])) == 75_000
    await check_invariants(sessionmaker, fid)

    # Second debtor pays everything → settled right away, expiry has nothing to do.
    hn = await fast_user(sessionmaker, "Hải Nam")
    await add_to_club(sessionmaker, c["club_id"], hn["id"])
    await add_charge(sessionmaker, fid, hn["id"], 320_000, title="Quỹ T11")
    async with sessionmaker() as s:
        f = await LedgerService(s).fund(fid)
        await StandingService(s).evaluate(f, u(hn["id"]))
        await s.commit()
    hn_mid = await member_id(sessionmaker, c["club_id"], hn["id"])
    g2 = (await grant(client, sessionmaker, c, cn, hn_mid)).json()
    assert g2["status"] == "active"
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        await ChargeService(s, ledger).receive(
            f, u(hn["id"]), 320_000, None, ref_type="test", ref_id=None, memo="trả đủ"
        )
        await StandingService(s).evaluate(f, u(hn["id"]))
        await s.commit()
        assert (await s.get(GracePeriod, u(g2["id"]))).status == "settled"
    await check_invariants(sessionmaker, fid)


async def test_grace_weekly_session_limit(client, sessionmaker):
    """BR-08-38: during the grace, at most 2 session registrations per ISO week."""
    await seed_venues(sessionmaker)
    c = await debtor_club(sessionmaker)
    qa = c["qa"]
    # Restricted: registration refused (UC-08-09 KB1).
    today = vn_today()
    tue = today + timedelta(days=7 - today.weekday() + 1)  # next week's Tuesday
    starts = [datetime.combine(tue, time(h), VN_TZ).astimezone(UTC) for h in (6, 9, 12)]
    sessions = [
        await new_session(client, sessionmaker, c["tk"]["h"], c["club_id"], start=st)
        for st in starts
    ]
    r = await register(client, qa["h"], sessions[0]["id"])
    assert r.status_code == 403 and r.json()["code"] == "MEMBER_RESTRICTED"
    assert (await grant(client, sessionmaker, c, c["cn"], c["qa_mid"])).status_code == 201
    for s in sessions[:2]:
        r = await register(client, qa["h"], s["id"])
        assert r.status_code == 201, r.text
    r = await register(client, qa["h"], sessions[2]["id"])
    assert r.status_code == 409 and r.json()["code"] == "GRACE_WEEKLY_LIMIT"
    # Other members are not limited.
    for s in sessions:
        assert (await register(client, c["vd"]["h"], s["id"])).status_code == 201


async def waive(client, sm, who, charge_id, body: dict[str, Any], *, token=True):
    h = dict(who["h"])
    if token:
        h["X-Step-Up-Token"] = await quick_step_up(sm, who, "fund.charge.waive")
    return await client.post(f"{API}/charges/{charge_id}/waive", headers=h, json=body)


async def test_waive_canon(client, sessionmaker):
    """UC-08-11: waive Quỹ T10 of Lê Quốc Anh (350.000 → 200.000, no longer restricted);
    E1, E2, E3, partial waiver, T9 entry."""
    c = await debtor_club(sessionmaker)
    cn, tq, qa, fid = c["cn"], c["tq"], c["qa"], c["fid"]
    reason = "Chấn thương nghỉ cả tháng 10"
    r = await waive(client, sessionmaker, tq, c["t10"], {"reason": reason})
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await waive(client, sessionmaker, cn, c["t10"], {"reason": "ngắn"})
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    r = await waive(client, sessionmaker, cn, c["t10"], {"reason": reason}, token=False)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await waive(client, sessionmaker, cn, c["t10"], {"reason": reason, "amount": 150_001})
    assert r.status_code == 422 and r.json()["code"] == "WAIVER_EXCEEDS_OUTSTANDING"
    r = await waive(client, sessionmaker, cn, c["t10"], {"reason": reason})
    assert r.status_code == 200, r.text
    j = r.json()
    assert (j["status"], j["waived_amount"], j["outstanding"]) == ("waived", 150_000, 0)
    assert await standing_of(sessionmaker, c["club_id"], qa["id"]) == "good"
    async with sessionmaker() as s:
        assert await ChargeService(s).debt(fid, u(qa["id"])) == 200_000
        e = await s.scalar(select(JournalEntry).where(JournalEntry.kind == "waiver"))
        lines = sorted((a.type, v) for a, v in await LedgerService(s).lines_of(e.id))
        assert lines == [("income_dues", 150_000), ("member_receivable", -150_000)]
        assert "fund.charge.waive" in set((await s.scalars(select(AuditLog.action))).all())
    # E3: already waived.
    r = await waive(client, sessionmaker, cn, c["t10"], {"reason": reason})
    assert r.status_code == 409 and r.json()["code"] == "CHARGE_NOT_OPEN"
    # Partial waiver on a partly paid session fee.
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(fid, lock=True)
        await ChargeService(s, ledger).receive(
            f, u(qa["id"]), 20_000, {str(c["s12"]): 20_000}, ref_type="test", ref_id=None, memo="x"
        )
        await s.commit()
    r = await waive(client, sessionmaker, cn, c["s12"], {"reason": reason, "amount": 31_000})
    assert r.status_code == 422 and r.json()["code"] == "WAIVER_EXCEEDS_OUTSTANDING"
    r = await waive(client, sessionmaker, cn, c["s12"], {"reason": reason, "amount": 10_000})
    assert r.status_code == 200
    assert (r.json()["status"], r.json()["outstanding"]) == ("partially_paid", 20_000)
    # E2: the chairman's own charge.
    own = await add_charge(sessionmaker, fid, cn["id"], 150_000)
    r = await waive(client, sessionmaker, cn, own, {"reason": reason})
    assert r.status_code == 403 and r.json()["code"] == "WAIVER_SELF_FORBIDDEN"
    async with sessionmaker() as s:
        assert (await s.get(Charge, own)).status == "open"
    await check_invariants(sessionmaker, fid)
