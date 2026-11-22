"""RBAC module tables (ERD §9, module M5). Step-up ships first because account deletion and
identity unlink (F01/F02) need it; roles + audit arrive with clubs (migration 0007)."""

import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, ForeignKey, Index, Integer, LargeBinary, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id
from app.models.enums import check_in

STEP_UP_METHODS = ("biometric", "otp")
STEP_UP_STATUSES = ("pending", "passed", "failed", "expired")


class StepUpChallenge(Timestamped, Base):
    __tablename__ = "step_up_challenges"
    __table_args__ = (
        CheckConstraint(check_in("method", STEP_UP_METHODS), name="method"),
        CheckConstraint(check_in("status", STEP_UP_STATUSES), name="status"),
        Index("ix_step_up_challenges_user_created", "user_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    purpose: Mapped[str] = mapped_column(String(64))
    method: Mapped[str] = mapped_column(String(16), default="otp")
    status: Mapped[str] = mapped_column(String(16), default="pending")
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    # FK to clubs is added with the clubs migration.
    club_id: Mapped[uuid.UUID | None] = mapped_column()
    payload_hash: Mapped[bytes | None] = mapped_column(LargeBinary)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    otp_challenge_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("otp_challenges.id", ondelete="SET NULL")
    )
    token_hash: Mapped[str | None] = mapped_column(String(64), unique=True)
    token_expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    consumed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
