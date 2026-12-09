"""Sessions module tables (ERD §6, module M6)."""

import uuid
from datetime import date, datetime
from typing import Any

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    Date,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    text,
)
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id
from app.models.enums import (
    AUDIENCES,
    CHECK_IN_METHODS,
    COST_SPLITS,
    EXPENSE_CATEGORIES,
    REGISTRATION_SOURCES,
    REGISTRATION_STATUSES,
    SESSION_STATUSES,
    check_in,
)


class SessionSeries(Timestamped, Base):
    __tablename__ = "session_series"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    rrule: Mapped[str] = mapped_column(String(200))
    template: Mapped[dict[str, Any]] = mapped_column(JSONB)
    until: Mapped[date | None] = mapped_column(Date)
    exdates: Mapped[list[date]] = mapped_column(ARRAY(Date), default=list, server_default="{}")
    materialized_until: Mapped[date | None] = mapped_column(Date)
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))


class Session(Timestamped, Base):
    __tablename__ = "sessions"
    __table_args__ = (
        CheckConstraint(check_in("status", SESSION_STATUSES), name="status"),
        CheckConstraint(check_in("audience", AUDIENCES), name="audience"),
        CheckConstraint(check_in("cost_split", COST_SPLITS), name="cost_split"),
        CheckConstraint("start_at < end_at", name="time_range"),
        CheckConstraint("capacity BETWEEN 2 AND 24", name="capacity"),
        CheckConstraint(
            "elo_min IS NULL OR elo_max IS NULL OR elo_min <= elo_max", name="elo_range"
        ),
        Index("ix_sessions_club_start", "club_id", "start_at"),
        Index(
            "ix_sessions_open_games",
            "start_at",
            postgresql_where=text("audience <> 'club_members' AND status IN ('open', 'full')"),
        ),
        Index("uq_sessions_series_day", "series_id", "occurrence_date", unique=True),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    series_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("session_series.id", ondelete="SET NULL")
    )
    occurrence_date: Mapped[date | None] = mapped_column(Date)
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    title: Mapped[str] = mapped_column(String(80))
    venue_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("venues.id", ondelete="SET NULL"))
    start_at: Mapped[datetime] = mapped_column(UTCDateTime)
    end_at: Mapped[datetime] = mapped_column(UTCDateTime)
    capacity: Mapped[int] = mapped_column(Integer, default=8)
    audience: Mapped[str] = mapped_column(String(20), default="club_members")
    elo_min: Mapped[int | None] = mapped_column(Integer)
    elo_max: Mapped[int | None] = mapped_column(Integer)
    allow_waitlist: Mapped[bool] = mapped_column(default=True)
    waitlist_max: Mapped[int] = mapped_column(Integer, default=4)
    guests_need_approval: Mapped[bool] = mapped_column(default=False)
    shuttle_type: Mapped[str | None] = mapped_column(String(40))
    fund_subsidy: Mapped[int] = mapped_column(BigInteger, default=0)
    cost_split: Mapped[str] = mapped_column(String(20), default="equal_checked_in")
    fixed_fee: Mapped[int | None] = mapped_column(BigInteger)
    registration_closes_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    status: Mapped[str] = mapped_column(String(12), default="open")
    cancel_reason: Mapped[str | None] = mapped_column(String(300))
    cancel_free_hours: Mapped[int | None] = mapped_column(Integer)
    ranked_default: Mapped[bool] = mapped_column(default=True)
    event_types: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    notes: Mapped[str | None] = mapped_column(String(500))
    expenses_confirmed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    settled_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    settled_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    # Last time start/end/venue/courts changed: registered players may cancel free for 24 h.
    changed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    version: Mapped[int] = mapped_column(Integer, default=1)


class SessionCourt(Base):
    __tablename__ = "session_courts"

    session_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("sessions.id", ondelete="CASCADE"), primary_key=True
    )
    court_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("courts.id", ondelete="CASCADE"), primary_key=True
    )
    booking_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("bookings.id", ondelete="SET NULL")
    )


class SessionRegistration(Timestamped, Base):
    __tablename__ = "session_registrations"
    __table_args__ = (
        CheckConstraint(check_in("status", REGISTRATION_STATUSES), name="status"),
        CheckConstraint(check_in("source", REGISTRATION_SOURCES), name="source"),
        CheckConstraint(
            "check_in_method IS NULL OR " + check_in("check_in_method", CHECK_IN_METHODS),
            name="check_in_method",
        ),
        CheckConstraint("user_id IS NOT NULL OR guest_name IS NOT NULL", name="who"),
        # I-04: slot numbers are unique among people holding a slot; one live row per user.
        Index(
            "uq_registrations_slot",
            "session_id",
            "slot_no",
            unique=True,
            postgresql_where=text("status IN ('registered', 'checked_in')"),
        ),
        Index(
            "uq_registrations_user",
            "session_id",
            "user_id",
            unique=True,
            postgresql_where=text("status <> 'cancelled' AND user_id IS NOT NULL"),
        ),
        Index("ix_registrations_session_status", "session_id", "status"),
        Index("ix_registrations_user_status", "user_id", "status", "session_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    session_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("sessions.id", ondelete="CASCADE"))
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    guest_name: Mapped[str | None] = mapped_column(String(50))
    status: Mapped[str] = mapped_column(String(16))
    slot_no: Mapped[int | None] = mapped_column(Integer)
    waitlist_pos: Mapped[int | None] = mapped_column(Integer)
    source: Mapped[str] = mapped_column(String(8), default="manual")
    # FK created by migration 0009 (invites come after clubs/sessions).
    invite_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("invites.id", ondelete="SET NULL")
    )
    is_guest: Mapped[bool] = mapped_column(default=False)
    checked_in_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    check_in_method: Mapped[str | None] = mapped_column(String(8))
    cancelled_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    cancel_fee_waived: Mapped[bool] = mapped_column(default=False)
    cancelled_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    cancel_reason: Mapped[str | None] = mapped_column(String(300))
    decided_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    promoted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    # F05 UC-05-11: the start_at the last session_reminder was sent for (NULL = never). A moved
    # session (start_at differs) is reminded again; a deleted notification is not (migration 0017).
    reminded_start_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class SessionExpense(Timestamped, Base):
    __tablename__ = "session_expenses"
    __table_args__ = (
        CheckConstraint(check_in("category", EXPENSE_CATEGORIES), name="category"),
        CheckConstraint("amount >= 0", name="amount"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    session_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("sessions.id", ondelete="CASCADE"), index=True
    )
    category: Mapped[str] = mapped_column(String(8))
    label: Mapped[str] = mapped_column(String(80))
    amount: Mapped[int] = mapped_column(BigInteger)
