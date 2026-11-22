"""DebtService (F08 UC-08-09): who owes what, reminders (manual + scheduled).

The notifications module does not exist yet: a reminder is an outbox event
``fund.debt_reminder`` the notifications worker will turn into push + in-app messages."""

import uuid
from collections import defaultdict
from datetime import date, timedelta

from redis.asyncio import Redis
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.events import publish
from app.models import Charge, ClubMember, Fund, GracePeriod, OutboxEvent
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund_debt import (
    DebtRowOut,
    GraceBriefOut,
    MyDebtOut,
    RemindOut,
    RemindSkipOut,
)
from app.services.fund.charges import ChargeService
from app.services.fund.funds import charge_out, names_of
from app.services.fund.ledger import LedgerService, vn_today
from app.services.rbac.permissions import PermissionService

REMIND_WINDOW_S = 24 * 3600  # BR-08-33: manual reminder at most once per member per 24 h
AUTO_REMIND_BEFORE = 3  # D−3
AUTO_REMIND_EVERY = 7  # then every 7 days while overdue


def remind_key(fund_id: uuid.UUID, user_id: uuid.UUID) -> str:
    return f"fund:remind:{fund_id}:{user_id}"


def auto_remind_due(due: date, today: date) -> str | None:
    """BR-08-33 schedule: D−3, D0, then D+7, D+14… (None = no reminder today)."""
    delta = (today - due).days
    if delta == -AUTO_REMIND_BEFORE:
        return "before_due"
    if delta == 0:
        return "due_today"
    if delta > 0 and delta % AUTO_REMIND_EVERY == 0:
        return "overdue"
    return None


