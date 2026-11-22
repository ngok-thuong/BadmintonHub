"""Session settlement (F05 UC-05-10, F08 T5/T7'): one transaction books the session's costs out
of the bank, a receivable per chargeable player, penalties (BR-05-18), the prepaid offset, then
consumes the hold and marks the session ``settled``."""

import uuid
from collections import defaultdict
from dataclasses import dataclass, field

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import Charge, ExpenseRequest, SessionExpense, SessionRegistration, User
from app.services.fund.charges import ChargeService, StandingService, due_in
from app.services.fund.ledger import LedgerService, period_of
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.step_up import StepUpService
from app.services.sessions import slots
from app.services.sessions.rules import local_date
from app.services.sessions.service import SessionService, eff_status

SESSION_FEE_DUE_DAYS = 3  # F05 Q-05: settle date + 3 days


@dataclass
class SettledCharge:
    charge_id: uuid.UUID
    user_id: uuid.UUID
    kind: str
    amount: int
    paid_from_credit: int
    outstanding: int


@dataclass
class Settlement:
    session_id: uuid.UUID
    total: int
    subsidy: int
    per_head: int
    chargeable_count: int
    collected: int
    expense_entry_id: uuid.UUID | None
    charge_entry_id: uuid.UUID | None
    charges: list[SettledCharge] = field(default_factory=list)


