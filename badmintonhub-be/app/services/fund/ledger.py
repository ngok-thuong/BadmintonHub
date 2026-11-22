"""LedgerService (MODULES M9): the only code that writes ``journal_entries`` / ``postings`` and
``fund_holds``. Every money operation locks the fund row (``SELECT … FOR UPDATE``, NFR-08-01)
and posts balanced lines; the DB re-checks balance at commit (deferred trigger, I-05).

Sign convention: positive = debit, negative = credit. Balances shown to people use the
account's normal side: ``bank`` / ``member_receivable`` are debit-normal, ``member_credit``
and ``income_*`` credit-normal (``credit_of`` returns a positive number for money the club owes).
"""

import uuid
from collections import defaultdict
from collections.abc import Iterable
from datetime import date, datetime
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import new_id, utcnow
from app.core.errors import AppError
from app.models import Fund, FundHold, JournalEntry, LedgerAccount, Posting
from app.services.sessions.rules import VN_TZ

Line = tuple[uuid.UUID, int]


def vn_today(now: datetime | None = None) -> date:
    return (now or utcnow()).astimezone(VN_TZ).date()


def period_of(d: date) -> str:
    return f"{d.year:04d}-{d.month:02d}"


def insufficient(available: int, needed: int) -> AppError:
    return AppError(
        409,
        "FUND_INSUFFICIENT_AVAILABLE",
        "Quỹ không đủ số dư khả dụng.",
        {"available": available, "needed": needed},
    )


class LedgerService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self._accounts: dict[tuple[uuid.UUID, str, uuid.UUID | None, str | None], uuid.UUID] = {}

    # ------------------------------------------------------------------ funds
    async def fund(self, fund_id: uuid.UUID, *, lock: bool = False) -> Fund:
        stmt = select(Fund).where(Fund.id == fund_id)
        if lock:
            stmt = stmt.with_for_update().execution_options(populate_existing=True)
        f = await self.db.scalar(stmt)
        if f is None:
            raise AppError(404, "FUND_NOT_FOUND", "Không tìm thấy quỹ.")
        return f

    async def fund_of_club(self, club_id: uuid.UUID, *, lock: bool = False) -> Fund:
        stmt = select(Fund).where(Fund.club_id == club_id)
        if lock:
            stmt = stmt.with_for_update().execution_options(populate_existing=True)
        f = await self.db.scalar(stmt)
        if f is None:
            raise AppError(404, "FUND_NOT_FOUND", "CLB chưa có quỹ.")
        return f

    async def lock(self, fund: Fund) -> Fund:
        """Serialises money operations on one fund and reloads the trigger-maintained caches."""
        return await self.fund(fund.id, lock=True)

    async def refresh(self, fund: Fund) -> Fund:
        await self.db.refresh(fund, ["balance_cache", "held_cache", "last_reconciled_at"])
        return fund

    @staticmethod
    def available(fund: Fund) -> int:
        return fund.balance_cache - fund.held_cache

    # --------------------------------------------------------------- accounts
    async def account(
        self,
        fund_id: uuid.UUID,
        type_: str,
        user_id: uuid.UUID | None = None,
        category: str | None = None,
    ) -> uuid.UUID:
        """Get-or-create (accounts are created lazily, one per (fund, type, user, category))."""
        key = (fund_id, type_, user_id, category)
        if key in self._accounts:
            return self._accounts[key]
        await self.db.execute(
            insert(LedgerAccount)
            .values(
                id=new_id(),
                fund_id=fund_id,
                type=type_,
                user_id=user_id,
                category=category,
            )
            .on_conflict_do_nothing()
        )
        stmt = select(LedgerAccount.id).where(
            LedgerAccount.fund_id == fund_id,
            LedgerAccount.type == type_,
            LedgerAccount.user_id.is_(None)
            if user_id is None
            else LedgerAccount.user_id == user_id,
            LedgerAccount.category.is_(None)
            if category is None
            else LedgerAccount.category == category,
        )
        acc_id = await self.db.scalar(stmt)
        assert acc_id is not None
        self._accounts[key] = acc_id
        return acc_id

    async def bank(self, fund_id: uuid.UUID) -> uuid.UUID:
        return await self.account(fund_id, "bank")

    async def receivable(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> uuid.UUID:
        return await self.account(fund_id, "member_receivable", user_id)

    async def credit(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> uuid.UUID:
        return await self.account(fund_id, "member_credit", user_id)

    async def balance(self, account_id: uuid.UUID) -> int:
        """Signed sum (debit positive)."""
        return int(
            await self.db.scalar(
                select(func.coalesce(func.sum(Posting.amount), 0)).where(
                    Posting.account_id == account_id
                )
            )
            or 0
        )

    async def credit_of(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> int:
        """Prepaid money the club holds for this member (≥ 0 in a healthy ledger)."""
        return -await self.balance(await self.credit(fund_id, user_id))

    async def receivable_of(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> int:
        return await self.balance(await self.receivable(fund_id, user_id))

    # ---------------------------------------------------------------- posting
    async def post(
        self,
        fund: Fund,
        kind: str,
        lines: Iterable[Line],
        *,
        ref_type: str | None = None,
        ref_id: uuid.UUID | None = None,
        memo: str | None = None,
        actor_id: uuid.UUID | None = None,
        allocations: dict[str, Any] | None = None,
        reverses_id: uuid.UUID | None = None,
        occurred_at: datetime | None = None,
    ) -> JournalEntry:
        """Appends one balanced entry. Lines on the same account are merged; zero lines dropped.
        The caller must hold the fund lock (``lock``) when the entry touches ``bank``."""
        merged: dict[uuid.UUID, int] = defaultdict(int)
        for acc, amount in lines:
            merged[acc] += int(amount)
        rows = [(a, v) for a, v in merged.items() if v != 0]
        if len(rows) < 2 or sum(v for _, v in rows) != 0:
            raise ValueError(f"unbalanced {kind} entry: {rows}")
        entry = JournalEntry(
            fund_id=fund.id,
            kind=kind,
            ref_type=ref_type,
            ref_id=ref_id,
            memo=(memo or None) and memo[:300],
            allocations=allocations or {},
            created_by=actor_id,
            reverses_id=reverses_id,
            occurred_at=occurred_at or utcnow(),
        )
        self.db.add(entry)
        await self.db.flush()
        self.db.add_all(Posting(entry_id=entry.id, account_id=a, amount=v) for a, v in rows)
        await self.db.flush()
        await self.refresh(fund)
        return entry

    async def lines_of(self, entry_id: uuid.UUID) -> list[tuple[LedgerAccount, int]]:
        rows = await self.db.execute(
            select(LedgerAccount, Posting.amount)
            .join(Posting, Posting.account_id == LedgerAccount.id)
            .where(Posting.entry_id == entry_id)
            .order_by(Posting.amount.desc())
        )
        return [(a, int(v)) for a, v in rows.all()]

    async def bank_amount(self, entry_id: uuid.UUID) -> int:
        """The entry's effect on the bank account (0 when it does not touch the bank)."""
        return int(
            await self.db.scalar(
                select(func.coalesce(func.sum(Posting.amount), 0))
                .join(LedgerAccount, LedgerAccount.id == Posting.account_id)
                .where(Posting.entry_id == entry_id, LedgerAccount.type == "bank")
            )
            or 0
        )

    async def post_reversal(
        self,
        fund: Fund,
        original: JournalEntry,
        *,
        actor_id: uuid.UUID | None,
        memo: str,
        extra: Iterable[Line] = (),
    ) -> JournalEntry:
        """Mirror of ``original`` (BR-08-05). ``extra`` lets the caller re-route part of the
        mirror (e.g. a topup whose prepaid part was already spent)."""
        lines = [(a.id, -v) for a, v in await self.lines_of(original.id)]
        return await self.post(
            fund,
            "reversal",
            [*lines, *extra],
            ref_type=original.ref_type,
            ref_id=original.ref_id,
            memo=memo,
            actor_id=actor_id,
            reverses_id=original.id,
        )

    # ------------------------------------------------------------------ holds
    async def active_hold(
        self, *, session_id: uuid.UUID | None = None, expense_request_id: uuid.UUID | None = None
    ) -> FundHold | None:
        stmt = select(FundHold).where(FundHold.status == "active")
        if session_id is not None:
            stmt = stmt.where(FundHold.session_id == session_id)
        else:
            stmt = stmt.where(FundHold.expense_request_id == expense_request_id)
        return await self.db.scalar(stmt.with_for_update())

    async def hold(
        self,
        fund: Fund,
        amount: int,
        *,
        session_id: uuid.UUID | None = None,
        expense_request_id: uuid.UUID | None = None,
        reason: str | None = None,
        check_available: bool = True,
    ) -> FundHold:
        if check_available and amount > self.available(fund):
            raise insufficient(self.available(fund), amount)
        h = FundHold(
            fund_id=fund.id,
            session_id=session_id,
            expense_request_id=expense_request_id,
            amount=amount,
            reason=reason,
            status="active",
        )
        self.db.add(h)
        await self.db.flush()
        await self.refresh(fund)
        return h

    async def close_hold(self, fund: Fund, h: FundHold, status: str) -> None:
        h.status, h.closed_at = status, utcnow()
        await self.db.flush()
        await self.refresh(fund)

    async def replace_session_hold(
        self, fund: Fund, session_id: uuid.UUID, amount: int, *, strict: bool = True
    ) -> FundHold | None:
        """BR-05-20…22: release the old hold, create a new one for ``amount`` (none when 0).
        Only the increase must fit in ``available``; ``strict=False`` skips the hold instead
        of failing (recurring sessions generated ahead by a job)."""
        old = await self.active_hold(session_id=session_id)
        if old is not None and old.amount == amount:
            return old
        increase = amount - (old.amount if old else 0)
        if increase > 0 and increase > self.available(fund):
            if strict:
                raise insufficient(self.available(fund), increase)
            return old
        if old is not None:
            await self.close_hold(fund, old, "released")
        if amount <= 0:
            return None
        return await self.hold(
            fund, amount, session_id=session_id, reason="session", check_available=False
        )