class DebtService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)

    async def _graces(
        self, fund_id: uuid.UUID, user_ids: list[uuid.UUID]
    ) -> dict[uuid.UUID, GraceBriefOut]:
        rows = list(
            (
                await self.db.scalars(
                    select(GracePeriod).where(
                        GracePeriod.fund_id == fund_id,
                        GracePeriod.user_id.in_(user_ids),
                        GracePeriod.status == "active",
                    )
                )
            ).all()
        )
        names = await names_of(self.db, [g.guarantor_id for g in rows])
        return {
            g.user_id: GraceBriefOut(
                id=g.id,
                guarantor_id=g.guarantor_id,
                guarantor_name=names.get(g.guarantor_id, "Thành viên"),
                covered_amount=g.covered_amount,
                starts_at=g.starts_at,
                ends_at=g.ends_at,
            )
            for g in rows
        }

    async def list_debts(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> list[DebtRowOut]:
        """Everyone with an open charge, biggest debt first (BR-08-34: members.view_debt)."""
        fund = await self.ledger.fund(fund_id)
        (await self.perms.context(fund.club_id, user_id)).require("members.view_debt")
        rows = (
            await self.db.execute(
                select(
                    Charge.user_id,
                    func.sum(Charge.amount - Charge.paid_amount - Charge.waived_amount),
                    func.count(),
                    func.min(Charge.due_date),
                )
                .where(Charge.fund_id == fund.id, Charge.status.in_(OPEN_CHARGE_STATUSES))
                .group_by(Charge.user_id)
            )
        ).all()
        uids = [r[0] for r in rows]
        if not uids:
            return []
        members: dict[uuid.UUID, ClubMember] = {}
        for m in (
            await self.db.scalars(
                select(ClubMember)
                .where(ClubMember.club_id == fund.club_id, ClubMember.user_id.in_(uids))
                .order_by(ClubMember.joined_at)
            )
        ).all():
            members[m.user_id] = m  # latest membership row wins
        names = await names_of(self.db, uids)
        graces = await self._graces(fund.id, uids)
        today = vn_today()
        out = []
        for uid, debt, n, oldest in rows:
            mem = members.get(uid)
            out.append(
                DebtRowOut(
                    user_id=uid,
                    member_id=mem.id if mem else None,
                    name=names.get(uid, "Thành viên"),
                    debt=int(debt),
                    open_charges=int(n),
                    oldest_due=oldest,
                    overdue=oldest is not None and oldest < today,
                    standing=mem.standing if mem else None,
                    grace=graces.get(uid),
                    left_club=mem is None or mem.status != "active",
                )
            )
        out.sort(key=lambda r: (-r.debt, r.name))
        return out

    async def mine(self, fund_id: uuid.UUID, user_id: uuid.UUID) -> MyDebtOut:
        fund = await self.ledger.fund(fund_id)
        ctx = (await self.perms.context(fund.club_id, user_id)).require("fund.view")
        charges = await self.charges.open_charges(fund.id, user_id)
        today = vn_today()
        oldest = charges[0].due_date if charges else None
        return MyDebtOut(
            debt=sum(c.outstanding for c in charges),
            credit=await self.ledger.credit_of(fund.id, user_id),
            oldest_due=oldest,
            overdue=oldest is not None and oldest < today,
            standing=ctx.member.standing if ctx.member else None,
            grace=(await self._graces(fund.id, [user_id])).get(user_id),
            charges=[charge_out(c, today) for c in charges],
        )

    async def _publish_reminder(
        self,
        fund: Fund,
        user_id: uuid.UUID,
        charges: list[Charge],
        *,
        source: str,
        by: uuid.UUID | None,
        day: date,
    ) -> None:
        publish(
            self.db,
            "fund.debt_reminder",
            "fund",
            fund.id,
            {
                "user_id": str(user_id),
                "club_id": str(fund.club_id),
                "debt": sum(c.outstanding for c in charges),
                "charges": [
                    {
                        "charge_id": str(c.id),
                        "title": c.title,
                        "outstanding": c.outstanding,
                        "due_date": c.due_date.isoformat(),
                    }
                    for c in charges
                ],
                "source": source,
                "by": str(by) if by else None,
                "day": day.isoformat(),
            },
        )

    async def remind(
        self, fund_id: uuid.UUID, user_id: uuid.UUID, targets: list[uuid.UUID], redis: Redis
    ) -> RemindOut:
        """POST /funds/{id}/reminders: one reminder per member per 24 h (E1)."""
        fund = await self.ledger.fund(fund_id)
        (await self.perms.context(fund.club_id, user_id)).require("fund.charge.remind")
        today = vn_today()
        sent: list[uuid.UUID] = []
        skipped: list[RemindSkipOut] = []
        for uid in dict.fromkeys(targets):
            charges = await self.charges.open_charges(fund.id, uid)
            if not charges:
                skipped.append(RemindSkipOut(user_id=uid, code="NO_DEBT"))
                continue
            if not await redis.set(remind_key(fund.id, uid), "1", nx=True, ex=REMIND_WINDOW_S):
                skipped.append(RemindSkipOut(user_id=uid, code="REMINDER_RATE_LIMITED"))
                continue
            await self._publish_reminder(fund, uid, charges, source="manual", by=user_id, day=today)
            sent.append(uid)
        if not sent and any(s.code == "REMINDER_RATE_LIMITED" for s in skipped):
            raise AppError(
                429,
                "REMINDER_RATE_LIMITED",
                "Đã nhắc thành viên này trong 24 giờ qua.",
                {"skipped": [s.model_dump(mode="json") for s in skipped]},
            )
        return RemindOut(sent=sent, skipped=skipped)

    async def auto_remind(self, fund: Fund, today: date) -> int:
        """BR-08-33 job step for one fund: one reminder per member per day, listing the charges
        whose schedule hits today. Re-runs the same day are no-ops (outbox lookup)."""
        due_by: dict[uuid.UUID, list[Charge]] = defaultdict(list)
        rows = (
            await self.db.scalars(
                select(Charge)
                .where(
                    Charge.fund_id == fund.id,
                    Charge.status.in_(OPEN_CHARGE_STATUSES),
                    Charge.due_date <= today + timedelta(days=AUTO_REMIND_BEFORE),
                )
                .order_by(Charge.due_date)
            )
        ).all()
        for c in rows:
            if auto_remind_due(c.due_date, today):
                due_by[c.user_id].append(c)
        if not due_by:
            return 0
        done = set(
            (
                await self.db.scalars(
                    select(OutboxEvent.payload["user_id"].astext).where(
                        OutboxEvent.event_type == "fund.debt_reminder",
                        OutboxEvent.aggregate_id == fund.id,
                        OutboxEvent.payload["source"].astext == "auto",
                        OutboxEvent.payload["day"].astext == today.isoformat(),
                    )
                )
            ).all()
        )
        n = 0
        for uid, charges in due_by.items():
            if str(uid) in done:
                continue
            await self._publish_reminder(fund, uid, charges, source="auto", by=None, day=today)
            n += 1
        return n
