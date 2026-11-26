"""bank webhook secret rotation (F08 BR-08-14): ``funds.webhook_secret_prev_enc`` and
``funds.webhook_secret_prev_expires_at`` keep the replaced secret valid for 24 hours.

Revision ID: 0017
Revises: 0016
Create Date: 2026-11-26
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0017"
down_revision: str | None = "0016"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column("funds", sa.Column("webhook_secret_prev_enc", sa.Text(), nullable=True))
    op.add_column(
        "funds",
        sa.Column("webhook_secret_prev_expires_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("funds", "webhook_secret_prev_expires_at")
    op.drop_column("funds", "webhook_secret_prev_enc")
