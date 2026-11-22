"""F08 UC-08-02: VietQR payment intents (BR-08-08 … BR-08-10) and the expiry job."""

import re
from datetime import date, datetime, timedelta

from sqlalchemy import update

from app.core.db import utcnow
from app.models import PaymentIntent
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.ledger import LedgerService
from app.services.fund.topup import ALPHABET
from app.workers.jobs.fund_payments import expire_payment_intents
from tests.conftest import add_to_club, make_club
from tests.fund_helpers import add_charge, check_invariants, fund_of, link_bank, u
from tests.fund_payment_helpers import API, create_intent, events, fund_club, intent_row
from tests.test_sessions_helpers import fast_user

CODE_RE = re.compile(rf"^SMQ7 [{ALPHABET}]{{6}}$")


async def test_create_intent_canon(client, sessionmaker):
    """KB1: transfer content SMQ7 XXXXXX, expires in 15 minutes, QR carries 150.000."""
    c = await fund_club(sessionmaker)
    before = utcnow()
    r = await create_intent(client, c["tk"]["h"], c["fid"], 150_000, {c["t11"]: 150_000}, "k1")
    assert r.status_code == 201, r.text
    j = r.json()
    assert CODE_RE.match(j["transfer_content"]) and j["transfer_content"].endswith(j["code"])
    assert j["status"] == "pending" and j["allocations"] == {str(c["t11"]): 150_000}
    exp = datetime.fromisoformat(j["expires_at"])
    assert timedelta(minutes=14, seconds=55) <= exp - before <= timedelta(minutes=15, seconds=5)
    assert "5406150000" in j["qr"] and j["transfer_content"] in j["qr"]
    assert "970415" in j["qr"]  # VietinBank BIN
    assert j["transfer"] == {
        "bank_code": "ICB",
        "bank_name": "VietinBank",
        "account_no": "108822468012",
        "account_holder": "CLB SMASHERS Q7",
        "amount": 150_000,
        "content": j["transfer_content"],
    }
    # Same Idempotency-Key replays the same intent; none at all is refused.
    r2 = await create_intent(client, c["tk"]["h"], c["fid"], 150_000, {c["t11"]: 150_000}, "k1")
    assert r2.status_code == 201 and r2.json()["id"] == j["id"]
    r3 = await client.post(
        f"{API}/funds/{c['fid']}/payment-intents", headers=c["tk"]["h"], json={"amount": 150_000}
    )
    assert r3.status_code == 422 and r3.json()["code"] == "IDEMPOTENCY_KEY_REQUIRED"
    # The owner polls it; nobody else sees it.
    g = await client.get(f"{API}/payment-intents/{j['id']}", headers=c["tk"]["h"])
    assert g.status_code == 200 and g.json()["status"] == "pending"
    g = await client.get(f"{API}/payment-intents/{j['id']}", headers=c["tq"]["h"])
    assert g.status_code == 404 and g.json()["code"] == "PAYMENT_INTENT_NOT_FOUND"
    assert [e["status"] for e in await events(sessionmaker, "payment_intent.updated")] == [
        "pending"
    ]
    # No money moved (postcondition of UC-08-02).
    async with sessionmaker() as s:
        assert await LedgerService(s).receivable_of(u(c["fid"]), u(c["tk"]["id"])) == 150_000
    await check_invariants(sessionmaker, c["fid"])


async def test_change_amount_cancels_and_new_code(client, sessionmaker):
    """KB2 / A1: changing the amount cancels the old intent; the new one has another code."""
    c = await fund_club(sessionmaker)
    old = (await create_intent(client, c["tk"]["h"], c["fid"], 150_000)).json()
    r = await client.post(f"{API}/payment-intents/{old['id']}/cancel", headers=c["tk"]["h"])
    assert r.status_code == 200 and r.json()["status"] == "cancelled"
    assert r.json()["cancelled_at"] is not None
    new = (await create_intent(client, c["tk"]["h"], c["fid"], 65_000)).json()
    assert new["code"] != old["code"] and new["status"] == "pending"
    r = await client.post(f"{API}/payment-intents/{old['id']}/cancel", headers=c["tk"]["h"])
    assert r.status_code == 409 and r.json()["code"] == "PAYMENT_INTENT_NOT_PENDING"
    r = await client.post(f"{API}/payment-intents/{new['id']}/cancel", headers=c["mq"]["h"])
    assert r.status_code == 404


