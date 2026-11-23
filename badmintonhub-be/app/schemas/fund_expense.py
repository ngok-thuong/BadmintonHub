"""Fund API schemas, expense part (F08 UC-08-05…07): expense requests, approvals, payout."""

import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.models.enums import ExpenseCategory, ExpenseStatus, PayoutMode, RejectReason

Money = int


class BeneficiaryIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    bank_code: str = Field(min_length=2, max_length=16)
    account_no: str = Field(pattern=r"^[0-9]{6,20}$")


class BeneficiaryOut(BaseModel):
    """Only the masked number is stored (BR-08-40)."""

    name: str
    bank_code: str
    bank_name: str | None
    account_masked: str


class ExpenseCreateIn(BaseModel):
    title: str = Field(min_length=1, max_length=80)
    description: str | None = Field(default=None, max_length=200)
    category: ExpenseCategory
    # Range checked in the service so the error is EXPENSE_AMOUNT_INVALID (UC-08-05 E1).
    amount: Money
    payout_mode: PayoutMode = "direct_payee"
    beneficiary: BeneficiaryIn | None = None
    session_id: uuid.UUID | None = None
    receipt_media_ids: list[uuid.UUID] = Field(default_factory=list, max_length=10)
    submit: bool = False


class ExpensePatchIn(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=80)
    description: str | None = Field(default=None, max_length=200)
    category: ExpenseCategory | None = None
    amount: Money | None = None
    payout_mode: PayoutMode | None = None
    beneficiary: BeneficiaryIn | None = None
    session_id: uuid.UUID | None = None
    receipt_media_ids: list[uuid.UUID] | None = Field(default=None, max_length=10)


class ApproveIn(BaseModel):
    """Optional body for approve (the step-up token travels in ``X-Step-Up-Token``)."""

    note: str | None = Field(default=None, max_length=300)


class RejectIn(BaseModel):
    reason_code: RejectReason | None = None
    note: str | None = Field(default=None, max_length=300)


class MarkPaidIn(BaseModel):
    receipt_media_id: uuid.UUID | None = None
    paid_at: datetime | None = None
    amount: Money | None = None
    bank_transaction_id: uuid.UUID | None = None


class PersonOut(BaseModel):
    user_id: uuid.UUID
    name: str


class ApprovalOut(BaseModel):
    approver_id: uuid.UUID
    name: str
    role: str
    step: int
    decision: Literal["approve", "reject"]
    reason_code: str | None
    note: str | None
    decided_at: datetime


class ApproverOut(BaseModel):
    user_id: uuid.UUID
    name: str
    role: str
    approval_limit: Money | None  # None = no limit (chairman)


class ExpenseOut(BaseModel):
    id: uuid.UUID
    fund_id: uuid.UUID
    code: str | None
    title: str
    description: str | None
    category: ExpenseCategory
    amount: Money
    payout_mode: PayoutMode
    beneficiary: BeneficiaryOut | None
    requested_by: PersonOut
    required_approvals: int
    approvals_done: int
    status: ExpenseStatus
    session_id: uuid.UUID | None
    receipt_media_ids: list[uuid.UUID]
    payout_receipt_media_id: uuid.UUID | None
    reject_reason_code: str | None
    copied_from_id: uuid.UUID | None
    submitted_at: datetime | None
    decided_at: datetime | None
    paid_at: datetime | None
    paid_by: PersonOut | None
    paid_entry_id: uuid.UUID | None
    created_at: datetime
    # The viewer may approve / reject now (hides the button for the creator, UC-08-06 E1).
    can_approve: bool
    approvals: list[ApprovalOut] = []


class ExpenseDetailOut(ExpenseOut):
    # Who can still approve (UC-08-05 step 5 "1 người duyệt · Lan Ngọc (Thủ quỹ)").
    approver_flow: list[ApproverOut]
    available: Money
    available_after: Money  # available − amount (UC-08-06 step 2)
