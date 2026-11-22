"""Invites module tables (ERD §9, module M11): invites, invite_redemptions."""

import uuid
from datetime import date, datetime

from sqlalchemy import CheckConstraint, Date, ForeignKey, Index, Integer, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id
from app.models.enums import AUDIENCES, INVITE_RESULTS, INVITE_TARGETS, check_in


class Invite(Timestamped, Base):
    __tablename__ = "invites"
    __table_args__ = (
        CheckConstraint(check_in("target_type", INVITE_TARGETS), name="target_type"),
        CheckConstraint("audience IS NULL OR " + check_in("audience", AUDIENCES), name="audience"),
        CheckConstraint("code ~ '^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$'", name="code_alphabet"),
        Index("ix_invites_target", "target_type", "target_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    code: Mapped[str] = mapped_column(String(6), unique=True)  # I-10, also for revoked codes
    target_type: Mapped[str] = mapped_column(String(8))
    target_id: Mapped[uuid.UUID]
    occurrence_date: Mapped[date | None] = mapped_column(Date)
    created_by: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL")
    )
    audience: Mapped[str | None] = mapped_column(String(20))
    requires_approval: Mapped[bool] = mapped_column(default=False)
    elo_min: Mapped[int | None] = mapped_column(Integer)
    elo_max: Mapped[int | None] = mapped_column(Integer)
    max_uses: Mapped[int | None] = mapped_column(Integer)
    uses: Mapped[int] = mapped_column(Integer, default=0)
    scans: Mapped[int] = mapped_column(Integer, default=0)
    expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    revoked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class InviteRedemption(Timestamped, Base):
    __tablename__ = "invite_redemptions"
    __table_args__ = (CheckConstraint(check_in("result", INVITE_RESULTS), name="result"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    invite_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("invites.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    result: Mapped[str] = mapped_column(String(16))
