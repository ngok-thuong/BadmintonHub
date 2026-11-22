"""Fund jobs (F08 UC-08-07 A4, UC-08-08, UC-08-09, UC-08-10; ASYNC-INTEGRATIONS §1).

All idempotent and safe to re-run: dues rely on the I-17 unique index, reminders and payout
nudges look for the outbox event of the same day / request, grace expiry and expense TTL only
move rows still in their "before" state. Each unit of work runs in its own transaction, so one
failure leaves the others done (UC-08-08 E1). Times are server-side, Asia/Ho_Chi_Minh (EC-08).
"""

import uuid
from datetime import datetime, timedelta

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.core.events import publish
from app.models import (
    Charge,
    Club,
    ClubFinancePolicy,
    ClubMember,
    ExpenseRequest,
    Fund,
    GracePeriod,
    OutboxEvent,
)
from app.models.enums import OPEN_CHARGE_STATUSES
from app.services.fund.charges import StandingService
from app.services.fund.debts import DebtService
from app.services.fund.dues import DuesService, due_date_of
from app.services.fund.expenses import APPROVED_PAYOUT_REMIND, APPROVED_TTL
from app.services.fund.grace import GraceService
from app.services.fund.ledger import LedgerService, period_of, vn_today
from app.services.rbac.audit import SYSTEM, AuditService

BATCH = 200


async def dues_generate(sm: async_sessionmaker[AsyncSession], now: datetime | None = None) -> int:
    """UC-08-08: 00:05 VN on ``dues_day_of_month``, dues for every active member."""
    now = now or utcnow()
    today = vn_today(now)
    period = period_of(today)
    async with sm() as db:
        clubs = (
            await db.execute(
                select(Club.id, Club.monthly_dues, ClubFinancePolicy.dues_due_day)
                .join(ClubFinancePolicy, ClubFinancePolicy.club_id == Club.id)
                .join(Fund, Fund.club_id == Club.id)
                .where(
                    Club.deleted_at.is_(None),
                    Club.monthly_dues > 0,
                    ClubFinancePolicy.dues_day_of_month == today.day,
                    Fund.bank_linked_at.is_not(None),
                )
            )
        ).all()
    created = 0
    for club_id, amount, due_day in clubs:
        async with sm() as db:
            members = await DuesService(db).active_members(club_id)
        due = due_date_of(period, due_day)
        for uid in members:  # one transaction per member (E1)
            async with sm() as db:
                svc = DuesService(db)
                fund = await svc.ledger.fund_of_club(club_id, lock=True)
                if await svc.issue(fund, uid, period, amount, due) is not None:
                    created += 1
                await db.commit()
    return created


