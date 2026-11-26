"""Club fund, payments part (F08 §7): VietQR payment intents (UC-08-02), bank webhook
(UC-08-03), reconciliation queue and manual confirmation (UC-08-04), refunds (UC-08-13) and
reversals (BR-08-05/06)."""

import uuid
from typing import Annotated

import structlog
from fastapi import APIRouter, Depends, Header, Query, Request, Response

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.core.client_ip import client_ip
from app.core.deps import DbSession, Onboarded, StepUpToken
from app.core.idempotency import Idempotency
from app.core.pagination import Page, PageParams, page_params
from app.models.enums import MatchStatus
from app.schemas.fund_payments import (
    AssignIn,
    BankTransactionOut,
    IgnoreIn,
    ManualReceiptIn,
    PaymentIntentIn,
    PaymentIntentOut,
    ProofIn,
    ReceiptOut,
    RefundIn,
    RefundOut,
    ReverseIn,
    ReverseOut,
    TopupSuggestionsOut,
    WebhookAckOut,
)
from app.services.fund.corrections import CorrectionService
from app.services.fund.reconciliation import ReconciliationService
from app.services.fund.topup import TopupService
from app.services.rbac.step_up import StepUpService

router = APIRouter(tags=["fund"])
log = structlog.get_logger("fund.webhook")

IdemKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]


# ---------------------------------------------------------------- payment intents
@router.get("/funds/{fund_id}/topup-suggestions", response_model=TopupSuggestionsOut)
async def topup_suggestions(
    fund_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> TopupSuggestionsOut:
    return await TopupService(db).suggestions(fund_id, auth.user.id)


@router.post("/funds/{fund_id}/payment-intents", response_model=PaymentIntentOut, status_code=201)
async def create_payment_intent(
    fund_id: uuid.UUID,
    body: PaymentIntentIn,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> PaymentIntentOut | Response:
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, {"fund_id": fund_id, **body.model_dump()}
    )
    if idem.replay is not None:
        return idem.replay
    out = await TopupService(db).create(fund_id, auth.user, body)
    await idem.store(201, out)
    await db.commit()
    return out


@router.get("/payment-intents/{intent_id}", response_model=PaymentIntentOut)
async def get_payment_intent(
    intent_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> PaymentIntentOut:
    """Polled every 3 s by the top-up screen (the SSE stream of UC-08-02 step 6 comes later)."""
    return await TopupService(db).get(intent_id, auth.user.id)


@router.post("/payment-intents/{intent_id}/cancel", response_model=PaymentIntentOut)
async def cancel_payment_intent(
    intent_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> PaymentIntentOut:
    out = await TopupService(db).cancel(intent_id, auth.user.id)
    await db.commit()
    return out


@router.post("/payment-intents/{intent_id}/proof", response_model=PaymentIntentOut)
async def payment_intent_proof(
    intent_id: uuid.UUID, body: ProofIn, auth: Onboarded, db: DbSession
) -> PaymentIntentOut:
    out = await TopupService(db).proof(intent_id, auth.user.id, body.media_id)
    await db.commit()
    return out


# ---------------------------------------------------------------- bank webhook
@router.post("/webhooks/bank/{provider}", response_model=WebhookAckOut)
async def bank_webhook(
    provider: str,
    request: Request,
    db: DbSession,
    x_signature: Annotated[str | None, Header(alias="X-Signature", max_length=200)] = None,
    x_timestamp: Annotated[str | None, Header(alias="X-Timestamp", max_length=20)] = None,
) -> WebhookAckOut:
    """No user auth: HMAC signature + timestamp + optional IP allowlist (BR-08-14).
    Always 200 once the transaction is stored; matching failures are retried by a job."""
    svc = ReconciliationService(db)
    res = await svc.ingest(
        provider,
        await request.body(),
        x_signature,
        x_timestamp,
        client_ip(request),
    )
    if res.duplicate or res.txn_id is None:
        return WebhookAckOut(duplicate=True)
    await db.commit()
    try:
        await ReconciliationService(db).process(res.txn_id)
        await db.commit()
    except Exception:  # noqa: BLE001 - stored already; bank_reconcile_retry takes over
        await db.rollback()
        log.exception("bank_reconcile_inline_failed", bank_transaction_id=str(res.txn_id))
    return WebhookAckOut(accepted=True)


# ---------------------------------------------------------------- reconciliation queue
@router.get("/funds/{fund_id}/bank-transactions", response_model=Page[BankTransactionOut])
async def list_bank_transactions(
    fund_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    match_status: Annotated[MatchStatus | None, Query()] = None,
) -> Page[BankTransactionOut]:
    return await ReconciliationService(db).queue(fund_id, auth.user.id, match_status, page)


@router.post("/bank-transactions/{txn_id}/assign", response_model=ReceiptOut)
async def assign_bank_transaction(
    txn_id: uuid.UUID,
    body: AssignIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> ReceiptOut:
    out = await ReconciliationService(db).assign(
        txn_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await db.commit()
    return out


@router.post("/bank-transactions/{txn_id}/ignore", response_model=BankTransactionOut)
async def ignore_bank_transaction(
    txn_id: uuid.UUID,
    body: IgnoreIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> BankTransactionOut:
    out = await ReconciliationService(db).ignore(
        txn_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await db.commit()
    return out


@router.post("/funds/{fund_id}/manual-receipts", response_model=ReceiptOut, status_code=201)
async def manual_receipt(
    fund_id: uuid.UUID,
    body: ManualReceiptIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> ReceiptOut | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"fund_id": fund_id, **body.model_dump()},
    )
    if idem.replay is not None:
        return idem.replay
    out = await ReconciliationService(db).manual_receipt(
        fund_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await idem.store(201, out)
    await db.commit()
    return out


# ---------------------------------------------------------------- corrections
@router.post("/funds/{fund_id}/refunds", response_model=RefundOut, status_code=201)
async def record_refund(
    fund_id: uuid.UUID,
    body: RefundIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
    idempotency_key: IdemKey = None,
) -> RefundOut | Response:
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, {"fund_id": fund_id, **body.model_dump()}
    )
    if idem.replay is not None:
        return idem.replay
    out = await CorrectionService(db).refund(
        fund_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await idem.store(201, out)
    await db.commit()
    return out


@router.post("/journal-entries/{entry_id}/reverse", response_model=ReverseOut)
async def reverse_entry(
    entry_id: uuid.UUID,
    body: ReverseIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> ReverseOut:
    out = await CorrectionService(db).reverse(
        entry_id, auth.user, body, StepUpService(db, otp), step_up_token, actor_of(request, auth)
    )
    await db.commit()
    return out
