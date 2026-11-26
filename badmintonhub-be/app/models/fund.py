"""Fund module tables (ERD §8, module M9, F08). Money only moves through ``LedgerService``.

Sign convention for ``postings.amount``: positive = debit, negative = credit (F08 §6.1).
``journal_entries`` / ``postings`` are append-only and every entry sums to zero; both are
enforced by triggers (migration 0011: ``ledger_check_balance``, ``ledger_immutable``).
``funds.balance_cache`` / ``held_cache`` are maintained by triggers too — refresh the row after
posting instead of writing them from Python.
"""

import uuid
from datetime import date, datetime
from typing import Any

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    Date,
    ForeignKey,
    Index,
    Integer,
    SmallInteger,
    String,
    Text,
    Uuid,
    text,
)
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import (
    APPROVAL_DECISIONS,
    CHARGE_KINDS,
    CHARGE_STATUSES,
    EXPENSE_CATEGORIES,
    EXPENSE_STATUSES,
    GRACE_STATUSES,
    HOLD_STATUSES,
    JOURNAL_KINDS,
    LEDGER_ACCOUNT_TYPES,
    MATCH_STATUSES,
    PAYMENT_INTENT_STATUSES,
    PAYOUT_MODES,
    TXN_DIRECTIONS,
    check_in,
)


class Fund(Timestamped, Base):
    __tablename__ = "funds"
    __table_args__ = (CheckConstraint("transfer_prefix ~ '^[A-Z0-9]{2,6}$'", name="prefix"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), unique=True
    )
    bank_code: Mapped[str | None] = mapped_column(String(16))  # "ICB" (VietinBank)
    account_no_enc: Mapped[str | None] = mapped_column(Text)
    # HMAC of the plain account number: lets the bank webhook find the fund without decrypting.
    account_no_hash: Mapped[str | None] = mapped_column(String(64), unique=True)
    account_masked: Mapped[str | None] = mapped_column(String(24))  # "•••• 8012"
    account_holder: Mapped[str | None] = mapped_column(String(80))
    transfer_prefix: Mapped[str] = mapped_column(String(6))
    balance_cache: Mapped[int] = mapped_column(BigInteger, default=0, server_default="0")
    held_cache: Mapped[int] = mapped_column(BigInteger, default=0, server_default="0")
    webhook_provider: Mapped[str | None] = mapped_column(String(24))
    webhook_secret_enc: Mapped[str | None] = mapped_column(Text)
    # BR-08-14 rotation: the replaced secret stays valid until webhook_secret_prev_expires_at.
    webhook_secret_prev_enc: Mapped[str | None] = mapped_column(Text)
    webhook_secret_prev_expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    last_reconciled_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    bank_linked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    opening_balance_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    expense_seq: Mapped[int] = mapped_column(Integer, default=1000, server_default="1000")


class LedgerAccount(Base):
    __tablename__ = "ledger_accounts"
    __table_args__ = (
        CheckConstraint(check_in("type", LEDGER_ACCOUNT_TYPES), name="type"),
        CheckConstraint(
            "(type IN ('member_receivable', 'member_credit')) = (user_id IS NOT NULL)",
            name="user_scope",
        ),
        CheckConstraint("(type = 'expense') = (category IS NOT NULL)", name="category_scope"),
        Index(
            "uq_ledger_accounts_key",
            "fund_id",
            "type",
            "user_id",
            "category",
            unique=True,
            postgresql_nulls_not_distinct=True,
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    type: Mapped[str] = mapped_column(String(20))
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    category: Mapped[str | None] = mapped_column(String(8))
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )


class JournalEntry(Base):
    __tablename__ = "journal_entries"
    __table_args__ = (
        CheckConstraint(check_in("kind", JOURNAL_KINDS), name="kind"),
        CheckConstraint("(kind = 'reversal') = (reverses_id IS NOT NULL)", name="reversal"),
        Index("ix_journal_entries_fund_occurred", "fund_id", text("occurred_at DESC"), "id"),
        Index("ix_journal_entries_ref", "ref_type", "ref_id"),
        # BR-08-05: an entry is reversed at most once.
        Index("uq_journal_entries_reverses", "reverses_id", unique=True),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    kind: Mapped[str] = mapped_column(String(20))
    ref_type: Mapped[str | None] = mapped_column(String(24))
    ref_id: Mapped[uuid.UUID | None] = mapped_column()
    reverses_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("journal_entries.id"))
    memo: Mapped[str | None] = mapped_column(String(300))
    # {charge_id: amount} this entry paid / charged; lets a reversal re-open the right charges.
    allocations: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict, server_default="{}")
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    occurred_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )


class Posting(Base):
    __tablename__ = "postings"
    __table_args__ = (
        CheckConstraint("amount <> 0", name="amount"),
        Index("ix_postings_account", "account_id"),
        Index("ix_postings_entry", "entry_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    entry_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("journal_entries.id", ondelete="CASCADE")
    )
    account_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("ledger_accounts.id"))
    amount: Mapped[int] = mapped_column(BigInteger)