async def debt_evaluate_standing(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> int:
    """BR-08-31 nightly at 00:10 VN (overdue age changes with the date). Returns how many
    standings changed."""
    today = vn_today(now)
    async with sm() as db:
        funds = list((await db.execute(select(Fund.id, Fund.club_id))).all())
    changed = 0
    for fund_id, club_id in funds:
        async with sm() as db:
            users = set(
                (
                    await db.scalars(
                        select(Charge.user_id)
                        .where(Charge.fund_id == fund_id, Charge.status.in_(OPEN_CHARGE_STATUSES))
                        .distinct()
                    )
                ).all()
            )
            users |= set(
                (
                    await db.scalars(
                        select(GracePeriod.user_id).where(
                            GracePeriod.fund_id == fund_id, GracePeriod.status == "active"
                        )
                    )
                ).all()
            )
            users |= set(
                (
                    await db.scalars(
                        select(ClubMember.user_id).where(
                            ClubMember.club_id == club_id, ClubMember.standing == "restricted"
                        )
                    )
                ).all()
            )
            if not users:
                continue
            fund = await db.get(Fund, fund_id)
            assert fund is not None
            standing = StandingService(db)
            before = dict(
                (
                    await db.execute(
                        select(ClubMember.user_id, ClubMember.standing).where(
                            ClubMember.club_id == club_id, ClubMember.user_id.in_(users)
                        )
                    )
                ).all()
            )
            for uid in users:
                st = await standing.evaluate(fund, uid, today=today)
                if st is not None and before.get(uid) != st:
                    changed += 1
            await db.commit()
    return changed


async def debt_auto_remind(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> int:
    """BR-08-33: D−3, D0, then every 7 days overdue → ``fund.debt_reminder`` events."""
    today = vn_today(now)
    async with sm() as db:
        fund_ids = list(
            (
                await db.scalars(
                    select(Fund.id).where(
                        Fund.bank_linked_at.is_not(None),
                        Fund.id.in_(
                            select(Charge.fund_id).where(Charge.status.in_(OPEN_CHARGE_STATUSES))
                        ),
                    )
                )
            ).all()
        )
    sent = 0
    for fid in fund_ids:
        async with sm() as db:
            fund = await db.get(Fund, fid)
            assert fund is not None
            sent += await DebtService(db).auto_remind(fund, today)
            await db.commit()
    return sent


async def grace_expire(sm: async_sessionmaker[AsyncSession], now: datetime | None = None) -> int:
    """UC-08-10 step 6, every 5 minutes: graces past ``ends_at``."""
    now = now or utcnow()
    async with sm() as db:
        ids = list(
            (
                await db.scalars(
                    select(GracePeriod.id)
                    .where(GracePeriod.status == "active", GracePeriod.ends_at < now)
                    .order_by(GracePeriod.ends_at)
                    .limit(BATCH)
                )
            ).all()
        )
    done = 0
    for gid in ids:
        async with sm() as db:
            if await GraceService(db).expire(gid, now) is not None:
                done += 1
            await db.commit()
    return done


async def expense_ttl(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> dict[str, int]:
    """§5.4 / UC-08-07 A4, daily: pending past ``expense_pending_ttl_days`` → cancelled;
    approved and unpaid for 30 days → cancelled + hold released; for 7 days → a nudge
    (``fund.expense_payout_overdue``, once per request)."""
    now = now or utcnow()
    out = {"pending_cancelled": 0, "approved_cancelled": 0, "payout_reminded": 0}
    async with sm() as db:
        rows = (
            await db.execute(
                select(ExpenseRequest.id, ExpenseRequest.status)
                .join(Fund, Fund.id == ExpenseRequest.fund_id)
                .join(ClubFinancePolicy, ClubFinancePolicy.club_id == Fund.club_id)
                .where(
                    or_(
                        (ExpenseRequest.status == "pending")
                        & (
                            ExpenseRequest.submitted_at
                            + func.make_interval(
                                0, 0, 0, ClubFinancePolicy.expense_pending_ttl_days
                            )
                            < now
                        ),
                        (ExpenseRequest.status == "approved")
                        & (ExpenseRequest.decided_at < now - APPROVED_PAYOUT_REMIND),
                    )
                )
                .limit(BATCH)
            )
        ).all()
    for eid, _ in rows:
        async with sm() as db:
            res = await _expense_ttl_one(db, eid, now)
            if res:
                out[res] += 1
            await db.commit()
    return out


async def _expense_ttl_one(db: AsyncSession, eid: uuid.UUID, now: datetime) -> str | None:
    req = await db.scalar(
        select(ExpenseRequest)
        .where(ExpenseRequest.id == eid)
        .with_for_update(skip_locked=True)
        .execution_options(populate_existing=True)
    )
    if req is None:
        return None
    ledger = LedgerService(db)
    fund = await ledger.fund(req.fund_id)
    if req.status == "pending":
        policy = await db.get(ClubFinancePolicy, fund.club_id)
        ttl = timedelta(days=policy.expense_pending_ttl_days if policy else 14)
        if req.submitted_at is None or req.submitted_at >= now - ttl:
            return None
        req.status = "cancelled"
        await db.flush()
        await AuditService(db).record(
            fund.club_id,
            SYSTEM,
            "expense.expire",
            "expense_request",
            req.id,
            {"status": "pending"},
            {"status": "cancelled"},
        )
        publish(
            db,
            "expense.updated",
            "fund",
            fund.id,
            {"expense_request_id": str(req.id), "status": "cancelled", "reason": "ttl"},
        )
        return "pending_cancelled"
    if req.status != "approved" or req.decided_at is None:
        return None
    if req.decided_at < now - APPROVED_TTL:
        fund = await ledger.lock(fund)
        hold = await ledger.active_hold(expense_request_id=req.id)
        if hold is not None:
            await ledger.close_hold(fund, hold, "released")
        req.status = "cancelled"
        await db.flush()
        await AuditService(db).record(
            fund.club_id,
            SYSTEM,
            "expense.expire",
            "expense_request",
            req.id,
            {"status": "approved"},
            {"status": "cancelled", "hold_released": hold.id if hold else None},
        )
        publish(
            db,
            "expense.updated",
            "fund",
            fund.id,
            {"expense_request_id": str(req.id), "status": "cancelled", "reason": "unpaid_30d"},
        )
        publish(db, "fund.balance_changed", "fund", fund.id, {"held": fund.held_cache})
        return "approved_cancelled"
    seen = await db.scalar(
        select(OutboxEvent.id).where(
            OutboxEvent.event_type == "fund.expense_payout_overdue",
            OutboxEvent.aggregate_id == fund.id,
            OutboxEvent.payload["expense_request_id"].astext == str(req.id),
        )
    )
    if seen is not None:
        return None
    publish(
        db,
        "fund.expense_payout_overdue",
        "fund",
        fund.id,
        {
            "expense_request_id": str(req.id),
            "code": req.code,
            "amount": req.amount,
            "approved_at": req.decided_at.isoformat(),
        },
    )
    return "payout_reminded"
