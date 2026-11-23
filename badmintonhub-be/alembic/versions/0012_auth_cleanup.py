"""auth scope (F01, 23/11/2026): phone OTP + Google + Facebook only. Drop Sign in with Apple
and email/password: users.password_hash, user_identities.provider_refresh_token_enc (Apple
revocation), 'apple' from the provider CHECK.

Apple identities are deleted. Accounts that could only sign in with Apple or a password lose
their login method (dev data only at this point; production had none).

Revision ID: 0012
Revises: 0011
Create Date: 2026-11-23
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0012"
down_revision: str | None = "0011"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.execute("DELETE FROM user_identities WHERE provider = 'apple'")
    op.drop_constraint(op.f("ck_user_identities_provider"), "user_identities", type_="check")
    op.create_check_constraint(
        op.f("ck_user_identities_provider"),
        "user_identities",
        "provider IN ('phone', 'google', 'facebook')",
    )
    op.drop_column("user_identities", "provider_refresh_token_enc")
    op.drop_column("users", "password_hash")


def downgrade() -> None:
    op.add_column("users", sa.Column("password_hash", sa.Text(), nullable=True))
    op.add_column(
        "user_identities", sa.Column("provider_refresh_token_enc", sa.Text(), nullable=True)
    )
    op.drop_constraint(op.f("ck_user_identities_provider"), "user_identities", type_="check")
    op.create_check_constraint(
        op.f("ck_user_identities_provider"),
        "user_identities",
        "provider IN ('phone', 'google', 'apple', 'facebook')",
    )
