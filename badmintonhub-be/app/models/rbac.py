"""RBAC module tables (ERD §4, §9, module M5): step_up_challenges, club_member_roles,
audit_logs. member_permission_overrides / audit_checkpoints are P1."""

import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    ForeignKey,
    Index,
    Integer,
    LargeBinary,
    String,
    text,
)
from sqlalchemy.dialects.postgresql import INET, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import AUDIT_AUTH_METHODS, CLUB_ROLES, check_in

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
    club_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    payload_hash: Mapped[bytes | None] = mapped_column(LargeBinary)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    otp_challenge_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("otp_challenges.id", ondelete="SET NULL")
    )
    token_hash: Mapped[str | None] = mapped_column(String(64), unique=True)
    token_expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    consumed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class ClubMemberRole(Base):
    """One active role per member (I-15); exactly one active chairman per club (I-01).
    Revoking sets ``revoked_at`` — rows are never deleted (BR-04-06)."""

    __tablename__ = "club_member_roles"
    __table_args__ = (
        CheckConstraint(check_in("role", CLUB_ROLES), name="role"),
        Index(
            "uq_member_roles_active",
            "club_member_id",
            unique=True,
            postgresql_where=text("revoked_at IS NULL"),
        ),
        Index(
            "uq_member_roles_chairman",
            "club_id",
            unique=True,
            postgresql_where=text("role = 'chairman' AND revoked_at IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    club_member_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("club_members.id", ondelete="CASCADE"), index=True
    )
    role: Mapped[str] = mapped_column(String(16))
    scope: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict, server_default="{}")
    granted_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    granted_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    revoked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    revoked_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))


class AuditLog(Base):
    """Append-only, hash-chained per club (I-12, BR-04-18/19). ``seq``, ``prev_hash`` and
    ``hash`` are computed by the ``audit_chain`` trigger under an advisory lock; UPDATE and
    DELETE are rejected by ``audit_immutable``."""

    __tablename__ = "audit_logs"
    __table_args__ = (
        CheckConstraint(check_in("auth_method", AUDIT_AUTH_METHODS), name="auth_method"),
        Index("uq_audit_logs_club_seq", "club_id", "seq", unique=True),
        Index("ix_audit_logs_club_created", "club_id", text("created_at DESC")),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    action: Mapped[str] = mapped_column(String(48))
    target_type: Mapped[str] = mapped_column(String(32))
    target_id: Mapped[uuid.UUID | None] = mapped_column()
    before: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    after: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    auth_method: Mapped[str] = mapped_column(String(16), default="none")
    device: Mapped[str | None] = mapped_column(String(120))
    ip: Mapped[str | None] = mapped_column(INET)
    prev_hash: Mapped[bytes | None] = mapped_column(LargeBinary)
    hash: Mapped[bytes | None] = mapped_column(LargeBinary)
    seq: Mapped[int | None] = mapped_column(BigInteger)
    step_up_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("step_up_challenges.id", ondelete="SET NULL")
    )
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )
