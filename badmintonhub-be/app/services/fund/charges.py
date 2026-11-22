"""ChargeService (MODULES M9): receivables, payments against them and the prepaid-credit
offset (BR-08-12), plus standing (BR-08-31) and debt figures (ERD §12).

Ledger invariant kept by every method here, per member:
``balance(member_receivable) = Σ outstanding of open / partially_paid charges`` and
``credit_of(member) ≥ 0``.
"""

import uuid
from collections.abc import Sequence
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import (
    Charge,
    ClubFinancePolicy,
    ClubMember,
    Fund,
    GracePeriod,
    GracePeriodCharge,
)
from app.models.enums import OPEN_CHARGE_STATUSES
from app.services.fund.ledger import LedgerService, vn_today

INCOME_FOR_KIND = {
    "monthly_dues": "income_dues",
    "session_fee": "income_session",
    "session_penalty": "income_session",
    "other": "income_other",
}
JOURNAL_FOR_KIND = {
    "monthly_dues": "dues_charge",
    "session_fee": "session_charge",
    "session_penalty": "session_charge",
    "other": "adjust",
}


def charge_status(c: Charge) -> str:
    if c.outstanding == 0:
        return "waived" if c.waived_amount > 0 else "paid"
    return "partially_paid" if (c.paid_amount + c.waived_amount) > 0 else "open"


def months_before(d: date, months: int) -> date:
    y, m = divmod(d.month - 1 - months, 12)
    year, month = d.year + y, m + 1
    for day in (d.day, 30, 29, 28):
        try:
            return date(year, month, day)
        except ValueError:
            continue
    raise AssertionError


@dataclass
class Receipt:
    """Result of crediting money received from a member (topup / manual receipt)."""

    entry_id: uuid.UUID
    applied: dict[str, int] = field(default_factory=dict)  # charge_id → amount (allocations)
    to_credit: int = 0
    credit_applied: dict[str, int] = field(default_factory=dict)  # FIFO offset afterwards


