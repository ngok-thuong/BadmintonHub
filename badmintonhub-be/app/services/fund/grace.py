"""GraceService (F08 UC-08-10): 7-day grace backed by the chairman's guarantee.

Expiry follows the BR-08-39 proposal (decision D-05 is still open): what is left of the covered
charges moves to the guarantor (T11 ``guarantee_transfer``: Dr receivable(guarantor) /
Cr receivable(debtor)), the debtor's covered charges become ``written_off`` (their paid /
waived numbers are kept) and the guarantor gets an ``other`` charge due in 3 days. The personal
debt between the two people is not tracked in the club ledger (Q-01)."""

import uuid
from datetime import UTC, datetime, time, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.permissions import CN
from app.models import Charge, ClubMember, Fund, GracePeriod, GracePeriodCharge, User
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund_debt import GraceIn, GraceOut
from app.services.fund.charges import ChargeService, StandingService, due_in
from app.services.fund.funds import names_of
from app.services.fund.ledger import LedgerService, vn_today
from app.services.rbac.audit import SYSTEM, AuditActor, AuditService
from app.services.rbac.permissions import PermissionService
from app.services.rbac.step_up import StepUpService
from app.services.sessions.rules import VN_TZ

GUARANTOR_DUE_DAYS = 3  # BR-08-39


def grace_ends_at(start: datetime, days: int) -> datetime:
    """BR-08-35: 23:59:59 Asia/Ho_Chi_Minh of (start date + ``days``)."""
    d = start.astimezone(VN_TZ).date() + timedelta(days=days)
    return datetime.combine(d, time(23, 59, 59), VN_TZ).astimezone(UTC)


def guarantor_must_be_chairman() -> AppError:
    return AppError(
        403,
        "GUARANTOR_MUST_BE_CHAIRMAN",
        "Chỉ Chủ nhiệm được cấp ân hạn và bảo lãnh cho thành viên khác.",
    )


