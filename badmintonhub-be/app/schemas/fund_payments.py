"""Fund API schemas, payments part (F08 §7): VietQR payment intents (UC-08-02), bank webhook and
reconciliation queue (UC-08-03/04), refunds (UC-08-13) and reversals (BR-08-05/06)."""

import uuid
from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field, field_validator

from app.models.enums import MatchStatus, PaymentIntentStatus
from app.schemas.fund import ChargeOut, Money

MIN_TOPUP = 10_000  # BR-08-10
MAX_TOPUP = 50_000_000


def _positive_allocations(v: dict[uuid.UUID, int]) -> dict[uuid.UUID, int]:
    for amt in v.values():
        if amt <= 0:
            raise ValueError("allocation amounts must be positive")
    return v


# ---------------------------------------------------------------- payment intents
class PaymentIntentIn(BaseModel):
    # Range checked in the service so the client gets PAYMENT_AMOUNT_INVALID (UC-08-02 E1).
    amount: Money
    allocations: dict[uuid.UUID, int] = Field(default_factory=dict, max_length=50)

    _alloc = field_validator("allocations")(_positive_allocations)


class TransferInfoOut(BaseModel):
    """Manual transfer details (UC-08-02 step 4); copy buttons use these raw values."""

    bank_code: str
    bank_name: str | None
    account_no: str
    account_holder: str
    amount: Money
    content: str


class PaymentIntentOut(BaseModel):
    id: uuid.UUID
    fund_id: uuid.UUID
    user_id: uuid.UUID
    amount: Money
    code: str
    transfer_content: str
    allocations: dict[str, int]
    status: PaymentIntentStatus
    expires_at: datetime
    paid_amount: Money | None
    paid_late: bool
    paid_at: datetime | None
    proof_media_id: uuid.UUID | None
    cancelled_at: datetime | None
    created_at: datetime
    # EMVCo / NAPAS VietQR string; null when the fund lost its bank link meanwhile.
    qr: str | None
    transfer: TransferInfoOut | None


class TopupSuggestionsOut(BaseModel):
    """UC-08-02 step 1 / A4: the caller's open charges; default amount = total debt."""

    charges: list[ChargeOut]
    total_debt: Money
    credit: Money
    suggested_amount: Money | None
    suggested_allocations: dict[str, int]
    min_amount: Money = MIN_TOPUP
    max_amount: Money = MAX_TOPUP


class ProofIn(BaseModel):
    # No media module yet: the upload id is stored as given (MEDIA_NOT_READY comes later).
    media_id: uuid.UUID


# ---------------------------------------------------------------- bank webhook
class BankWebhookIn(BaseModel):
    """Normalised body every provider adapter sends (F08 §7)."""

    provider_txn_id: str = Field(min_length=1, max_length=80)
    account_no: str = Field(min_length=4, max_length=32)
    amount: int  # signed VND: < 0 = money out (báo Nợ)
    content: str = Field(default="", max_length=2000)
    booked_at: datetime

    @field_validator("amount")
    @classmethod
    def _non_zero(cls, v: int) -> int:
        if v == 0 or abs(v) > 10_000_000_000:
            raise ValueError("amount must be non-zero")
        return v


class WebhookAckOut(BaseModel):
    accepted: bool = False
    duplicate: bool = False


# ---------------------------------------------------------------- reconciliation queue
class IntentSuggestionOut(BaseModel):
    intent_id: uuid.UUID
    user_id: uuid.UUID
    user_name: str | None
    amount: Money
    transfer_content: str
    status: PaymentIntentStatus
    created_at: datetime
    expires_at: datetime
    proof_media_id: uuid.UUID | None


class BankTransactionOut(BaseModel):
    id: uuid.UUID
    provider: str
    amount: Money  # signed
    direction: str
    content: str
    booked_at: datetime
    match_status: MatchStatus
    flags: list[str]
    processed: bool
    user_id: uuid.UUID | None
    user_name: str | None
    entry_id: uuid.UUID | None
    assigned_by: uuid.UUID | None
    note: str | None
    proof_media_id: uuid.UUID | None
    created_at: datetime
    # UC-08-04 step 1: pending / expired intents with the same amount within 24 h.
    suggestions: list[IntentSuggestionOut] = Field(default_factory=list)


class AssignIn(BaseModel):
    """UC-08-04: give an unmatched bank transaction to a member (or "Thu khác", A3)."""

    user_id: uuid.UUID | None = None
    allocations: dict[uuid.UUID, int] = Field(default_factory=dict, max_length=50)
    note: str = Field(min_length=1, max_length=300)  # BR-08-18: a note is mandatory
    income_other: bool = False

    _alloc = field_validator("allocations")(_positive_allocations)


class IgnoreIn(BaseModel):
    reason: str = Field(min_length=3, max_length=300)
    # UC-08-13 A2: receipt of the money sent back to an outsider.
    receipt_media_id: uuid.UUID | None = None


class ManualReceiptIn(BaseModel):
    """UC-08-04 A1: money that did not come through the webhook (cash paid in, no provider)."""

    user_id: uuid.UUID
    amount: Money = Field(ge=1, le=MAX_TOPUP)
    booked_at: datetime
    allocations: dict[uuid.UUID, int] = Field(default_factory=dict, max_length=50)
    # Optional in the schema so a missing proof answers PROOF_REQUIRED (BR-08-18).
    proof_media_id: uuid.UUID | None = None
    note: str | None = Field(default=None, max_length=300)

    _alloc = field_validator("allocations")(_positive_allocations)


class ReceiptOut(BaseModel):
    """Result of a manual confirmation / receipt."""

    bank_transaction: BankTransactionOut
    entry_id: uuid.UUID
    applied: dict[str, int]
    to_credit: Money
    credit_applied: dict[str, int]


# ---------------------------------------------------------------- corrections
class RefundIn(BaseModel):
    user_id: uuid.UUID
    amount: Money = Field(ge=1, le=MAX_TOPUP)
    reason: str = Field(min_length=3, max_length=300)
    receipt_media_id: uuid.UUID | None = None  # required → REFUND_RECEIPT_REQUIRED


class RefundOut(BaseModel):
    entry_id: uuid.UUID
    user_id: uuid.UUID
    amount: Money
    credit_left: Money
    balance: Money


class ReverseIn(BaseModel):
    reason: str = Field(min_length=10, max_length=300)  # BR-08-06


class ReverseOut(BaseModel):
    entry_id: uuid.UUID  # the reversal
    reverses_id: uuid.UUID
    kind: str
    reopened: dict[str, int] = Field(default_factory=dict)
    adjustment_charge_id: uuid.UUID | None = None
    bank_transaction_id: uuid.UUID | None = None
    payment_intent_id: uuid.UUID | None = None
    balance: Money
    details: dict[str, Any] = Field(default_factory=dict)
