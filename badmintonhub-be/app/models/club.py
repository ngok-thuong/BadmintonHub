"""Clubs module tables (ERD §4, module M4)."""

import uuid
from datetime import datetime, time

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    ForeignKey,
    Index,
    Integer,
    SmallInteger,
    String,
    Time,
    text,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import (
    CLUB_INVITATION_STATUSES,
    JOIN_MODES,
    JOIN_REQUEST_STATUSES,
    MEMBER_STATUSES,
    STANDINGS,
    check_in,
)


class Club(Timestamped, Base):
    __tablename__ = "clubs"
    __table_args__ = (
        CheckConstraint(check_in("join_mode", JOIN_MODES), name="join_mode"),
        CheckConstraint("plan IN ('free', 'pro')", name="plan"),
        CheckConstraint(
            "elo_min IS NULL OR elo_max IS NULL OR elo_min <= elo_max", name="elo_range"
        ),
        # BR-03-07: invite_only clubs are never listed.
        CheckConstraint("join_mode <> 'invite_only' OR NOT listed", name="invite_only_unlisted"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    name: Mapped[str] = mapped_column(String(40))
    slug: Mapped[str] = mapped_column(String(64), unique=True)
    monogram: Mapped[str] = mapped_column(String(3))
    color: Mapped[str | None] = mapped_column(String(9))
    description: Mapped[str | None] = mapped_column(String(160))
    area_code: Mapped[str | None] = mapped_column(String(32))
    home_venue_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("venues.id", ondelete="SET NULL")
    )
    join_mode: Mapped[str] = mapped_column(String(16), default="approval")
    join_questions: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default="[]")
    listed: Mapped[bool] = mapped_column(default=True)
    monthly_dues: Mapped[int] = mapped_column(BigInteger, default=0)
    elo_min: Mapped[int | None] = mapped_column(Integer)
    elo_max: Mapped[int | None] = mapped_column(Integer)
    plan: Mapped[str] = mapped_column(String(8), default="free")
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    version: Mapped[int] = mapped_column(Integer, default=1)
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class ClubMember(Timestamped, Base):
    __tablename__ = "club_members"
    __table_args__ = (
        CheckConstraint(check_in("status", MEMBER_STATUSES), name="status"),
        CheckConstraint(check_in("standing", STANDINGS), name="standing"),
        Index("uq_club_members_club_user", "club_id", "user_id", unique=True),
        # I-02: at most one primary club per user.
        Index(
            "uq_club_members_primary",
            "user_id",
            unique=True,
            postgresql_where=text("is_primary AND status = 'active'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    status: Mapped[str] = mapped_column(String(8), default="active")
    is_primary: Mapped[bool] = mapped_column(default=False)
    standing: Mapped[str] = mapped_column(String(12), default="good")
    joined_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    left_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class ClubSchedule(Timestamped, Base):
    __tablename__ = "club_schedules"
    __table_args__ = (
        CheckConstraint("weekday BETWEEN 1 AND 7", name="weekday"),
        CheckConstraint("start_time < end_time", name="time_range"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    weekday: Mapped[int] = mapped_column(SmallInteger)  # 1 = Thứ 2 … 7 = Chủ nhật
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[time] = mapped_column(Time)
    venue_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("venues.id", ondelete="SET NULL"))


class ClubFinancePolicy(Timestamped, Base):
    __tablename__ = "club_finance_policies"

    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), primary_key=True
    )
    dual_approval_threshold: Mapped[int] = mapped_column(BigInteger, default=2_000_000)
    creator_cannot_approve: Mapped[bool] = mapped_column(default=True)
    dues_day_of_month: Mapped[int] = mapped_column(SmallInteger, default=1)
    restrict_after_months_overdue: Mapped[int] = mapped_column(SmallInteger, default=2)
    restrict_debt_over: Mapped[int] = mapped_column(BigInteger, default=300_000)
    grace_days: Mapped[int] = mapped_column(SmallInteger, default=7)
    cancel_free_hours: Mapped[int] = mapped_column(SmallInteger, default=4)
    dues_due_day: Mapped[int] = mapped_column(SmallInteger, default=25)
    require_receipt_above: Mapped[int | None] = mapped_column(BigInteger)
    expense_pending_ttl_days: Mapped[int] = mapped_column(SmallInteger, default=14)
    feed_blocked_when_restricted: Mapped[bool] = mapped_column(default=True)


class ClubJoinRequest(Timestamped, Base):
    __tablename__ = "club_join_requests"
    __table_args__ = (
        CheckConstraint(check_in("status", JOIN_REQUEST_STATUSES), name="status"),
        # BR-03-09: one pending request per user per club.
        Index(
            "uq_join_requests_pending",
            "club_id",
            "user_id",
            unique=True,
            postgresql_where=text("status = 'pending'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    # FK created by migration 0009 (invites come after clubs/sessions).
    invite_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("invites.id", ondelete="SET NULL")
    )
    message: Mapped[str | None] = mapped_column(String(300))
    answers: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default="[]")
    status: Mapped[str] = mapped_column(String(12), default="pending")
    decided_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    decided_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    reject_reason: Mapped[str | None] = mapped_column(String(300))
    share_reason: Mapped[bool] = mapped_column(default=False)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)


class ClubInvitation(Timestamped, Base):
    __tablename__ = "club_invitations"
    __table_args__ = (
        CheckConstraint(check_in("status", CLUB_INVITATION_STATUSES), name="status"),
        Index(
            "uq_club_invitations_pending",
            "club_id",
            "invitee_id",
            unique=True,
            postgresql_where=text("status = 'pending'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    invitee_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    invited_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    status: Mapped[str] = mapped_column(String(10), default="pending")
    message: Mapped[str | None] = mapped_column(String(300))
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