class ChargeService:
    def __init__(self, db: AsyncSession, ledger: LedgerService | None = None) -> None:
        self.db = db
        self.ledger = ledger or LedgerService(db)

    # ---------------------------------------------------------------- queries
    async def open_charges(
        self, fund_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> list[Charge]:
        stmt = (
            select(Charge)
            .where(
                Charge.fund_id == fund_id,
                Charge.user_id == user_id,
                Charge.status.in_(OPEN_CHARGE_STATUSES),
            )
            .order_by(Charge.due_date, Charge.created_at, Charge.id)
        )
        if lock:
            stmt = stmt.with_for_update()
        return list((await self.db.scalars(stmt)).all())

    async def debt(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> int:
        return int(
            await self.db.scalar(
                select(
                    func.coalesce(
                        func.sum(Charge.amount - Charge.paid_amount - Charge.waived_amount), 0
                    )
                ).where(
                    Charge.fund_id == fund_id,
                    Charge.user_id == user_id,
                    Charge.status.in_(OPEN_CHARGE_STATUSES),
                )
            )
            or 0
        )

    # ----------------------------------------------------------------- create
    async def create(
        self,
        fund: Fund,
        user_id: uuid.UUID,
        kind: str,
        title: str,
        amount: int,
        due_date: date,
        *,
        period: str | None = None,
        session_id: uuid.UUID | None = None,
        actor_id: uuid.UUID | None = None,
        post: bool = True,
    ) -> Charge:
        """A receivable plus its ``dues_charge`` / ``session_charge`` / ``adjust`` entry
        (T4/T5). ``post=False`` when the caller books several charges in one entry."""
        c = Charge(
            fund_id=fund.id,
            user_id=user_id,
            kind=kind,
            title=title[:80],
            amount=amount,
            paid_amount=0,
            waived_amount=0,
            due_date=due_date,
            status="open",
            period=period,
            session_id=session_id,
            created_by=actor_id,
        )
        self.db.add(c)
        await self.db.flush()
        if post:
            await self.ledger.post(
                fund,
                JOURNAL_FOR_KIND[kind],
                [
                    (await self.ledger.receivable(fund.id, user_id), amount),
                    (await self.ledger.account(fund.id, INCOME_FOR_KIND[kind]), -amount),
                ],
                ref_type="charge",
                ref_id=c.id,
                memo=title,
                actor_id=actor_id,
                allocations={str(c.id): amount},
            )
        publish(
            self.db,
            "fund.charge_created",
            "fund",
            fund.id,
            {"charge_id": str(c.id), "user_id": str(user_id), "kind": kind, "amount": amount},
        )
        return c

    # ---------------------------------------------------------------- payment
    async def _pay(
        self, charges: Sequence[tuple[Charge, int]], *, reverse: bool = False
    ) -> dict[str, int]:
        """Adds (or with ``reverse`` removes) payments; amounts are capped by what is left."""
        applied: dict[str, int] = {}
        for c, want in charges:
            if want <= 0:
                continue
            if reverse:
                amt = min(want, c.paid_amount)
                c.paid_amount -= amt
            else:
                if c.status not in OPEN_CHARGE_STATUSES:
                    continue
                amt = min(want, c.outstanding)
                c.paid_amount += amt
            if amt:
                c.status = charge_status(c)
                applied[str(c.id)] = applied.get(str(c.id), 0) + amt
        await self.db.flush()
        return applied

    async def receive(
        self,
        fund: Fund,
        user_id: uuid.UUID,
        amount: int,
        allocations: dict[str, int] | None,
        *,
        ref_type: str,
        ref_id: uuid.UUID | None,
        memo: str | None,
        actor_id: uuid.UUID | None = None,
        occurred_at: datetime | None = None,
    ) -> Receipt:
        """T1/T2/T3: money in the bank for a member. Allocations first (in the order given,
        capped by each charge's outstanding), the rest to ``member_credit``, then the FIFO
        offset of BR-08-12. Caller holds the fund lock."""
        wanted: list[tuple[Charge, int]] = []
        left = amount
        for cid, amt in (allocations or {}).items():
            c = await self.db.scalar(
                select(Charge)
                .where(Charge.id == uuid.UUID(cid), Charge.fund_id == fund.id)
                .with_for_update()
            )
            if c is None or c.user_id != user_id or left <= 0:
                continue
            take = min(int(amt), left)
            wanted.append((c, take))
            left -= take
        applied = await self._pay(wanted)
        paid = sum(applied.values())
        to_credit = amount - paid
        entry = await self.ledger.post(
            fund,
            "topup",
            [
                (await self.ledger.bank(fund.id), amount),
                (await self.ledger.receivable(fund.id, user_id), -paid),
                (await self.ledger.credit(fund.id, user_id), -to_credit),
            ],
            ref_type=ref_type,
            ref_id=ref_id,
            memo=memo,
            actor_id=actor_id,
            allocations=applied,
            occurred_at=occurred_at,
        )
        out = Receipt(entry.id, applied, to_credit)
        if to_credit:
            out.credit_applied = await self.apply_credit(fund, user_id, actor_id=actor_id)
        return out

    async def apply_credit(
        self, fund: Fund, user_id: uuid.UUID, *, actor_id: uuid.UUID | None = None
    ) -> dict[str, int]:
        """BR-08-12 step 3 / T6: prepaid credit pays open charges by ``due_date`` (FIFO)."""
        credit = await self.ledger.credit_of(fund.id, user_id)
        if credit <= 0:
            return {}
        wanted: list[tuple[Charge, int]] = []
        for c in await self.open_charges(fund.id, user_id, lock=True):
            if credit <= 0:
                break
            take = min(credit, c.outstanding)
            wanted.append((c, take))
            credit -= take
        applied = await self._pay(wanted)
        total = sum(applied.values())
        if total:
            await self.ledger.post(
                fund,
                "credit_apply",
                [
                    (await self.ledger.credit(fund.id, user_id), total),
                    (await self.ledger.receivable(fund.id, user_id), -total),
                ],
                ref_type="member",
                ref_id=user_id,
                memo="Cấn trừ tiền trả trước",
                actor_id=actor_id,
                allocations=applied,
            )
        return applied

    async def unpay(self, fund_id: uuid.UUID, allocations: dict[str, int]) -> dict[str, int]:
        """Reversal side of ``_pay``: re-opens the charges an entry had paid (BR-08-06)."""
        rows: list[tuple[Charge, int]] = []
        for cid, amt in allocations.items():
            c = await self.db.scalar(
                select(Charge)
                .where(Charge.id == uuid.UUID(cid), Charge.fund_id == fund_id)
                .with_for_update()
            )
            if c is not None:
                rows.append((c, int(amt)))
        return await self._pay(rows, reverse=True)


class StandingService:
    """BR-08-31: restricted when (oldest open charge overdue > N months OR debt > limit) and no
    active grace. Re-evaluated on every charge / payment / grace change and nightly."""

    def __init__(self, db: AsyncSession, charges: ChargeService | None = None) -> None:
        self.db = db
        self.charges = charges or ChargeService(db)

    async def policy(self, club_id: uuid.UUID) -> ClubFinancePolicy:
        p = await self.db.get(ClubFinancePolicy, club_id)
        if p is None:
            p = ClubFinancePolicy(club_id=club_id)
            self.db.add(p)
            await self.db.flush()
        return p

    async def active_grace(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> GracePeriod | None:
        return await self.db.scalar(
            select(GracePeriod).where(
                GracePeriod.fund_id == fund_id,
                GracePeriod.user_id == user_id,
                GracePeriod.status == "active",
            )
        )

    async def covered_outstanding(self, grace_id: uuid.UUID) -> int:
        return int(
            await self.db.scalar(
                select(
                    func.coalesce(
                        func.sum(Charge.amount - Charge.paid_amount - Charge.waived_amount), 0
                    )
                )
                .join(GracePeriodCharge, GracePeriodCharge.charge_id == Charge.id)
                .where(
                    GracePeriodCharge.grace_period_id == grace_id,
                    Charge.status.in_(OPEN_CHARGE_STATUSES),
                )
            )
            or 0
        )

    async def compute(
        self, fund: Fund, user_id: uuid.UUID, *, today: date | None = None
    ) -> tuple[str, int, date | None, str | None]:
        """(standing, debt, oldest open due date, reason)."""
        today = today or vn_today()
        p = await self.policy(fund.club_id)
        debt = await self.charges.debt(fund.id, user_id)
        oldest = await self.db.scalar(
            select(func.min(Charge.due_date)).where(
                Charge.fund_id == fund.id,
                Charge.user_id == user_id,
                Charge.status.in_(OPEN_CHARGE_STATUSES),
            )
        )
        reason = None
        if oldest is not None and oldest < months_before(today, p.restrict_after_months_overdue):
            reason = "overdue"
        elif debt > p.restrict_debt_over:
            reason = "debt_over"
        if reason is None:
            return "good", debt, oldest, None
        grace = await self.active_grace(fund.id, user_id)
        if grace is not None:
            return "good", debt, oldest, "grace"
        return "restricted", debt, oldest, reason

    async def evaluate(
        self, fund: Fund, user_id: uuid.UUID, *, today: date | None = None
    ) -> str | None:
        """Writes ``club_members.standing`` (any membership row of the club, incl. people who
        left — EC-03 keeps their debt visible) and settles a grace whose covered charges are
        paid. Returns the new standing, or None when the user was never a member."""
        grace = await self.active_grace(fund.id, user_id)
        if grace is not None and await self.covered_outstanding(grace.id) == 0:
            grace.status, grace.closed_at = "settled", utcnow()
            await self.db.flush()
            publish(
                self.db,
                "fund.grace_settled",
                "fund",
                fund.id,
                {"grace_id": str(grace.id), "user_id": str(user_id)},
            )
        standing, debt, _, reason = await self.compute(fund, user_id, today=today)
        m = await self.db.scalar(
            select(ClubMember)
            .where(ClubMember.club_id == fund.club_id, ClubMember.user_id == user_id)
            .order_by(ClubMember.joined_at.desc())
            .limit(1)
        )
        if m is None:
            return None
        if m.standing != standing:
            m.standing = standing
            await self.db.flush()
            publish(
                self.db,
                "fund.standing_changed",
                "club",
                fund.club_id,
                {
                    "user_id": str(user_id),
                    "member_id": str(m.id),
                    "standing": standing,
                    "debt": debt,
                    "reason": reason,
                },
            )
        return standing


def due_in(days: int, today: date | None = None) -> date:
    return (today or vn_today()) + timedelta(days=days)


def not_open(c: Charge) -> AppError:
    return AppError(
        422, "CHARGE_NOT_OPEN", "Khoản phải thu đã được trả hoặc miễn.", {"id": str(c.id)}
    )
