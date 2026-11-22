"""Club fund, expense part (F08 UC-08-05…07): expense requests, approvals, payout."""

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Request, Response, status

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.api.v1.endpoints.fund import IdemKey
from app.core.deps import DbSession, Onboarded, StepUpToken
from app.core.idempotency import Idempotency
from app.core.pagination import Page, PageParams, page_params
from app.models.enums import ExpenseStatus
from app.schemas.fund_expense import (
    ApproveIn,
    ExpenseCreateIn,
    ExpenseDetailOut,
    ExpenseOut,
    ExpensePatchIn,
    MarkPaidIn,
    RejectIn,
)
from app.services.fund.expenses import ExpenseService
from app.services.rbac.step_up import StepUpService

router = APIRouter(tags=["fund"])


@router.post(
    "/funds/{fund_id}/expense-requests",
    response_model=ExpenseDetailOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_expense(
    fund_id: uuid.UUID,
    body: ExpenseCreateIn,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> ExpenseDetailOut | Response:
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, {"fund_id": fund_id, **body.model_dump()}
    )
    if idem.replay is not None:
        return idem.replay
    out = await ExpenseService(db).create(fund_id, auth.user, body)
    await idem.store(201, out)
    await db.commit()
    return out


@router.get("/funds/{fund_id}/expense-requests", response_model=Page[ExpenseOut])
async def list_expenses(
    fund_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    status_: Annotated[ExpenseStatus | None, Query(alias="status")] = None,
) -> Page[ExpenseOut]:
    return await ExpenseService(db).list_requests(fund_id, auth.user.id, status_, page)


@router.get("/expense-requests/{expense_id}", response_model=ExpenseDetailOut)
async def get_expense(expense_id: uuid.UUID, auth: Onboarded, db: DbSession) -> ExpenseDetailOut:
    return await ExpenseService(db).get(expense_id, auth.user.id)


@router.patch("/expense-requests/{expense_id}", response_model=ExpenseDetailOut)
async def patch_expense(
    expense_id: uuid.UUID, body: ExpensePatchIn, auth: Onboarded, db: DbSession
) -> ExpenseDetailOut:
    out = await ExpenseService(db).patch(expense_id, auth.user, body)
    await db.commit()
    return out


@router.post("/expense-requests/{expense_id}/submit", response_model=ExpenseDetailOut)
async def submit_expense(expense_id: uuid.UUID, auth: Onboarded, db: DbSession) -> ExpenseDetailOut:
    out = await ExpenseService(db).submit(expense_id, auth.user)
    await db.commit()
    return out


@router.post("/expense-requests/{expense_id}/cancel", response_model=ExpenseDetailOut)
async def cancel_expense(
    expense_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> ExpenseDetailOut:
    out = await ExpenseService(db).cancel(expense_id, auth.user, actor_of(request, auth))
    await db.commit()
    return out


@router.post(
    "/expense-requests/{expense_id}/copy",
    response_model=ExpenseDetailOut,
    status_code=status.HTTP_201_CREATED,
)
async def copy_expense(expense_id: uuid.UUID, auth: Onboarded, db: DbSession) -> ExpenseDetailOut:
    out = await ExpenseService(db).copy(expense_id, auth.user)
    await db.commit()
    return out


@router.post("/expense-requests/{expense_id}/approve", response_model=ExpenseDetailOut)
async def approve_expense(
    expense_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    body: ApproveIn | None = None,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> ExpenseDetailOut | Response:
    body = body or ApproveIn()
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"expense_id": expense_id, **body.model_dump()},
    )
    if idem.replay is not None:
        return idem.replay
    out = await ExpenseService(db).approve(
        expense_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await idem.store(200, out)
    await db.commit()
    return out


@router.post("/expense-requests/{expense_id}/reject", response_model=ExpenseDetailOut)
async def reject_expense(
    expense_id: uuid.UUID, body: RejectIn, auth: Onboarded, db: DbSession, request: Request
) -> ExpenseDetailOut:
    out = await ExpenseService(db).reject(expense_id, auth.user, body, actor_of(request, auth))
    await db.commit()
    return out


@router.post("/expense-requests/{expense_id}/mark-paid", response_model=ExpenseDetailOut)
async def mark_expense_paid(
    expense_id: uuid.UUID,
    body: MarkPaidIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> ExpenseDetailOut | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"expense_id": expense_id, **body.model_dump()},
    )
    if idem.replay is not None:
        return idem.replay
    out = await ExpenseService(db).mark_paid(
        expense_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await idem.store(200, out)
    await db.commit()
    return out
