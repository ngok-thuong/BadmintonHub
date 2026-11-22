"""fund ledger (ERD §8, F08): 12 fund tables; double-entry triggers (I-05, NFR-07),
balance / held caches (ERD §12); a fund for every existing club

Revision ID: 0011
Revises: 0010
Create Date: 2026-11-22
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0011"
down_revision: str | None = "0010"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "funds",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("bank_code", sa.String(length=16), nullable=True),
        sa.Column("account_no_enc", sa.Text(), nullable=True),
        sa.Column("account_no_hash", sa.String(length=64), nullable=True),
        sa.Column("account_masked", sa.String(length=24), nullable=True),
        sa.Column("account_holder", sa.String(length=80), nullable=True),
        sa.Column("transfer_prefix", sa.String(length=6), nullable=False),
        sa.Column("balance_cache", sa.BigInteger(), server_default="0", nullable=False),
        sa.Column("held_cache", sa.BigInteger(), server_default="0", nullable=False),
        sa.Column("webhook_provider", sa.String(length=24), nullable=True),
        sa.Column("webhook_secret_enc", sa.Text(), nullable=True),
        sa.Column("last_reconciled_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("bank_linked_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("opening_balance_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("expense_seq", sa.Integer(), server_default="1000", nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint("transfer_prefix ~ '^[A-Z0-9]{2,6}$'", name=op.f("ck_funds_prefix")),
        sa.ForeignKeyConstraint(
            ["club_id"], ["clubs.id"], name=op.f("fk_funds_club_id_clubs"), ondelete="CASCADE"
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_funds")),
        sa.UniqueConstraint("account_no_hash", name=op.f("uq_funds_account_no_hash")),
        sa.UniqueConstraint("club_id", name=op.f("uq_funds_club_id")),
    )
    op.create_table(
        "journal_entries",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("kind", sa.String(length=20), nullable=False),
        sa.Column("ref_type", sa.String(length=24), nullable=True),
        sa.Column("ref_id", sa.Uuid(), nullable=True),
        sa.Column("reverses_id", sa.Uuid(), nullable=True),
        sa.Column("memo", sa.String(length=300), nullable=True),
        sa.Column(
            "allocations",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default="{}",
            nullable=False,
        ),
        sa.Column("created_by", sa.Uuid(), nullable=True),
        sa.Column("occurred_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "(kind = 'reversal') = (reverses_id IS NOT NULL)",
            name=op.f("ck_journal_entries_reversal"),
        ),
        sa.CheckConstraint(
            "kind IN ('opening_balance', 'topup', 'dues_charge', 'session_charge', 'expense_payout', 'refund', 'waiver', 'credit_apply', 'guarantee_transfer', 'write_off', 'reversal', 'adjust')",
            name=op.f("ck_journal_entries_kind"),
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_journal_entries_created_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"],
            ["funds.id"],
            name=op.f("fk_journal_entries_fund_id_funds"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["reverses_id"],
            ["journal_entries.id"],
            name=op.f("fk_journal_entries_reverses_id_journal_entries"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_journal_entries")),
    )
    op.create_index(
        "ix_journal_entries_fund_occurred",
        "journal_entries",
        ["fund_id", sa.literal_column("occurred_at DESC"), "id"],
        unique=False,
    )
    op.create_index(
        "ix_journal_entries_ref", "journal_entries", ["ref_type", "ref_id"], unique=False
    )
    op.create_index("uq_journal_entries_reverses", "journal_entries", ["reverses_id"], unique=True)
    op.create_table(
        "ledger_accounts",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("type", sa.String(length=20), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=True),
        sa.Column("category", sa.String(length=8), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "(type = 'expense') = (category IS NOT NULL)",
            name=op.f("ck_ledger_accounts_category_scope"),
        ),
        sa.CheckConstraint(
            "(type IN ('member_receivable', 'member_credit')) = (user_id IS NOT NULL)",
            name=op.f("ck_ledger_accounts_user_scope"),
        ),
        sa.CheckConstraint(
            "type IN ('bank', 'member_receivable', 'member_credit', 'expense', 'income_dues', 'income_session', 'income_other', 'subsidy', 'equity')",
            name=op.f("ck_ledger_accounts_type"),
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"],
            ["funds.id"],
            name=op.f("fk_ledger_accounts_fund_id_funds"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name=op.f("fk_ledger_accounts_user_id_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_ledger_accounts")),
    )
    op.create_index(
        "uq_ledger_accounts_key",
        "ledger_accounts",
        ["fund_id", "type", "user_id", "category"],
        unique=True,
        postgresql_nulls_not_distinct=True,
    )
    op.create_table(
        "bank_transactions",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("provider", sa.String(length=24), nullable=False),
        sa.Column("provider_txn_id", sa.String(length=80), nullable=False),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.Column("direction", sa.String(length=3), nullable=False),
        sa.Column("content", sa.String(length=500), nullable=False),
        sa.Column("booked_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("match_status", sa.String(length=10), nullable=False),
        sa.Column("raw", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column("processed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("attempts", sa.SmallInteger(), server_default="0", nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=True),
        sa.Column("entry_id", sa.Uuid(), nullable=True),
        sa.Column("flags", postgresql.ARRAY(sa.Text()), server_default="{}", nullable=False),
        sa.Column("assigned_by", sa.Uuid(), nullable=True),
        sa.Column("note", sa.String(length=300), nullable=True),
        sa.Column("proof_media_id", sa.Uuid(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "direction IN ('in', 'out')", name=op.f("ck_bank_transactions_direction")
        ),
        sa.CheckConstraint(
            "match_status IN ('matched', 'unmatched', 'manual', 'ignored')",
            name=op.f("ck_bank_transactions_match_status"),
        ),
        sa.CheckConstraint("amount <> 0", name=op.f("ck_bank_transactions_amount")),
        sa.ForeignKeyConstraint(
            ["assigned_by"], ["users.id"], name=op.f("fk_bank_transactions_assigned_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["entry_id"],
            ["journal_entries.id"],
            name=op.f("fk_bank_transactions_entry_id_journal_entries"),
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"],
            ["funds.id"],
            name=op.f("fk_bank_transactions_fund_id_funds"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name=op.f("fk_bank_transactions_user_id_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_bank_transactions")),
        sa.UniqueConstraint("provider_txn_id", name=op.f("uq_bank_transactions_provider_txn_id")),
    )
    op.create_index(
        "ix_bank_transactions_fund_status",
        "bank_transactions",
        ["fund_id", "match_status", "booked_at"],
        unique=False,
    )
    op.create_index(
        "ix_bank_transactions_unprocessed",
        "bank_transactions",
        ["created_at"],
        unique=False,
        postgresql_where=sa.text("processed_at IS NULL"),
    )
    op.create_table(
        "charges",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("kind", sa.String(length=16), nullable=False),
        sa.Column("title", sa.String(length=80), nullable=False),
        sa.Column("period", sa.String(length=7), nullable=True),
        sa.Column("session_id", sa.Uuid(), nullable=True),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.Column("paid_amount", sa.BigInteger(), server_default="0", nullable=False),
        sa.Column("waived_amount", sa.BigInteger(), server_default="0", nullable=False),
        sa.Column("due_date", sa.Date(), nullable=False),
        sa.Column("status", sa.String(length=16), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "kind IN ('monthly_dues', 'session_fee', 'session_penalty', 'other')",
            name=op.f("ck_charges_kind"),
        ),
        sa.CheckConstraint(
            "status IN ('open', 'partially_paid', 'paid', 'waived', 'written_off')",
            name=op.f("ck_charges_status"),
        ),
        sa.CheckConstraint("amount > 0", name=op.f("ck_charges_amount")),
        sa.CheckConstraint(
            "paid_amount >= 0 AND waived_amount >= 0 AND paid_amount + waived_amount <= amount",
            name=op.f("ck_charges_settled_le_amount"),
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_charges_created_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"], ["funds.id"], name=op.f("fk_charges_fund_id_funds"), ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_charges_session_id_sessions"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"], name=op.f("fk_charges_user_id_users")),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_charges")),
    )
    op.create_index(
        "ix_charges_fund_user_status", "charges", ["fund_id", "user_id", "status"], unique=False
    )
    op.create_index(
        "ix_charges_open",
        "charges",
        ["fund_id", "user_id", "due_date"],
        unique=False,
        postgresql_where=sa.text("status IN ('open', 'partially_paid')"),
    )
    op.create_index("ix_charges_session", "charges", ["session_id"], unique=False)
    op.create_index(
        "uq_charges_monthly_dues",
        "charges",
        ["fund_id", "user_id", "kind", "period"],
        unique=True,
        postgresql_where=sa.text("kind = 'monthly_dues'"),
    )
    op.create_table(
        "expense_requests",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("code", sa.String(length=12), nullable=True),
        sa.Column("title", sa.String(length=80), nullable=False),
        sa.Column("description", sa.String(length=200), nullable=True),
        sa.Column("category", sa.String(length=8), nullable=False),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.Column("payout_mode", sa.String(length=12), nullable=False),
        sa.Column(
            "beneficiary",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default="{}",
            nullable=False,
        ),
        sa.Column("requested_by", sa.Uuid(), nullable=False),
        sa.Column("required_approvals", sa.SmallInteger(), nullable=False),
        sa.Column("status", sa.String(length=10), nullable=False),
        sa.Column("submitted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("decided_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("paid_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("paid_by", sa.Uuid(), nullable=True),
        sa.Column("paid_entry_id", sa.Uuid(), nullable=True),
        sa.Column("session_id", sa.Uuid(), nullable=True),
        sa.Column(
            "receipt_media_ids", postgresql.ARRAY(sa.Uuid()), server_default="{}", nullable=False
        ),
        sa.Column("payout_receipt_media_id", sa.Uuid(), nullable=True),
        sa.Column("reject_reason_code", sa.String(length=20), nullable=True),
        sa.Column("copied_from_id", sa.Uuid(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "category IN ('court', 'shuttle', 'water', 'other')",
            name=op.f("ck_expense_requests_category"),
        ),
        sa.CheckConstraint(
            "payout_mode IN ('direct_payee', 'reimburse')",
            name=op.f("ck_expense_requests_payout_mode"),
        ),
        sa.CheckConstraint(
            "status IN ('draft', 'pending', 'approved', 'rejected', 'cancelled', 'paid')",
            name=op.f("ck_expense_requests_status"),
        ),
        sa.CheckConstraint(
            "amount BETWEEN 1000 AND 100000000", name=op.f("ck_expense_requests_amount")
        ),
        sa.CheckConstraint(
            "required_approvals IN (1, 2)", name=op.f("ck_expense_requests_required_approvals")
        ),
        sa.ForeignKeyConstraint(
            ["copied_from_id"],
            ["expense_requests.id"],
            name=op.f("fk_expense_requests_copied_from_id_expense_requests"),
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"],
            ["funds.id"],
            name=op.f("fk_expense_requests_fund_id_funds"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["paid_by"], ["users.id"], name=op.f("fk_expense_requests_paid_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["paid_entry_id"],
            ["journal_entries.id"],
            name=op.f("fk_expense_requests_paid_entry_id_journal_entries"),
        ),
        sa.ForeignKeyConstraint(
            ["requested_by"], ["users.id"], name=op.f("fk_expense_requests_requested_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_expense_requests_session_id_sessions"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_expense_requests")),
    )
    op.create_index(
        "ix_expense_requests_fund_status",
        "expense_requests",
        ["fund_id", "status", sa.literal_column("created_at DESC")],
        unique=False,
    )
    op.create_index(
        "uq_expense_requests_code", "expense_requests", ["fund_id", "code"], unique=True
    )
    op.create_table(
        "postings",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("entry_id", sa.Uuid(), nullable=False),
        sa.Column("account_id", sa.Uuid(), nullable=False),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.CheckConstraint("amount <> 0", name=op.f("ck_postings_amount")),
        sa.ForeignKeyConstraint(
            ["account_id"],
            ["ledger_accounts.id"],
            name=op.f("fk_postings_account_id_ledger_accounts"),
        ),
        sa.ForeignKeyConstraint(
            ["entry_id"],
            ["journal_entries.id"],
            name=op.f("fk_postings_entry_id_journal_entries"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_postings")),
    )
    op.create_index("ix_postings_account", "postings", ["account_id"], unique=False)
    op.create_index("ix_postings_entry", "postings", ["entry_id"], unique=False)
    op.create_table(
        "expense_approvals",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("expense_request_id", sa.Uuid(), nullable=False),
        sa.Column("approver_id", sa.Uuid(), nullable=False),
        sa.Column("approver_role", sa.String(length=16), nullable=False),
        sa.Column("step", sa.SmallInteger(), nullable=False),
        sa.Column("decision", sa.String(length=8), nullable=False),
        sa.Column("reason_code", sa.String(length=20), nullable=True),
        sa.Column("note", sa.String(length=300), nullable=True),
        sa.Column("step_up_id", sa.Uuid(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "decision IN ('approve', 'reject')", name=op.f("ck_expense_approvals_decision")
        ),
        sa.CheckConstraint("step IN (1, 2)", name=op.f("ck_expense_approvals_step")),
        sa.ForeignKeyConstraint(
            ["approver_id"], ["users.id"], name=op.f("fk_expense_approvals_approver_id_users")
        ),
        sa.ForeignKeyConstraint(
            ["expense_request_id"],
            ["expense_requests.id"],
            name=op.f("fk_expense_approvals_expense_request_id_expense_requests"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["step_up_id"],
            ["step_up_challenges.id"],
            name=op.f("fk_expense_approvals_step_up_id_step_up_challenges"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_expense_approvals")),
    )
    op.create_index(
        "uq_expense_approvals_person",
        "expense_approvals",
        ["expense_request_id", "approver_id"],
        unique=True,
    )
    op.create_index(
        "uq_expense_approvals_step",
        "expense_approvals",
        ["expense_request_id", "step"],
        unique=True,
    )
    op.create_table(
        "fund_holds",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("session_id", sa.Uuid(), nullable=True),
        sa.Column("expense_request_id", sa.Uuid(), nullable=True),
        sa.Column("reason", sa.String(length=120), nullable=True),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.Column("status", sa.String(length=10), nullable=False),
        sa.Column("closed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "status IN ('active', 'released', 'consumed')", name=op.f("ck_fund_holds_status")
        ),
        sa.CheckConstraint("amount > 0", name=op.f("ck_fund_holds_amount")),
        sa.CheckConstraint(
            "num_nonnulls(session_id, expense_request_id) = 1",
            name=op.f("ck_fund_holds_one_source"),
        ),
        sa.ForeignKeyConstraint(
            ["expense_request_id"],
            ["expense_requests.id"],
            name=op.f("fk_fund_holds_expense_request_id_expense_requests"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"], ["funds.id"], name=op.f("fk_fund_holds_fund_id_funds"), ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_fund_holds_session_id_sessions"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_fund_holds")),
    )
    op.create_index(
        "ix_fund_holds_fund_active",
        "fund_holds",
        ["fund_id"],
        unique=False,
        postgresql_where=sa.text("status = 'active'"),
    )
    op.create_index(
        "uq_fund_holds_expense_active",
        "fund_holds",
        ["expense_request_id"],
        unique=True,
        postgresql_where=sa.text("status = 'active' AND expense_request_id IS NOT NULL"),
    )
    op.create_index(
        "uq_fund_holds_session_active",
        "fund_holds",
        ["session_id"],
        unique=True,
        postgresql_where=sa.text("status = 'active' AND session_id IS NOT NULL"),
    )
    op.create_table(
        "grace_periods",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("guarantor_id", sa.Uuid(), nullable=False),
        sa.Column("covered_amount", sa.BigInteger(), nullable=False),
        sa.Column("starts_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("ends_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("status", sa.String(length=28), nullable=False),
        sa.Column("note", sa.String(length=300), nullable=True),
        sa.Column("guarantor_charge_id", sa.Uuid(), nullable=True),
        sa.Column("closed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "status IN ('active', 'settled', 'expired_guarantor_charged', 'cancelled')",
            name=op.f("ck_grace_periods_status"),
        ),
        sa.CheckConstraint("guarantor_id <> user_id", name=op.f("ck_grace_periods_not_self")),
        sa.ForeignKeyConstraint(
            ["fund_id"],
            ["funds.id"],
            name=op.f("fk_grace_periods_fund_id_funds"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["guarantor_charge_id"],
            ["charges.id"],
            name=op.f("fk_grace_periods_guarantor_charge_id_charges"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["guarantor_id"], ["users.id"], name=op.f("fk_grace_periods_guarantor_id_users")
        ),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name=op.f("fk_grace_periods_user_id_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_grace_periods")),
    )
    op.create_index(
        "uq_grace_periods_active",
        "grace_periods",
        ["fund_id", "user_id"],
        unique=True,
        postgresql_where=sa.text("status = 'active'"),
    )
    op.create_table(
        "payment_intents",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("fund_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.Column("code", sa.String(length=6), nullable=False),
        sa.Column("transfer_content", sa.String(length=16), nullable=False),
        sa.Column(
            "allocations",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default="{}",
            nullable=False,
        ),
        sa.Column("status", sa.String(length=12), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("bank_transaction_id", sa.Uuid(), nullable=True),
        sa.Column("paid_amount", sa.BigInteger(), nullable=True),
        sa.Column("paid_late", sa.Boolean(), server_default="false", nullable=False),
        sa.Column("paid_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("proof_media_id", sa.Uuid(), nullable=True),
        sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "status IN ('pending', 'paid', 'expired', 'cancelled', 'mismatch')",
            name=op.f("ck_payment_intents_status"),
        ),
        sa.CheckConstraint(
            "amount BETWEEN 10000 AND 50000000", name=op.f("ck_payment_intents_amount")
        ),
        sa.ForeignKeyConstraint(
            ["bank_transaction_id"],
            ["bank_transactions.id"],
            name=op.f("fk_payment_intents_bank_transaction_id_bank_transactions"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["fund_id"],
            ["funds.id"],
            name=op.f("fk_payment_intents_fund_id_funds"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name=op.f("fk_payment_intents_user_id_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_payment_intents")),
        sa.UniqueConstraint("code", name=op.f("uq_payment_intents_code")),
        sa.UniqueConstraint("transfer_content", name=op.f("uq_payment_intents_transfer_content")),
    )
    op.create_index(
        "ix_payment_intents_pending_expiry",
        "payment_intents",
        ["expires_at"],
        unique=False,
        postgresql_where=sa.text("status = 'pending'"),
    )
    op.create_index(
        "ix_payment_intents_user_status", "payment_intents", ["user_id", "status"], unique=False
    )
    op.create_table(
        "grace_period_charges",
        sa.Column("grace_period_id", sa.Uuid(), nullable=False),
        sa.Column("charge_id", sa.Uuid(), nullable=False),
        sa.ForeignKeyConstraint(
            ["charge_id"],
            ["charges.id"],
            name=op.f("fk_grace_period_charges_charge_id_charges"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["grace_period_id"],
            ["grace_periods.id"],
            name=op.f("fk_grace_period_charges_grace_period_id_grace_periods"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint(
            "grace_period_id", "charge_id", name=op.f("pk_grace_period_charges")
        ),
    )

    # asyncpg runs one statement per execute: functions are kept whole, triggers split.
    for block in TRIGGERS.strip().split("\n\n"):
        stmts = [block] if block.startswith("CREATE FUNCTION") else block.split(";\n")
        for stmt in stmts:
            op.execute(stmt)
    # Every club owns exactly one fund (BR: funds.club_id UK); new clubs get theirs in
    # ClubService.create. Prefix = monogram letters/digits, "BH" + … when too short.
    op.execute(
        """
        INSERT INTO funds (id, club_id, transfer_prefix, created_at, updated_at)
        SELECT gen_random_uuid(), c.id,
               CASE WHEN length(p) >= 2 THEN left(p, 6) ELSE left('BH' || p, 6) END,
               now(), now()
        FROM (
            SELECT id, upper(regexp_replace(monogram, '[^A-Za-z0-9]', '', 'g')) AS p FROM clubs
        ) c
        ON CONFLICT (club_id) DO NOTHING
        """
    )


TRIGGERS = """
CREATE FUNCTION ledger_entry_balanced(eid uuid) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    s bigint;
    n int;