class Charge(Timestamped, Base):
    __tablename__ = "charges"
    __table_args__ = (
        CheckConstraint(check_in("kind", CHARGE_KINDS), name="kind"),
        CheckConstraint(check_in("status", CHARGE_STATUSES), name="status"),
        CheckConstraint("amount > 0", name="amount"),
        CheckConstraint(
            "paid_amount >= 0 AND waived_amount >= 0 AND paid_amount + waived_amount <= amount",
            name="settled_le_amount",
        ),
        # I-17: monthly dues are generated once per member per period.
        Index(
            "uq_charges_monthly_dues",
            "fund_id",
            "user_id",
            "kind",
            "period",
            unique=True,
            postgresql_where=text("kind = 'monthly_dues'"),
        ),
        Index(
            "ix_charges_open",
            "fund_id",
            "user_id",
            "due_date",
            postgresql_where=text("status IN ('open', 'partially_paid')"),
        ),
        Index("ix_charges_fund_user_status", "fund_id", "user_id", "status"),
        Index("ix_charges_session", "session_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    kind: Mapped[str] = mapped_column(String(16))
    title: Mapped[str] = mapped_column(String(80))
    period: Mapped[str | None] = mapped_column(String(7))  # "2026-11"
    session_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("sessions.id", ondelete="SET NULL")
    )
    amount: Mapped[int] = mapped_column(BigInteger)
    paid_amount: Mapped[int] = mapped_column(BigInteger, default=0, server_default="0")
    waived_amount: Mapped[int] = mapped_column(BigInteger, default=0, server_default="0")
    due_date: Mapped[date] = mapped_column(Date)
    status: Mapped[str] = mapped_column(String(16), default="open")
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))

    @property
    def outstanding(self) -> int:
        return self.amount - self.paid_amount - self.waived_amount


class GracePeriod(Timestamped, Base):
    __tablename__ = "grace_periods"
    __table_args__ = (
        CheckConstraint(check_in("status", GRACE_STATUSES), name="status"),
        CheckConstraint("guarantor_id <> user_id", name="not_self"),
        # BR-08-37: at most one active grace per member.
        Index(
            "uq_grace_periods_active",
            "fund_id",
            "user_id",
            unique=True,
            postgresql_where=text("status = 'active'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    guarantor_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    covered_amount: Mapped[int] = mapped_column(BigInteger)
    starts_at: Mapped[datetime] = mapped_column(UTCDateTime)
    ends_at: Mapped[datetime] = mapped_column(UTCDateTime)
    status: Mapped[str] = mapped_column(String(28), default="active")
    note: Mapped[str | None] = mapped_column(String(300))
    guarantor_charge_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("charges.id", ondelete="SET NULL")
    )
    closed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class GracePeriodCharge(Base):
    __tablename__ = "grace_period_charges"

    grace_period_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("grace_periods.id", ondelete="CASCADE"), primary_key=True
    )
    charge_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("charges.id", ondelete="CASCADE"), primary_key=True
    )


class PaymentIntent(Timestamped, Base):
    __tablename__ = "payment_intents"
    __table_args__ = (
        CheckConstraint(check_in("status", PAYMENT_INTENT_STATUSES), name="status"),
        CheckConstraint("amount BETWEEN 10000 AND 50000000", name="amount"),
        Index("ix_payment_intents_user_status", "user_id", "status"),
        Index(
            "ix_payment_intents_pending_expiry",
            "expires_at",
            postgresql_where=text("status = 'pending'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    amount: Mapped[int] = mapped_column(BigInteger)
    code: Mapped[str] = mapped_column(String(6), unique=True)  # I-06: unique forever
    transfer_content: Mapped[str] = mapped_column(String(16), unique=True)  # "SMQ7 K7P2QX"
    allocations: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict, server_default="{}")
    status: Mapped[str] = mapped_column(String(12), default="pending")
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    bank_transaction_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("bank_transactions.id", ondelete="SET NULL")
    )
    paid_amount: Mapped[int | None] = mapped_column(BigInteger)
    paid_late: Mapped[bool] = mapped_column(default=False, server_default="false")
    paid_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    proof_media_id: Mapped[uuid.UUID | None] = mapped_column()
    cancelled_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class BankTransaction(Base):
    __tablename__ = "bank_transactions"
    __table_args__ = (
        CheckConstraint(check_in("match_status", MATCH_STATUSES), name="match_status"),
        CheckConstraint(check_in("direction", TXN_DIRECTIONS), name="direction"),
        CheckConstraint("amount <> 0", name="amount"),
        Index("ix_bank_transactions_fund_status", "fund_id", "match_status", "booked_at"),
        Index(
            "ix_bank_transactions_unprocessed",
            "created_at",
            postgresql_where=text("processed_at IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    provider: Mapped[str] = mapped_column(String(24))
    provider_txn_id: Mapped[str] = mapped_column(String(80), unique=True)  # I-07
    amount: Mapped[int] = mapped_column(BigInteger)  # signed: < 0 = money out
    direction: Mapped[str] = mapped_column(String(3))
    content: Mapped[str] = mapped_column(String(500), default="")
    booked_at: Mapped[datetime] = mapped_column(UTCDateTime)
    match_status: Mapped[str] = mapped_column(String(10), default="unmatched")
    raw: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    # Set once the reconcile step ran (inline after the webhook, or by the retry job).
    processed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    attempts: Mapped[int] = mapped_column(SmallInteger, default=0, server_default="0")
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))  # credited member
    entry_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("journal_entries.id"))
    flags: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    assigned_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    note: Mapped[str | None] = mapped_column(String(300))
    proof_media_id: Mapped[uuid.UUID | None] = mapped_column()
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )


class ExpenseRequest(Timestamped, Base):
    __tablename__ = "expense_requests"
    __table_args__ = (
        CheckConstraint(check_in("status", EXPENSE_STATUSES), name="status"),
        CheckConstraint(check_in("category", EXPENSE_CATEGORIES), name="category"),
        CheckConstraint(check_in("payout_mode", PAYOUT_MODES), name="payout_mode"),
        CheckConstraint("amount BETWEEN 1000 AND 100000000", name="amount"),
        CheckConstraint("required_approvals IN (1, 2)", name="required_approvals"),
        Index("uq_expense_requests_code", "fund_id", "code", unique=True),
        Index("ix_expense_requests_fund_status", "fund_id", "status", text("created_at DESC")),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    code: Mapped[str | None] = mapped_column(String(12))  # "EXP-1042", given on submit
    title: Mapped[str] = mapped_column(String(80))
    description: Mapped[str | None] = mapped_column(String(200))
    category: Mapped[str] = mapped_column(String(8))
    amount: Mapped[int] = mapped_column(BigInteger)
    payout_mode: Mapped[str] = mapped_column(String(12), default="direct_payee")
    beneficiary: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict, server_default="{}")
    requested_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    required_approvals: Mapped[int] = mapped_column(SmallInteger, default=1)
    status: Mapped[str] = mapped_column(String(10), default="draft")
    submitted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    decided_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    paid_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    paid_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    paid_entry_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("journal_entries.id"))
    session_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("sessions.id", ondelete="SET NULL")
    )
    receipt_media_ids: Mapped[list[uuid.UUID]] = mapped_column(
        ARRAY(Uuid()),
        default=list,
        server_default="{}",
    )
    payout_receipt_media_id: Mapped[uuid.UUID | None] = mapped_column()
    reject_reason_code: Mapped[str | None] = mapped_column(String(20))
    copied_from_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("expense_requests.id"))


class ExpenseApproval(Base):
    __tablename__ = "expense_approvals"
    __table_args__ = (
        CheckConstraint(check_in("decision", APPROVAL_DECISIONS), name="decision"),
        CheckConstraint("step IN (1, 2)", name="step"),
        Index("uq_expense_approvals_step", "expense_request_id", "step", unique=True),
        # BR-08-23 / E4: one person decides one request once.
        Index("uq_expense_approvals_person", "expense_request_id", "approver_id", unique=True),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    expense_request_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("expense_requests.id", ondelete="CASCADE")
    )
    approver_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    approver_role: Mapped[str] = mapped_column(String(16))
    step: Mapped[int] = mapped_column(SmallInteger)
    decision: Mapped[str] = mapped_column(String(8))
    reason_code: Mapped[str | None] = mapped_column(String(20))
    note: Mapped[str | None] = mapped_column(String(300))
    step_up_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("step_up_challenges.id", ondelete="SET NULL")
    )
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )


class FundHold(Timestamped, Base):
    """Off-ledger commitment (BR-08-02): lowers ``available`` but never touches ``bank``."""

    __tablename__ = "fund_holds"
    __table_args__ = (
        CheckConstraint(check_in("status", HOLD_STATUSES), name="status"),
        CheckConstraint("amount > 0", name="amount"),
        # I-16: exactly one source; at most one active hold per session / per expense.
        CheckConstraint("num_nonnulls(session_id, expense_request_id) = 1", name="one_source"),
        Index(
            "uq_fund_holds_session_active",
            "session_id",
            unique=True,
            postgresql_where=text("status = 'active' AND session_id IS NOT NULL"),
        ),
        Index(
            "uq_fund_holds_expense_active",
            "expense_request_id",
            unique=True,
            postgresql_where=text("status = 'active' AND expense_request_id IS NOT NULL"),
        ),
        Index("ix_fund_holds_fund_active", "fund_id", postgresql_where=text("status = 'active'")),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    fund_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("funds.id", ondelete="CASCADE"))
    session_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("sessions.id", ondelete="CASCADE")
    )
    expense_request_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("expense_requests.id", ondelete="CASCADE")
    )
    reason: Mapped[str | None] = mapped_column(String(120))
    amount: Mapped[int] = mapped_column(BigInteger)
    status: Mapped[str] = mapped_column(String(10), default="active")
    closed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
