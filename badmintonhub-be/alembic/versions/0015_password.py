"""email + password sign-in (F01 UC-01-10, UC-01-11; BR-01-43 … BR-01-48): sign-up still
verifies the email with an OTP, then the user sets a password. ``users.password_hash`` (argon2id,
NULL = no password) and ``users.password_changed_at``; ``otp_challenges.purpose`` gains
``reset_password`` (forgot password).

Revision ID: 0015
Revises: 0014
Create Date: 2026-11-23
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0015"
down_revision: str | None = "0014"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def _replace_purpose_check(expr: str) -> None:
    op.drop_constraint(op.f("ck_otp_challenges_purpose"), "otp_challenges", type_="check")
    op.create_check_constraint(op.f("ck_otp_challenges_purpose"), "otp_challenges", expr)


def upgrade() -> None:
    op.add_column("users", sa.Column("password_hash", sa.Text(), nullable=True))
    op.add_column(
        "users", sa.Column("password_changed_at", sa.DateTime(timezone=True), nullable=True)
    )
    _replace_purpose_check(
        "purpose IN ('login', 'link_phone', 'link_email', 'link_account', 'step_up', "
        "'reset_password')"
    )


def downgrade() -> None:
    op.execute("DELETE FROM otp_challenges WHERE purpose = 'reset_password'")
    _replace_purpose_check(
        "purpose IN ('login', 'link_phone', 'link_email', 'link_account', 'step_up')"
    )
    op.drop_column("users", "password_changed_at")
    op.drop_column("users", "password_hash")