BEGIN
    SELECT coalesce(sum(amount), 0), count(*) INTO s, n FROM postings WHERE entry_id = eid;
    IF s <> 0 OR n < 2 THEN
        RAISE EXCEPTION 'LEDGER_UNBALANCED entry % sum % lines %', eid, s, n
            USING ERRCODE = 'check_violation';
    END IF;
END $$;

CREATE FUNCTION ledger_check_balance() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_TABLE_NAME = 'postings' THEN
        PERFORM ledger_entry_balanced(NEW.entry_id);
    END IF;
    RETURN NULL;
END $$;

CREATE FUNCTION ledger_check_entry() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM ledger_entry_balanced(NEW.id);
    RETURN NULL;
END $$;

CREATE CONSTRAINT TRIGGER postings_balanced AFTER INSERT ON postings
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ledger_check_balance();
CREATE CONSTRAINT TRIGGER journal_entries_balanced AFTER INSERT ON journal_entries
    DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION ledger_check_entry();

CREATE FUNCTION ledger_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'LEDGER_IMMUTABLE: % is append-only, post a reversal instead', TG_TABLE_NAME
        USING ERRCODE = 'insufficient_privilege';
END $$;

CREATE TRIGGER journal_entries_immutable BEFORE UPDATE OR DELETE ON journal_entries
    FOR EACH ROW EXECUTE FUNCTION ledger_immutable();
