"""DuesService (F08 UC-08-08): monthly dues per active member and manual charges.

Idempotent through the I-17 unique index ``(fund_id, user_id, kind, period) WHERE
kind='monthly_dues'``: a pre-check skips existing rows, and a race lands in a savepoint whose
IntegrityError is swallowed. Each member is its own savepoint, so one failure never blocks
the others (E1)."""

import uuid
from datetime import date

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.events import publish
from app.models import Charge, Club, ClubMember, Fund, User
from app.schemas.fund import ChargeOut
from app.schemas.fund_debt import ManualChargeIn
from app.services.fund.charges import ChargeService, StandingService
from app.services.fund.funds import charge_out
from app.services.fund.ledger import LedgerService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService


def dues_title(period: str) -> str:
    return f"Quỹ tháng {int(period[5:7])}"


def due_date_of(period: str, due_day: int) -> date:
    return date(int(period[:4]), int(period[5:7]), min(max(due_day, 1), 28))


def charge_exists(user_ids: list[uuid.UUID]) -> AppError:
    return AppError(
        409,
        "CHARGE_ALREADY_EXISTS",
        "Thành viên đã có khoản quỹ tháng của kỳ này.",
        {"user_ids": [str(u) for u in user_ids]},
    )


class DuesService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    async def _exists(self, fund_id: uuid.UUID, user_id: uuid.UUID, period: str) -> bool:
        return (
            await self.db.scalar(
                select(Charge.id).where(
                    Charge.fund_id == fund_id,
                    Charge.user_id == user_id,
                    Charge.kind == "monthly_dues",
                    Charge.period == period,
                )
            )
        ) is not None

    async def active_members(self, club_id: uuid.UUID) -> list[uuid.UUID]:
        return list(
            (
                await self.db.scalars(
                    select(ClubMember.user_id)
                    .where(ClubMember.club_id == club_id, ClubMember.status == "active")
                    .order_by(ClubMember.joined_at)
                )
            ).all()
        )

    async def issue(
        self,
        fund: Fund,
        user_id: uuid.UUID,
        period: str,
        amount: int,
        due: date,
        *,
        title: str | None = None,
        actor_id: uuid.UUID | None = None,
    ) -> Charge | None:
        """One member's dues (T4) + prepaid offset + standing. None when it already exists."""
        if await self._exists(fund.id, user_id, period):
            return None
        try:
            async with self.db.begin_nested():
                c = await self.charges.create(
                    fund,
                    user_id,
                    "monthly_dues",
                    title or dues_title(period),
                    amount,
                    due,
                    period=period,
                    actor_id=actor_id,
                )
        except IntegrityError:
            self.ledger._accounts.clear()  # noqa: SLF001 - ids cached inside the savepoint
            return None  # a concurrent run created it (I-17)
        await self.charges.apply_credit(fund, user_id, actor_id=actor_id)
        await self.standing.evaluate(fund, user_id)
        publish(
            self.db,
            "fund.dues_issued",
            "fund",
            fund.id,
            {
                "charge_id": str(c.id),
                "user_id": str(user_id),
                "period": period,
                "amount": amount,
                "due_date": due.isoformat(),
                "outstanding": c.outstanding,
            },
        )
        return c

    async def generate(self, club_id: uuid.UUID, period: str) -> list[Charge]:
        """Dues of ``period`` for every active member (job ``dues_generate``, or by hand)."""
        club = await self.db.get(Club, club_id)
        if club is None or not club.monthly_dues:
            return []
        fund = await self.ledger.fund_of_club(club_id, lock=True)
        if fund.bank_linked_at is None:  # the fund is not in use yet
            return []
        policy = await self.standing.policy(club_id)
        due = due_date_of(period, policy.dues_due_day)
        out = []
        for uid in await self.active_members(club_id):
            c = await self.issue(fund, uid, period, club.monthly_dues, due)
            if c is not None:
                out.append(c)
        return out

    async def manual(
        self, fund_id: uuid.UUID, user: User, data: ManualChargeIn, actor: AuditActor
    ) -> list[ChargeOut]:
        """POST /funds/{id}/charges (fund.payment.confirm): e.g. a member who joined after the
        dues run (UC-08-08 A2, Q-05: no pro-rata)."""
        fund = await self.ledger.fund(fund_id)
        (await PermissionService(self.db).context(fund.club_id, user.id)).require(
            "fund.payment.confirm"
        )
        if data.kind == "monthly_dues" and data.period is None:
            raise AppError(
                422,
                "VALIDATION_ERROR",
                "Quỹ tháng cần kỳ (period).",
                {"fields": [{"field": "period", "msg": "required"}]},
            )
        user_ids = list(dict.fromkeys(data.user_ids))
        members = set(
            (
                await self.db.scalars(
                    select(ClubMember.user_id).where(
                        ClubMember.club_id == fund.club_id,
                        ClubMember.user_id.in_(user_ids),
                        ClubMember.status == "active",
                    )
                )
            ).all()
        )
        missing = [u for u in user_ids if u not in members]
        if missing:
            raise AppError(
                422,
                "MEMBER_NOT_FOUND",
                "Có người không phải thành viên CLB.",
                {"user_ids": [str(u) for u in missing]},
            )
        fund = await self.ledger.lock(fund)
        if data.kind == "monthly_dues":
            assert data.period is not None
            dup = [u for u in user_ids if await self._exists(fund.id, u, data.period)]
            if dup:
                raise charge_exists(dup)
        created: list[Charge] = []
        for uid in user_ids:
            if data.kind == "monthly_dues":
                assert data.period is not None
                c = await self.issue(
                    fund,
                    uid,
                    data.period,
                    data.amount,
                    data.due_date,
                    title=data.title,
                    actor_id=user.id,
                )
                if c is None:
                    raise charge_exists([uid])
            else:
                c = await self.charges.create(
                    fund,
                    uid,
                    "other",
                    data.title,
                    data.amount,
                    data.due_date,
                    period=data.period,
                    actor_id=user.id,
                )
                await self.charges.apply_credit(fund, uid, actor_id=user.id)
                await self.standing.evaluate(fund, uid)
            created.append(c)
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "fund.charge.create",
            "fund",
            fund.id,
            None,
            {
                "kind": data.kind,
                "title": data.title,
                "amount": data.amount,
                "period": data.period,
                "charge_ids": [c.id for c in created],
            },
        )
        for c in created:
            await self.db.refresh(c)
        return [charge_out(c) for c in created]
