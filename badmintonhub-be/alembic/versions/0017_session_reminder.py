"""session_registrations.reminded_start_at (F05 UC-05-11, F11 session_reminder)

The ``start_at`` the last ``session_reminder`` was sent for: the job reminds a registration once
per start time (BR-05-28) and again only when the session moved (F11 §9, "đổi lịch sau khi đã
hẹn nhắc"). Kept on the registration so deleting the notification never triggers a resend.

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
    op.add_column(
        "session_registrations",
        sa.Column("reminded_start_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    op.drop_column("session_registrations", "reminded_start_at")
