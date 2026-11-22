"""Club fund, core part (F08 §7): overview, bank account, opening balance, finance policy,
summary, ledger, entries, holds, charges; session settlement (F05 UC-05-10)."""

import uuid
from dataclasses import asdict
from typing import Annotated

from fastapi import APIRouter, Depends, Header, Query, Request, Response

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.core.deps import DbSession, Onboarded, StepUpToken
from app.core.idempotency import Idempotency
from app.core.pagination import Page, PageParams, page_params
from app.schemas.fund import (
    BankAccountIn,
    BankAccountOut,
    ChargeOut,
    FinancePolicyIn,
    FinancePolicyOut,
    FundOverviewOut,
    FundSummaryOut,
    HoldOut,
    JournalEntryOut,
    LedgerRowOut,
    LedgerType,
    OpeningBalanceIn,
    SettledChargeOut,
    SettleIn,
    SettlementOut,
)
from app.services.fund.funds import FundService
from app.services.fund.settlement import SettlementService
from app.services.rbac.step_up import StepUpService

router = APIRouter(tags=["fund"])

IdemKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]


@router.get("/clubs/{club_id}/fund", response_model=FundOverviewOut)
async def fund_overview(club_id: uuid.UUID, auth: Onboarded, db: DbSession) -> FundOverviewOut:
    return await FundService(db).overview(club_id, auth.user.id)


@router.put("/clubs/{club_id}/fund/bank-account", response_model=BankAccountOut)
async def link_bank_account(
    club_id: uuid.UUID,
    body: BankAccountIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> BankAccountOut:
    out = await FundService(db).link_bank(
        club_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await db.commit()
    return out


@router.get("/clubs/{club_id}/finance-policy", response_model=FinancePolicyOut)
async def get_finance_policy(
    club_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> FinancePolicyOut:
    return await FundService(db).policy(club_id, auth.user.id)


@router.put("/clubs/{club_id}/finance-policy", response_model=FinancePolicyOut)
async def update_finance_policy(
    club_id: uuid.UUID,
    body: FinancePolicyIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> FinancePolicyOut:
    out = await FundService(db).update_policy(
        club_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await db.commit()
    return out


@router.post("/funds/{fund_id}/opening-balance", response_model=FundOverviewOut)
async def opening_balance(
    fund_id: uuid.UUID,
    body: OpeningBalanceIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> FundOverviewOut:
    out = await FundService(db).opening_balance(
        fund_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await db.commit()
    return out


@router.get("/funds/{fund_id}/summary", response_model=FundSummaryOut)
async def fund_summary(
    fund_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    months: Annotated[int, Query(ge=1, le=12)] = 6,
) -> FundSummaryOut:
    return await FundService(db).summary(fund_id, auth.user.id, months)


@router.get("/funds/{fund_id}/ledger", response_model=Page[LedgerRowOut])
async def fund_ledger(
    fund_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    type_: Annotated[LedgerType, Query(alias="type")] = "all",
) -> Page[LedgerRowOut]:
    return await FundService(db).ledger_page(fund_id, auth.user.id, type_, page)


@router.get("/funds/{fund_id}/holds", response_model=list[HoldOut])
async def fund_holds(fund_id: uuid.UUID, auth: Onboarded, db: DbSession) -> list[HoldOut]:
    return await FundService(db).holds(fund_id, auth.user.id)


@router.get("/journal-entries/{entry_id}", response_model=JournalEntryOut)
async def journal_entry(entry_id: uuid.UUID, auth: Onboarded, db: DbSession) -> JournalEntryOut:
    return await FundService(db).entry(entry_id, auth.user.id)


@router.get("/funds/{fund_id}/charges", response_model=Page[ChargeOut])
async def list_charges(
    fund_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    user_id: uuid.UUID | None = None,
    open_only: bool = False,
) -> Page[ChargeOut]:
    return await FundService(db).list_charges(
        fund_id, auth.user.id, of_user=user_id, open_only=open_only, page=page
    )


@router.post("/sessions/{session_id}/settle", response_model=SettlementOut)
async def settle_session(
    session_id: uuid.UUID,
    body: SettleIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> SettlementOut | Response:
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, {"session_id": session_id, **body.model_dump()}
    )
    if idem.replay is not None:
        return idem.replay
    res = await SettlementService(db).settle(
        session_id, auth.user, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    d = asdict(res)
    out = SettlementOut(**{**d, "charges": [SettledChargeOut(**c) for c in d["charges"]]})
    await idem.store(200, out)
    await db.commit()
    return out