async def test_amount_and_allocation_rules(client, sessionmaker):
    """KB3 / E1–E4: amount range, allocations on own open charges only, pending limit."""
    c = await fund_club(sessionmaker)
    h, fid = c["tk"]["h"], c["fid"]
    for amount in (5_000, 9_999, 50_000_001):
        r = await create_intent(client, h, fid, amount)
        assert r.status_code == 422 and r.json()["code"] == "PAYMENT_AMOUNT_INVALID", amount
    assert (await create_intent(client, h, fid, 10_000)).status_code == 201
    # Someone else's charge, more than outstanding, Σ over the amount, unknown id.
    other = await add_charge(sessionmaker, fid, c["mq"]["id"], 150_000)
    bad = [
        (150_000, {other: 150_000}),
        (200_000, {c["t11"]: 160_000}),
        (100_000, {c["t11"]: 150_000}),
        (150_000, {"00000000-0000-0000-0000-000000000001": 150_000}),
    ]
    for amount, alloc in bad:
        r = await create_intent(client, h, fid, amount, alloc)
        assert r.status_code == 422 and r.json()["code"] == "CHARGE_NOT_OPEN", alloc
    r = await create_intent(client, h, fid, 150_000, {c["t11"]: 0})
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    # Paid charge is not open any more.
    async with sessionmaker() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(u(fid), lock=True)
        await ChargeService(s, ledger).receive(
            f, u(c["mq"]["id"]), 150_000, {str(other): 150_000}, ref_type="t", ref_id=None, memo=""
        )
        await s.commit()
    r = await create_intent(client, c["mq"]["h"], fid, 150_000, {other: 150_000})
    assert r.status_code == 422 and r.json()["code"] == "CHARGE_NOT_OPEN"
    # E3: five pending at once (one already exists above).
    for _ in range(4):
        assert (await create_intent(client, h, fid, 20_000)).status_code == 201
    r = await create_intent(client, h, fid, 20_000)
    assert r.status_code == 429 and r.json()["code"] == "PAYMENT_INTENT_LIMIT"
    # Expired ones do not count.
    async with sessionmaker() as s:
        await s.execute(
            update(PaymentIntent)
            .where(PaymentIntent.user_id == u(c["tk"]["id"]))
            .values(expires_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    assert (await create_intent(client, h, fid, 20_000)).status_code == 201
    await check_invariants(sessionmaker, fid)


async def test_bank_not_linked_and_not_member(client, sessionmaker):
    """E4: FUND_BANK_NOT_LINKED; outsiders cannot top up."""
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    club_id = await make_club(sessionmaker, cn["id"])
    fid = await fund_of(sessionmaker, club_id)
    r = await create_intent(client, cn["h"], fid, 150_000)
    assert r.status_code == 409 and r.json()["code"] == "FUND_BANK_NOT_LINKED"
    r = await client.get(f"{API}/funds/{fid}/topup-suggestions", headers=cn["h"])
    assert r.status_code == 409 and r.json()["code"] == "FUND_BANK_NOT_LINKED"
    await link_bank(sessionmaker, club_id)
    outsider = await fast_user(sessionmaker, "Người Ngoài")
    r = await create_intent(client, outsider["h"], fid, 150_000)
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"


async def test_restricted_member_suggestions(client, sessionmaker):
    """A4: Lê Quốc Anh (restricted, 350.000) may still top up; default amount = total debt."""
    cn = await fast_user(sessionmaker, "Minh Hoàng")
    qa = await fast_user(sessionmaker, "Lê Quốc Anh")
    club_id = await make_club(sessionmaker, cn["id"])
    await add_to_club(sessionmaker, club_id, qa["id"])
    fid = await link_bank(sessionmaker, club_id)
    t10 = await add_charge(
        sessionmaker,
        fid,
        qa["id"],
        150_000,
        title="Quỹ T10",
        period="2026-10",
        due=date(2026, 10, 25),
    )
    t11 = await add_charge(sessionmaker, fid, qa["id"], 150_000)
    fee = await add_charge(
        sessionmaker, fid, qa["id"], 50_000, kind="session_fee", title="Buổi 12/11", period=None
    )
    async with sessionmaker() as s:
        f = await LedgerService(s).fund(u(fid))
        assert await StandingService(s).evaluate(f, u(qa["id"]), today=date(2026, 11, 19)) == (
            "restricted"
        )
        await s.commit()
    r = await client.get(f"{API}/funds/{fid}/topup-suggestions", headers=qa["h"])
    assert r.status_code == 200, r.text
    j = r.json()
    assert (j["total_debt"], j["suggested_amount"], j["credit"]) == (350_000, 350_000, 0)
    assert [x["id"] for x in j["charges"]] == [str(t10), str(t11), str(fee)]
    assert j["suggested_allocations"] == {str(t10): 150_000, str(t11): 150_000, str(fee): 50_000}
    r = await create_intent(client, qa["h"], fid, 350_000, j["suggested_allocations"])
    assert r.status_code == 201, r.text
    # Nothing owed → no suggested amount.
    r = await client.get(f"{API}/funds/{fid}/topup-suggestions", headers=cn["h"])
    assert r.json()["suggested_amount"] is None and r.json()["charges"] == []


async def test_proof_upload(client, sessionmaker):
    """UC-08-04 A2: the payer attaches a transfer screenshot to the intent."""
    c = await fund_club(sessionmaker)
    pi = (await create_intent(client, c["tk"]["h"], c["fid"], 150_000)).json()
    media = "11111111-2222-3333-4444-555555555555"
    url = f"{API}/payment-intents/{pi['id']}/proof"
    r = await client.post(url, headers=c["mq"]["h"], json={"media_id": media})
    assert r.status_code == 404
    r = await client.post(url, headers=c["tk"]["h"], json={"media_id": media})
    assert r.status_code == 200 and r.json()["proof_media_id"] == media
    assert (await intent_row(sessionmaker, pi["id"])).proof_media_id == u(media)
    assert len(await events(sessionmaker, "payment_intent.proof_submitted")) == 1


async def test_expire_job(client, sessionmaker):
    """BR-08-09: pending → expired after 15 minutes; idempotent."""
    c = await fund_club(sessionmaker)
    a = (await create_intent(client, c["tk"]["h"], c["fid"], 150_000)).json()
    b = (await create_intent(client, c["tk"]["h"], c["fid"], 65_000)).json()
    await client.post(f"{API}/payment-intents/{b['id']}/cancel", headers=c["tk"]["h"])
    assert await expire_payment_intents(sessionmaker) == 0
    later = utcnow() + timedelta(minutes=15, seconds=1)
    assert await expire_payment_intents(sessionmaker, now=later) == 1
    assert await expire_payment_intents(sessionmaker, now=later) == 0
    assert (await intent_row(sessionmaker, a["id"])).status == "expired"
    assert (await intent_row(sessionmaker, b["id"])).status == "cancelled"
    r = await client.post(f"{API}/payment-intents/{a['id']}/cancel", headers=c["tk"]["h"])
    assert r.status_code == 409
