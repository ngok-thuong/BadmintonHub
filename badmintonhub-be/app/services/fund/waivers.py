"""WaiverService (F08 UC-08-11): the chairman waives all or part of a receivable (T9)."""

import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.events import publish
from app.models import Charge, User
from app.models.enums import OPEN_CHARGE_STATUSES
from app.schemas.fund import ChargeOut
from app.schemas.fund_debt import WaiveIn
from app.services.fund.charges import (
    INCOME_FOR_KIND,
    ChargeService,
    StandingService,
    charge_status,
)
from app.services.fund.funds import charge_out
from app.services.fund.ledger import LedgerService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService
from app.services.rbac.step_up import StepUpService


class WaiverService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.ledger = LedgerService(db)
        self.charges = ChargeService(db, self.ledger)
        self.standing = StandingService(db, self.charges)

    async def waive(
        self,
        charge_id: uuid.UUID,
        user: User,
        data: WaiveIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> ChargeOut:
        c = await self.db.get(Charge, charge_id)
        if c is None:
            raise AppError(404, "CHARGE_NOT_FOUND", "Không tìm thấy khoản phải thu.")
        fund = await self.ledger.fund(c.fund_id)
        (await PermissionService(self.db).context(fund.club_id, user.id)).require(
            "fund.charge.waive"
        )
        if c.user_id == user.id:  # E2
            raise AppError(403, "WAIVER_SELF_FORBIDDEN", "Bạn không thể tự miễn khoản của mình.")
        fund = await self.ledger.lock(fund)
        c = await self.db.scalar(
            select(Charge)
            .where(Charge.id == charge_id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
        assert c is not None
        if c.status not in OPEN_CHARGE_STATUSES:  # E3
            raise AppError(
                409,
                "CHARGE_NOT_OPEN",
                "Khoản phải thu đã được trả hoặc miễn.",
                {"status": c.status},
            )
        amount = data.amount if data.amount is not None else c.outstanding
        if amount > c.outstanding:  # E1: what was paid cannot be waived (use a refund)
            raise AppError(
                422,
                "WAIVER_EXCEEDS_OUTSTANDING",
                "Số tiền miễn vượt phần còn nợ.",
                {"outstanding": c.outstanding},
            )
        ch = await step_up.consume(
            user, "fund.charge.waive", step_up_token, {"charge_id": charge_id, **data.model_dump()}
        )
        actor.auth_method, actor.step_up_id = "otp", ch.id
        before = {"status": c.status, "waived_amount": c.waived_amount}
        entry = await self.ledger.post(
            fund,
            "waiver",
            [
                (await self.ledger.account(fund.id, INCOME_FOR_KIND[c.kind]), amount),
                (await self.ledger.receivable(fund.id, c.user_id), -amount),
            ],
            ref_type="charge",
            ref_id=c.id,
            memo=data.reason,
            actor_id=user.id,
            allocations={str(c.id): amount},
        )
        c.waived_amount += amount
        c.status = charge_status(c)
        await self.db.flush()
        standing = await self.standing.evaluate(fund, c.user_id)
        await AuditService(self.db).record(
            fund.club_id,
            actor,
            "fund.charge.waive",
            "charge",
            c.id,
            before,
            {
                "status": c.status,
                "waived_amount": c.waived_amount,
                "amount": amount,
                "reason": data.reason,
                "entry_id": entry.id,
                "standing": standing,
            },
        )
        publish(
            self.db,
            "fund.charge_waived",
            "fund",
            fund.id,
            {
                "charge_id": str(c.id),
                "user_id": str(c.user_id),
                "amount": amount,
                "outstanding": c.outstanding,
            },
        )
        await self.db.refresh(c)
        return charge_out(c)
