"""Club fund, receivables part (F08 UC-08-08…11): manual charges, debts, reminders, grace
periods and waivers."""

import uuid

from fastapi import APIRouter, Request, Response, status

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.api.v1.endpoints.fund import IdemKey
from app.core.deps import DbSession, Onboarded, RedisDep, StepUpToken
from app.core.idempotency import Idempotency
from app.schemas.fund import ChargeOut
from app.schemas.fund_debt import (
    DebtRowOut,
    GraceIn,
    GraceOut,
    ManualChargeIn,
    MyDebtOut,
    RemindIn,
    RemindOut,
    WaiveIn,
)
from app.services.fund.debts import DebtService
from app.services.fund.dues import DuesService
from app.services.fund.grace import GraceService
from app.services.fund.waivers import WaiverService
from app.services.rbac.step_up import StepUpService

router = APIRouter(tags=["fund"])


@router.post(
    "/funds/{fund_id}/charges",
    response_model=list[ChargeOut],
    status_code=status.HTTP_201_CREATED,
)
async def create_charges(
    fund_id: uuid.UUID,
    body: ManualChargeIn,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> list[ChargeOut] | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"fund_id": fund_id, **body.model_dump()},
        required=False,
    )
    if idem.replay is not None:
        return idem.replay
    out = await DuesService(db).manual(fund_id, auth.user, body, actor_of(request, auth))
    await idem.store(201, out)
    await db.commit()
    return out


@router.get("/funds/{fund_id}/debts", response_model=list[DebtRowOut])
async def list_debts(fund_id: uuid.UUID, auth: Onboarded, db: DbSession) -> list[DebtRowOut]:
    return await DebtService(db).list_debts(fund_id, auth.user.id)


@router.get("/funds/{fund_id}/debts/me", response_model=MyDebtOut)
async def my_debt(fund_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MyDebtOut:
    return await DebtService(db).mine(fund_id, auth.user.id)


@router.post("/funds/{fund_id}/reminders", response_model=RemindOut)
async def send_reminders(
    fund_id: uuid.UUID, body: RemindIn, auth: Onboarded, db: DbSession, redis: RedisDep
) -> RemindOut:
    out = await DebtService(db).remind(fund_id, auth.user.id, body.user_ids, redis)
    await db.commit()
    return out


@router.post(
    "/clubs/{club_id}/members/{member_id}/grace-periods",
    response_model=GraceOut,
    status_code=status.HTTP_201_CREATED,
)
async def grant_grace(
    club_id: uuid.UUID,
    member_id: uuid.UUID,
    body: GraceIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> GraceOut | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"member_id": member_id, **body.model_dump()},
        required=False,
    )
    if idem.replay is not None:
        return idem.replay
    out = await GraceService(db).grant(
        club_id,
        member_id,
        auth.user,
        body,
        StepUpService(db, otp),
        step_up_token,
        actor_of(request, auth),
    )
    await idem.store(201, out)
    await db.commit()
    return out


@router.post("/grace-periods/{grace_id}/cancel", response_model=GraceOut)
async def cancel_grace(
    grace_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> GraceOut:
    out = await GraceService(db).cancel(grace_id, auth.user, actor_of(request, auth))
    await db.commit()
    return out


@router.post("/charges/{charge_id}/waive", response_model=ChargeOut)
async def waive_charge(
    charge_id: uuid.UUID,
    body: WaiveIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> ChargeOut | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"charge_id": charge_id, **body.model_dump()},
        required=False,
    )
    if idem.replay is not None:
        return idem.replay
    out = await WaiverService(db).waive(
        charge_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await idem.store(200, out)
    await db.commit()
    return out
