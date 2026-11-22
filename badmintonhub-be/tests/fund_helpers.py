"""Shared helpers for the fund tests (F08). No tests here.

``link_bank`` wires a club's fund straight in the DB (the API flow needs a step-up per call);
``check_invariants`` asserts the ledger invariants every fund test should end with."""

import uuid
from datetime import date
from typing import Any

from sqlalchemy import func, select

from app.core.db import utcnow
from app.core.security import encrypt_field
from app.models import Charge, Fund, FundHold, JournalEntry, LedgerAccount, Posting
from app.models.enums import OPEN_CHARGE_STATUSES
from app.services.fund.charges import ChargeService
from app.services.fund.funds import account_hash, mask
from app.services.fund.ledger import LedgerService

ACCOUNT_NO = "108822468012"  # CANON VietinBank •••• 8012


def u(x: Any) -> uuid.UUID:
    return x if isinstance(x, uuid.UUID) else uuid.UUID(str(x))


async def fund_of(sm, club_id) -> uuid.UUID:
    async with sm() as s:
        fid = await s.scalar(select(Fund.id).where(Fund.club_id == u(club_id)))
        assert fid is not None
        return fid


async def link_bank(
    sm,
    club_id,
    *,
    balance: int = 0,
    provider: str | None = None,
    secret: str = "test-webhook-secret",
    account_no: str = ACCOUNT_NO,
    prefix: str = "SMQ7",
) -> uuid.UUID:
    """Links the CANON bank account and books an opening balance (T13). Returns the fund id."""
    async with sm() as s:
        f = await s.scalar(select(Fund).where(Fund.club_id == u(club_id)).with_for_update())
        assert f is not None
        f.bank_code, f.account_holder, f.transfer_prefix = "ICB", "CLB SMASHERS Q7", prefix
        f.account_no_enc, f.account_no_hash = encrypt_field(account_no), account_hash(account_no)
        f.account_masked, f.bank_linked_at = mask(account_no), utcnow()
        if provider:
            f.webhook_provider, f.webhook_secret_enc = provider, encrypt_field(secret)
        await s.flush()
        if balance:
            ledger = LedgerService(s)
            await ledger.post(
                f,
                "opening_balance",
                [
                    (await ledger.bank(f.id), balance),
                    (await ledger.account(f.id, "equity"), -balance),
                ],
                ref_type="fund",
                ref_id=f.id,
                memo="Số dư đầu kỳ",
            )
            f.opening_balance_at = utcnow()
        await s.commit()
        return f.id


async def add_charge(
    sm,
    fund_id,
    user_id,
    amount: int,
    *,
    kind: str = "monthly_dues",
    title: str = "Quỹ tháng 11",
    period: str | None = "2026-11",
    due: date | None = None,
) -> uuid.UUID:
    async with sm() as s:
        ledger = LedgerService(s)
        f = await ledger.fund(u(fund_id), lock=True)
        c = await ChargeService(s, ledger).create(
            f, u(user_id), kind, title, amount, due or date(2026, 11, 25), period=period
        )
        await s.commit()
        return c.id


async def fund_row(sm, fund_id) -> Fund:
    async with sm() as s:
        f = await s.get(Fund, u(fund_id))
        assert f is not None
        return f


async def check_invariants(sm, fund_id) -> None:
    """I-05 + ERD §12: Σ every entry = 0; caches = sums; per member, receivable = Σ open
    outstanding and prepaid credit ≥ 0."""
    fid = u(fund_id)
    async with sm() as s:
        bad = (
            await s.execute(
                select(Posting.entry_id)
                .join(JournalEntry, JournalEntry.id == Posting.entry_id)
                .where(JournalEntry.fund_id == fid)
                .group_by(Posting.entry_id)
                .having(func.sum(Posting.amount) != 0)
            )
        ).all()
        assert not bad, f"unbalanced entries {bad}"
        f = await s.get(Fund, fid)
        assert f is not None
        bank = await s.scalar(
            select(func.coalesce(func.sum(Posting.amount), 0))
            .join(LedgerAccount, LedgerAccount.id == Posting.account_id)
            .where(LedgerAccount.fund_id == fid, LedgerAccount.type == "bank")
        )
        assert f.balance_cache == bank
        held = await s.scalar(
            select(func.coalesce(func.sum(FundHold.amount), 0)).where(
                FundHold.fund_id == fid, FundHold.status == "active"
            )
        )
        assert f.held_cache == held
        accounts = (
            await s.execute(
                select(
                    LedgerAccount.type,
                    LedgerAccount.user_id,
                    func.coalesce(func.sum(Posting.amount), 0),
                )
                .outerjoin(Posting, Posting.account_id == LedgerAccount.id)
                .where(LedgerAccount.fund_id == fid, LedgerAccount.user_id.is_not(None))
                .group_by(LedgerAccount.type, LedgerAccount.user_id)
            )
        ).all()
        for type_, uid, bal in accounts:
            if type_ == "member_credit":
                assert bal <= 0, f"member {uid} has negative prepaid credit {bal}"
            else:
                open_sum = await s.scalar(
                    select(
                        func.coalesce(
                            func.sum(Charge.amount - Charge.paid_amount - Charge.waived_amount), 0
                        )
                    ).where(
                        Charge.fund_id == fid,
                        Charge.user_id == uid,
                        Charge.status.in_(OPEN_CHARGE_STATUSES),
                    )
                )
                assert bal == open_sum, f"receivable {bal} != open charges {open_sum} for {uid}"