CREATE TRIGGER postings_immutable BEFORE UPDATE OR DELETE ON postings
    FOR EACH ROW EXECUTE FUNCTION ledger_immutable();

CREATE FUNCTION fund_balance_cache() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    UPDATE funds f SET balance_cache = f.balance_cache + NEW.amount
    FROM ledger_accounts a
    WHERE a.id = NEW.account_id AND a.type = 'bank' AND f.id = a.fund_id;
    RETURN NULL;
END $$;

CREATE TRIGGER postings_balance_cache AFTER INSERT ON postings
    FOR EACH ROW EXECUTE FUNCTION fund_balance_cache();

CREATE FUNCTION fund_held_cache() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    UPDATE funds SET held_cache = (
        SELECT coalesce(sum(amount), 0) FROM fund_holds
        WHERE fund_id = NEW.fund_id AND status = 'active'
    ) WHERE id = NEW.fund_id;
    RETURN NULL;
END $$;

CREATE TRIGGER fund_holds_held_cache AFTER INSERT OR UPDATE ON fund_holds
    FOR EACH ROW EXECUTE FUNCTION fund_held_cache();
"""


def downgrade() -> None:
    for _t, fn in [
        ("fund_holds", "fund_held_cache"),
        ("postings", "fund_balance_cache"),
        ("postings", "ledger_immutable"),
        ("postings", "ledger_check_balance"),
        ("journal_entries", "ledger_check_entry"),
    ]:
        op.execute(f"DROP FUNCTION IF EXISTS {fn}() CASCADE")
    op.execute("DROP FUNCTION IF EXISTS ledger_entry_balanced(uuid)")
    op.drop_table("grace_period_charges")
    op.drop_index("ix_payment_intents_user_status", table_name="payment_intents")
    op.drop_index(
        "ix_payment_intents_pending_expiry",
        table_name="payment_intents",
        postgresql_where=sa.text("status = 'pending'"),
    )
    op.drop_table("payment_intents")
    op.drop_index(
        "uq_grace_periods_active",
        table_name="grace_periods",
        postgresql_where=sa.text("status = 'active'"),
    )
    op.drop_table("grace_periods")
    op.drop_index(
        "uq_fund_holds_session_active",
        table_name="fund_holds",
        postgresql_where=sa.text("status = 'active' AND session_id IS NOT NULL"),
    )
    op.drop_index(
        "uq_fund_holds_expense_active",
        table_name="fund_holds",
        postgresql_where=sa.text("status = 'active' AND expense_request_id IS NOT NULL"),
    )
    op.drop_index(
        "ix_fund_holds_fund_active",
        table_name="fund_holds",
        postgresql_where=sa.text("status = 'active'"),
    )
    op.drop_table("fund_holds")
    op.drop_index("uq_expense_approvals_step", table_name="expense_approvals")
    op.drop_index("uq_expense_approvals_person", table_name="expense_approvals")
    op.drop_table("expense_approvals")
    op.drop_index("ix_postings_entry", table_name="postings")
    op.drop_index("ix_postings_account", table_name="postings")
    op.drop_table("postings")
    op.drop_index("uq_expense_requests_code", table_name="expense_requests")
    op.drop_index("ix_expense_requests_fund_status", table_name="expense_requests")
    op.drop_table("expense_requests")
    op.drop_index(
        "uq_charges_monthly_dues",
        table_name="charges",
        postgresql_where=sa.text("kind = 'monthly_dues'"),
    )
    op.drop_index("ix_charges_session", table_name="charges")
    op.drop_index(
        "ix_charges_open",
        table_name="charges",
        postgresql_where=sa.text("status IN ('open', 'partially_paid')"),
    )
    op.drop_index("ix_charges_fund_user_status", table_name="charges")
    op.drop_table("charges")
    op.drop_index(
        "ix_bank_transactions_unprocessed",
        table_name="bank_transactions",
        postgresql_where=sa.text("processed_at IS NULL"),
    )
    op.drop_index("ix_bank_transactions_fund_status", table_name="bank_transactions")
    op.drop_table("bank_transactions")
    op.drop_index(
        "uq_ledger_accounts_key", table_name="ledger_accounts", postgresql_nulls_not_distinct=True
    )
    op.drop_table("ledger_accounts")
    op.drop_index("uq_journal_entries_reverses", table_name="journal_entries")
    op.drop_index("ix_journal_entries_ref", table_name="journal_entries")
    op.drop_index("ix_journal_entries_fund_occurred", table_name="journal_entries")
    op.drop_table("journal_entries")
    op.drop_table("funds")