class GraceService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    async def _charge_ids(self, grace_id: uuid.UUID) -> list[uuid.UUID]:
        return list(
            (
                await self.db.scalars(
                    select(GracePeriodCharge.charge_id).where(
                        GracePeriodCharge.grace_period_id == grace_id
                    )
                )
            ).all()
        )

    async def out(self, g: GracePeriod, standing: str | None) -> GraceOut:
        return GraceOut(
            id=g.id,
            fund_id=g.fund_id,
            user_id=g.user_id,
            guarantor_id=g.guarantor_id,
            covered_amount=g.covered_amount,
            starts_at=g.starts_at,
            ends_at=g.ends_at,
            status=g.status,
            note=g.note,
            charge_ids=await self._charge_ids(g.id),
            guarantor_charge_id=g.guarantor_charge_id,
            closed_at=g.closed_at,
            standing=standing,
        )

    async def grant(
        self,
        club_id: uuid.UUID,
        member_id: uuid.UUID,
        user: User,
        data: GraceIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> GraceOut:
        ctx = await self.perms.context(club_id, user.id)
        if ctx.role != CN or not ctx.can("fund.grace.grant"):  # E4, BR-08-36
            if not ctx.is_member:
                ctx.require("fund.grace.grant")
            raise guarantor_must_be_chairman()
        m = await self.db.scalar(
            select(ClubMember).where(ClubMember.id == member_id, ClubMember.club_id == club_id)
        )
        if m is None or m.status != "active":
            raise AppError(404, "MEMBER_NOT_FOUND", "Không tìm thấy thành viên.")
        if m.user_id == user.id:
            raise guarantor_must_be_chairman()
        if not data.commit:  # E3: the box is never pre-ticked
            raise AppError(422, "GRACE_COMMIT_REQUIRED", "Cần xác nhận cam kết bảo lãnh.")
        fund = await self.ledger.fund_of_club(club_id, lock=True)
        if await self.standing.active_grace(fund.id, m.user_id) is not None:  # E1
            raise AppError(409, "GRACE_ALREADY_ACTIVE", "Thành viên đang trong thời gian ân hạn.")
        charges = await self.charges.open_charges(fund.id, m.user_id, lock=True)
        debt = sum(c.outstanding for c in charges)
        if debt <= 0:  # E5
            raise AppError(409, "DEBT_ALREADY_SETTLED", "Thành viên đã trả hết nợ.")
        standing, _, _, _ = await self.standing.compute(fund, m.user_id)
        if standing != "restricted":  # E2
            raise AppError(
                422, "GRACE_NOT_ELIGIBLE", "Chỉ cấp ân hạn cho thành viên đang bị hạn chế quyền."
            )
        ch = await step_up.consume(
            user, "fund.grace.grant", step_up_token, {"member_id": member_id, **data.model_dump()}
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        policy = await self.standing.policy(club_id)
        now = utcnow()
        g = GracePeriod(
            fund_id=fund.id,
            user_id=m.user_id,
            guarantor_id=user.id,
            covered_amount=debt,  # BR-08-37: only the debt frozen now is guaranteed
            starts_at=now,
            ends_at=grace_ends_at(now, policy.grace_days),
            status="active",
            note=data.note,
        )
        self.db.add(g)
        await self.db.flush()
        self.db.add_all(GracePeriodCharge(grace_period_id=g.id, charge_id=c.id) for c in charges)
        await self.db.flush()
        new_standing = await self.standing.evaluate(fund, m.user_id)
        await AuditService(self.db).record(
            club_id,
            actor,
            "fund.grace.grant",
            "grace_period",
            g.id,
            {"standing": standing},
            {
                "user_id": m.user_id,
                "covered_amount": debt,
                "ends_at": g.ends_at,
                "charge_ids": [c.id for c in charges],
                "note": data.note,
            },
        )
        publish(
            self.db,
            "fund.grace_granted",
            "fund",
            fund.id,
            {
                "grace_id": str(g.id),
                "user_id": str(m.user_id),
                "guarantor_id": str(user.id),
                "covered_amount": debt,
                "ends_at": g.ends_at.isoformat(),
            },
        )
        return await self.out(g, new_standing)

    async def cancel(self, grace_id: uuid.UUID, user: User, actor: AuditActor) -> GraceOut:
        """UC-08-10 A2: the chairman ends the grace early; standing is re-evaluated."""
        g = await self.db.scalar(
            select(GracePeriod)
            .where(GracePeriod.id == grace_id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
        if g is None:
            raise AppError(404, "GRACE_NOT_FOUND", "Không tìm thấy ân hạn.")
        fund = await self.ledger.fund(g.fund_id)
        (await self.perms.context(fund.club_id, user.id)).require("fund.grace.grant")
        if g.status != "active":
            raise AppError(
                409, "GRACE_NOT_ACTIVE", "Ân hạn không còn hiệu lực.", {"status": g.status}
            )
        g.status, g.closed_at = "cancelled", utcnow()
        await self.db.flush()
        standing = await self.standing.evaluate(fund, g.user_id)
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "fund.grace.cancel",
            "grace_period",
            g.id,
            {"status": "active"},
            {"status": "cancelled", "standing": standing},
        )
        publish(
            self.db,
            "fund.grace_cancelled",
            "fund",
            fund.id,
            {"grace_id": str(g.id), "user_id": str(g.user_id)},
        )
        return await self.out(g, standing)

    async def expire(self, grace_id: uuid.UUID, now: datetime | None = None) -> str | None:
        """Job step for one grace whose ``ends_at`` has passed. Returns the new status, or None
        when there was nothing to do (already closed / not yet due)."""
        now = now or utcnow()
        fund_id = await self.db.scalar(
            select(GracePeriod.fund_id).where(GracePeriod.id == grace_id)
        )
        if fund_id is None:
            return None
        # Same lock order as payments (fund, then grace) — a receipt may settle this grace.
        fund: Fund = await self.ledger.fund(fund_id, lock=True)
        g = await self.db.scalar(
            select(GracePeriod)
            .where(GracePeriod.id == grace_id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
        if g is None or g.status != "active" or g.ends_at >= now:
            return None
        covered = list(
            (
                await self.db.scalars(
                    select(Charge)
                    .join(GracePeriodCharge, GracePeriodCharge.charge_id == Charge.id)
                    .where(
                        GracePeriodCharge.grace_period_id == g.id,
                        Charge.status.in_(OPEN_CHARGE_STATUSES),
                    )
                    .order_by(Charge.due_date)
                    .with_for_update(of=Charge)
                )
            ).all()
        )
        remaining = sum(c.outstanding for c in covered)
        g.closed_at = now
        if remaining <= 0:
            g.status = "settled"
            await self.db.flush()
            await self.standing.evaluate(fund, g.user_id)
            await AuditService(self.db).record(
                fund.club_id,
                SYSTEM,
                "fund.grace.expire",
                "grace_period",
                g.id,
                {"status": "active"},
                {"status": "settled"},
            )
            publish(
                self.db,
                "fund.grace_settled",
                "fund",
                fund.id,
                {"grace_id": str(g.id), "user_id": str(g.user_id)},
            )
            return "settled"
        names = await names_of(self.db, [g.user_id])
        debtor = names.get(g.user_id, "thành viên")
        written = {str(c.id): c.outstanding for c in covered}
        entry = await self.ledger.post(
            fund,
            "guarantee_transfer",
            [
                (await self.ledger.receivable(fund.id, g.guarantor_id), remaining),
                (await self.ledger.receivable(fund.id, g.user_id), -remaining),
            ],
            ref_type="grace_period",
            ref_id=g.id,
            memo=f"Chuyển nợ bảo lãnh cho {debtor}",
            allocations=written,
        )
        for c in covered:
            c.status = "written_off"
        await self.db.flush()
        gc = await self.charges.create(
            fund,
            g.guarantor_id,
            "other",
            f"Bảo lãnh cho {debtor}",
            remaining,
            due_in(GUARANTOR_DUE_DAYS, vn_today(now)),
            post=False,  # the receivable was booked by the guarantee_transfer entry
        )
        g.status, g.guarantor_charge_id = "expired_guarantor_charged", gc.id
        await self.db.flush()
        await self.charges.apply_credit(fund, g.guarantor_id)
        await self.standing.evaluate(fund, g.user_id)
        await self.standing.evaluate(fund, g.guarantor_id)
        await AuditService(self.db).record(
            fund.club_id,
            SYSTEM,
            "fund.grace.expire",
            "grace_period",
            g.id,
            {"status": "active"},
            {
                "status": g.status,
                "remaining": remaining,
                "entry_id": entry.id,
                "written_off": written,
                "guarantor_charge_id": gc.id,
            },
        )
        publish(
            self.db,
            "fund.guarantor_charged",
            "fund",
            fund.id,
            {
                "grace_id": str(g.id),
                "user_id": str(g.user_id),
                "guarantor_id": str(g.guarantor_id),
                "amount": remaining,
                "charge_id": str(gc.id),
                "due_date": gc.due_date.isoformat(),
            },
        )
        return g.status