class SettlementService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.sessions = SessionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    async def settle(
        self,
        session_id: uuid.UUID,
        user: User,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> Settlement:
        s = await self.sessions.get(session_id, lock=True)
        ctx = await self.sessions.context(s, user.id)
        ctx.require("session.settle")
        if s.status == "settled":
            raise AppError(409, "SESSION_ALREADY_SETTLED", "Buổi đã tất toán.")
        now = utcnow()
        if s.status == "cancelled" or eff_status(
            s, await slots.holders(self.db, s.id), now
        ) not in ("finished",):
            raise AppError(409, "SESSION_NOT_FINISHED", "Buổi chưa kết thúc.")
        assert s.club_id is not None
        fund = await self.ledger.fund_of_club(s.club_id, lock=True)
        if fund.bank_linked_at is None:
            raise AppError(
                409, "FUND_BANK_NOT_LINKED", "Quỹ CLB chưa liên kết tài khoản ngân hàng."
            )
        expenses = list(
            (
                await self.db.scalars(
                    select(SessionExpense).where(SessionExpense.session_id == s.id)
                )
            ).all()
        )
        total = sum(e.amount for e in expenses)
        if total <= 0:
            raise AppError(422, "SESSION_NO_EXPENSES", "Buổi chưa có dòng chi phí nào.")
        policy = await self.standing.policy(s.club_id)
        if total >= policy.dual_approval_threshold and ctx.role != "chairman":  # BR-05-24
            raise AppError(
                403,
                "SETTLE_CHAIRMAN_REQUIRED",
                "Chi phí từ ngưỡng duyệt 2 cấp trở lên cần Chủ nhiệm tất toán.",
                {"threshold": policy.dual_approval_threshold},
            )
        ch = await step_up.consume(user, "session.settle", step_up_token, {"session_id": s.id})
        actor.auth_method, actor.step_up_id = "otp", ch.id

        prev = await self.sessions._preview(s)  # noqa: SLF001 - same module family
        per_head = prev.per_head
        regs = list(
            (
                await self.db.scalars(
                    select(SessionRegistration).where(SessionRegistration.session_id == s.id)
                )
            ).all()
        )
        fee_statuses = (
            ("checked_in", "no_show", "registered")
            if s.cost_split == "equal_registered"
            else ("checked_in",)
        )
        fee_users: list[uuid.UUID] = []
        penalty_users: list[uuid.UUID] = []
        for r in regs:
            if r.user_id is None:  # walk-in guests without an account pay cash (F05 Q-06)
                continue
            if r.status in fee_statuses:
                fee_users.append(r.user_id)
            elif r.status == "no_show" or (r.status == "cancelled" and not r.cancel_fee_waived):
                penalty_users.append(r.user_id)  # BR-05-18

        # T7': the costs leave the bank (the hold is consumed below). Costs already paid
        # through expense requests linked to this session (UC-08-07 A1) are not booked twice.
        by_cat: dict[str, int] = defaultdict(int)
        for e in expenses:
            by_cat[e.category] += e.amount
        for cat, paid in (
            await self.db.execute(
                select(ExpenseRequest.category, ExpenseRequest.amount).where(
                    ExpenseRequest.session_id == s.id, ExpenseRequest.status == "paid"
                )
            )
        ).all():
            by_cat[cat] = max(0, by_cat[cat] - paid)
        payout = sum(by_cat.values())
        expense_entry = None
        if payout:
            expense_entry = await self.ledger.post(
                fund,
                "expense_payout",
                [
                    *[
                        (await self.ledger.account(fund.id, "expense", None, c), v)
                        for c, v in by_cat.items()
                        if v
                    ],
                    (await self.ledger.bank(fund.id), -payout),
                ],
                ref_type="session",
                ref_id=s.id,
                memo=f"Chi phí buổi {s.title}",
                actor_id=user.id,
            )

        # T5: one session_charge entry, a receivable line per player.
        day = local_date(s.start_at)
        title = f"Buổi {day.strftime('%d/%m')}"
        due = due_in(SESSION_FEE_DUE_DAYS)
        created: list[Charge] = []
        lines = []
        if per_head > 0:
            for uid in fee_users:
                created.append(
                    await self.charges.create(
                        fund,
                        uid,
                        "session_fee",
                        title,
                        per_head,
                        due,
                        period=period_of(day),
                        session_id=s.id,
                        actor_id=user.id,
                        post=False,
                    )
                )
            for uid in penalty_users:
                created.append(
                    await self.charges.create(
                        fund,
                        uid,
                        "session_penalty",
                        f"Phạt huỷ muộn / vắng · {title}",
                        per_head,
                        due,
                        period=period_of(day),
                        session_id=s.id,
                        actor_id=user.id,
                        post=False,
                    )
                )
        charged = sum(c.amount for c in created)
        charge_entry = None
        if charged:
            for c in created:
                lines.append((await self.ledger.receivable(fund.id, c.user_id), c.amount))
            if s.fund_subsidy:
                lines.append((await self.ledger.account(fund.id, "subsidy"), s.fund_subsidy))
            lines.append(
                (await self.ledger.account(fund.id, "income_session"), -(charged + s.fund_subsidy))
            )
            charge_entry = await self.ledger.post(
                fund,
                "session_charge",
                lines,
                ref_type="session",
                ref_id=s.id,
                memo=title,
                actor_id=user.id,
                allocations={str(c.id): c.amount for c in created},
            )

        hold = await self.ledger.active_hold(session_id=s.id)
        if hold is not None:
            await self.ledger.close_hold(fund, hold, "consumed")
        s.status, s.settled_by, s.settled_at = "settled", user.id, now
        s.version += 1
        await self.db.flush()

        out = Settlement(
            session_id=s.id,
            total=total,
            subsidy=s.fund_subsidy,
            per_head=per_head,
            chargeable_count=len(fee_users),
            collected=charged,
            expense_entry_id=expense_entry.id if expense_entry else None,
            charge_entry_id=charge_entry.id if charge_entry else None,
        )
        for uid in {c.user_id for c in created}:
            credit = await self.charges.apply_credit(fund, uid, actor_id=user.id)
            for c in created:
                if c.user_id == uid:
                    out.charges.append(
                        SettledCharge(
                            c.id, uid, c.kind, c.amount, credit.get(str(c.id), 0), c.outstanding
                        )
                    )
            await self.standing.evaluate(fund, uid)

        await AuditService(self.db).record(
            s.club_id,
            actor,
            "session.settle",
            "session",
            s.id,
            {"status": "finished"},
            {
                "status": "settled",
                "total": total,
                "per_head": per_head,
                "charges": len(created),
                "collected": charged,
            },
        )
        publish(
            self.db,
            "session.settled",
            "session",
            s.id,
            {
                "club_id": str(s.club_id),
                "per_head": per_head,
                "charges": [
                    {"user_id": str(c.user_id), "amount": c.amount, "outstanding": c.outstanding}
                    for c in out.charges
                ],
            },
        )
        publish(self.db, "fund.balance_changed", "fund", fund.id, {"balance": fund.balance_cache})
        return out
