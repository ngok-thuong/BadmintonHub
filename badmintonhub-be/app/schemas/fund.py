"""Fund API schemas, core part (F08 §7): overview, bank link, policy, ledger, settlement."""

import uuid
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.models.enums import ChargeKind, ChargeStatus, ExpenseCategory, JournalKind

Money = int


class FundBankOut(BaseModel):
    bank_code: str
    bank_name: str | None
    account_masked: str
    account_holder: str
    # Full number for the manual-transfer copy button (members of the club only, BR-08-40
    # forbids it in the public ledger, not on the payer's own transfer screen).
    account_no: str | None = None


class DuesProgressOut(BaseModel):
    period: str
    paid: int
    total: int


class CountAmountOut(BaseModel):
    count: int
    amount: Money


class MyFundOut(BaseModel):
    debt: Money
    credit: Money
    standing: str | None
    open_charges: int


class FundCapsOut(BaseModel):
    """What the viewer may do; drives buttons on the Quỹ tab."""

    topup: bool
    view_debts: bool
    confirm_payments: bool
    create_expense: bool
    approve_expense: bool
    remind: bool
    pay_expense: bool
    refund: bool
    reverse: bool
    waive: bool
    grant_grace: bool
    update_policy: bool
    update_account: bool


class FundOverviewOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID
    bank_linked: bool
    bank: FundBankOut | None
    transfer_prefix: str
    balance: Money
    held: Money
    available: Money
    last_reconciled_at: datetime | None
    reconcile_delayed: bool
    webhook_enabled: bool
    opening_balance_set: bool
    monthly_dues: Money
    dues: DuesProgressOut | None
    me: MyFundOut
    caps: FundCapsOut
    # Present only with fund.expense.approve / fund.payment.confirm (UC-08-01 steps 5, A3).
    pending_approvals: CountAmountOut | None = None
    unmatched: CountAmountOut | None = None


class BankAccountIn(BaseModel):
    bank_code: str = Field(min_length=2, max_length=16)
    account_no: str = Field(pattern=r"^[0-9]{6,20}$")
    account_holder: str = Field(min_length=2, max_length=80)
    transfer_prefix: str | None = Field(default=None, pattern=r"^[A-Z0-9]{2,6}$")
    # Reconciliation service (Casso, SePay, …). None = manual confirmation only (F08 Q-02).
    webhook_provider: str | None = Field(default=None, pattern=r"^[a-z0-9_]{2,24}$")
    # BR-08-14: issue a new webhook secret for the same provider; the old one keeps
    # working for 24 hours so the provider can be reconfigured without lost transfers.
    rotate_webhook_secret: bool = False


class BankAccountOut(BaseModel):
    fund: FundOverviewOut
    # Shown once; configure it in the reconciliation provider (BR-08-14).
    webhook_secret: str | None = None
    webhook_url: str | None = None


class OpeningBalanceIn(BaseModel):
    amount: Money = Field(ge=1, le=10_000_000_000)
    note: str | None = Field(default=None, max_length=200)


class FinancePolicyOut(BaseModel):
    monthly_dues: Money
    dual_approval_threshold: Money
    creator_cannot_approve: bool
    dues_day_of_month: int
    dues_due_day: int
    restrict_after_months_overdue: int
    restrict_debt_over: Money
    grace_days: int
    cancel_free_hours: int
    expense_pending_ttl_days: int
    feed_blocked_when_restricted: bool


class FinancePolicyIn(BaseModel):
    monthly_dues: Money | None = Field(default=None, ge=0, le=10_000_000)
    dual_approval_threshold: Money | None = Field(default=None, ge=100_000, le=100_000_000)
    dues_day_of_month: int | None = Field(default=None, ge=1, le=28)
    dues_due_day: int | None = Field(default=None, ge=1, le=28)
    restrict_after_months_overdue: int | None = Field(default=None, ge=1, le=12)
    restrict_debt_over: Money | None = Field(default=None, ge=0, le=100_000_000)
    grace_days: int | None = Field(default=None, ge=1, le=30)
    cancel_free_hours: int | None = Field(default=None, ge=0, le=72)
    expense_pending_ttl_days: int | None = Field(default=None, ge=1, le=60)
    feed_blocked_when_restricted: bool | None = None


class MonthSummaryOut(BaseModel):
    period: str
    income: Money
    expense: Money
    net: Money


class CategoryOut(BaseModel):
    category: ExpenseCategory
    amount: Money


class FundSummaryOut(BaseModel):
    months: list[MonthSummaryOut]
    categories: list[CategoryOut]  # current month


LedgerType = Literal["all", "in", "out", "refund"]


class LedgerRowOut(BaseModel):
    id: uuid.UUID
    kind: JournalKind
    occurred_at: datetime
    amount: Money  # from the fund's point of view: + in, − out
    title: str
    ref_type: str | None
    ref_id: uuid.UUID | None
    ref_label: str | None  # "SMQ7 R4M8TD", "#EXP-1041"
    category: ExpenseCategory | None = None  # expense payouts: court / shuttle / water / other
    user_id: uuid.UUID | None
    user_name: str | None
    reversed: bool
    reverses_id: uuid.UUID | None
    has_receipt: bool
    recorded_by: str | None  # null = reconciliation system


class HoldOut(BaseModel):
    id: uuid.UUID
    amount: Money
    reason: str | None
    session_id: uuid.UUID | None
    expense_request_id: uuid.UUID | None
    label: str
    created_at: datetime


class PostingOut(BaseModel):
    account_type: str
    category: str | None
    user_id: uuid.UUID | None
    user_name: str | None
    amount: Money


class JournalEntryOut(LedgerRowOut):
    memo: str | None
    postings: list[PostingOut]
    reversed_by_id: uuid.UUID | None
    receipt_media_ids: list[uuid.UUID]


class ChargeOut(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    kind: ChargeKind
    title: str
    period: str | None
    session_id: uuid.UUID | None
    amount: Money
    paid_amount: Money
    waived_amount: Money
    outstanding: Money
    due_date: date
    overdue: bool
    status: ChargeStatus
    created_at: datetime


class SettleIn(BaseModel):
    version: int | None = None


class SettledChargeOut(BaseModel):
    charge_id: uuid.UUID
    user_id: uuid.UUID
    kind: ChargeKind
    amount: Money
    paid_from_credit: Money
    outstanding: Money


class SettlementOut(BaseModel):
    session_id: uuid.UUID
    status: Literal["settled"] = "settled"
    total: Money
    subsidy: Money
    per_head: Money
    chargeable_count: int
    collected: Money
    expense_entry_id: uuid.UUID | None
    charge_entry_id: uuid.UUID | None
    charges: list[SettledChargeOut]
