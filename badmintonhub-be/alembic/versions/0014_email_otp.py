"""email + OTP login (F01 UC-01-08, BR-01-31 … BR-01-37): otp_challenges can target an email
(``email`` column, ``channel='email'``, ``phone_e164`` nullable, exactly one target), explicit
``status`` (pending | verified | failed | cancelled), delivery tracking for the background
sender (``delivery_status``, ``provider``, ``provider_message_id``), purpose ``link_email``;
``user_identities.provider`` gains ``email``; new ``email_suppressions`` (bounce / complaint).

Revision ID: 0014
Revises: 0013
Create Date: 2026-11-23
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0014"
down_revision: str | None = "0013"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def _replace_check(table: str, name: str, expr: str) -> None:
    op.drop_constraint(op.f(f"ck_{table}_{name}"), table, type_="check")
    op.create_check_constraint(op.f(f"ck_{table}_{name}"), table, expr)


def upgrade() -> None:
    # --- otp_challenges -------------------------------------------------------------
    op.add_column("otp_challenges", sa.Column("email", sa.String(length=320), nullable=True))
    op.add_column(
        "otp_challenges",
        sa.Column("status", sa.String(length=16), server_default="pending", nullable=False),
    )
    op.add_column(
        "otp_challenges",
        sa.Column("delivery_status", sa.String(length=16), server_default="sent", nullable=False),
    )
    op.add_column("otp_challenges", sa.Column("provider", sa.String(length=16), nullable=True))
    op.add_column(
        "otp_challenges", sa.Column("provider_message_id", sa.String(length=128), nullable=True)
    )
    op.alter_column("otp_challenges", "phone_e164", existing_type=sa.String(20), nullable=True)
    # Back-fill the explicit state for existing phone challenges.
    op.execute("UPDATE otp_challenges SET status = 'verified' WHERE consumed_at IS NOT NULL")
    op.execute(
        "UPDATE otp_challenges SET status = 'failed' WHERE consumed_at IS NULL AND attempts >= 5"
    )
    _replace_check("otp_challenges", "channel", "channel IN ('sms', 'zalo', 'email')")
    _replace_check(
        "otp_challenges",
        "purpose",
        "purpose IN ('login', 'link_phone', 'link_email', 'link_account', 'step_up')",
    )
    op.create_check_constraint(
        op.f("ck_otp_challenges_status"),
        "otp_challenges",
        "status IN ('pending', 'verified', 'failed', 'cancelled')",
    )
    op.create_check_constraint(
        op.f("ck_otp_challenges_delivery_status"),
        "otp_challenges",
        "delivery_status IN ('queued', 'sent', 'delivery_failed')",
    )
    op.create_check_constraint(
        op.f("ck_otp_challenges_target"), "otp_challenges", "num_nonnulls(phone_e164, email) = 1"
    )
    op.create_check_constraint(
        op.f("ck_otp_challenges_email_channel"),
        "otp_challenges",
        "(channel = 'email') = (email IS NOT NULL)",
    )
    op.create_index(
        "ix_otp_challenges_email_created", "otp_challenges", ["email", "created_at"], unique=False
    )

    # --- user_identities ------------------------------------------------------------
    _replace_check(
        "user_identities", "provider", "provider IN ('phone', 'email', 'google', 'facebook')"
    )

    # --- email_suppressions ---------------------------------------------------------
    op.create_table(
        "email_suppressions",
        sa.Column("email", sa.String(length=320), nullable=False),
        sa.Column("reason", sa.String(length=16), nullable=False),
        sa.Column("provider", sa.String(length=16), nullable=True),
        sa.Column("until", sa.DateTime(timezone=True), nullable=False),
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
            "reason IN ('hard_bounce', 'complaint', 'manual')",
            name=op.f("ck_email_suppressions_reason"),
        ),
        sa.PrimaryKeyConstraint("email", name=op.f("pk_email_suppressions")),
    )
    op.execute(
        "CREATE TRIGGER trg_email_suppressions_updated_at BEFORE UPDATE ON email_suppressions "
        "FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )


def downgrade() -> None:
    op.drop_table("email_suppressions")
    op.execute("DELETE FROM user_identities WHERE provider = 'email'")
    _replace_check("user_identities", "provider", "provider IN ('phone', 'google', 'facebook')")

    op.execute("DELETE FROM otp_challenges WHERE email IS NOT NULL OR purpose = 'link_email'")
    op.drop_index("ix_otp_challenges_email_created", table_name="otp_challenges")
    for name in ("email_channel", "target", "delivery_status", "status"):
        op.drop_constraint(op.f(f"ck_otp_challenges_{name}"), "otp_challenges", type_="check")
    _replace_check(
        "otp_challenges",
        "purpose",
        "purpose IN ('login', 'link_phone', 'link_account', 'step_up')",
    )
    _replace_check("otp_challenges", "channel", "channel IN ('sms', 'zalo')")
    op.alter_column("otp_challenges", "phone_e164", existing_type=sa.String(20), nullable=False)
    for col in ("provider_message_id", "provider", "delivery_status", "status", "email"):
        op.drop_column("otp_challenges", col)
