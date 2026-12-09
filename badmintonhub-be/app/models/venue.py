"""Venue module tables (ERD §5, module M8): venues, courts, pricing rules, bookings (EXCLUDE
I-03), club court holds, reviews and bookmarks (F07)."""

import uuid
from datetime import date, datetime, time
from typing import Any

from geoalchemy2 import Geography
from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    Computed,
    Date,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    String,
    Text,
    Time,
    text,
)
from sqlalchemy.dialects.postgresql import ARRAY, JSONB, TSTZRANGE, ExcludeConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import (
    BOOKING_STATUSES,
    COURT_HOLD_STATUSES,
    COURT_SURFACES,
    VENUE_STATUSES,
    check_in,
)


class Venue(Timestamped, Base):
    __tablename__ = "venues"
    __table_args__ = (
        Index("ix_venues_location", "location", postgresql_using="gist"),
        CheckConstraint(check_in("status", VENUE_STATUSES), name="status"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    name: Mapped[str] = mapped_column(String(120))
    address: Mapped[str] = mapped_column(String(200))
    district_code: Mapped[str | None] = mapped_column(String(32))
    location: Mapped[Any] = mapped_column(Geography("POINT", srid=4326, spatial_index=False))
    open_hours: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    amenities: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    phone: Mapped[str | None] = mapped_column(String(20))
    rating_avg: Mapped[float | None] = mapped_column(Numeric(2, 1))
    review_count: Mapped[int] = mapped_column(Integer, default=0)
    is_partner: Mapped[bool] = mapped_column(default=False)
    # CANON prices (pricing_rules arrive with booking, P1); used for session cost estimates.
    price_regular: Mapped[int | None] = mapped_column(Integer)
    price_peak: Mapped[int | None] = mapped_column(Integer)
    # D-07-07: closed venues answer VENUE_NOT_FOUND.
    status: Mapped[str] = mapped_column(String(8), default="active", server_default="active")
    # Ratings imported with the venue data (star -> count, e.g. {"5": 231, ...}); app reviews are
    # added on top so rating_avg / review_count stay = AVG / COUNT over both (BR-07-19).
    rating_base: Mapped[dict[str, int]] = mapped_column(JSONB, default=dict, server_default="{}")


class Court(Timestamped, Base):
    __tablename__ = "courts"
    __table_args__ = (CheckConstraint(check_in("surface", COURT_SURFACES), name="surface"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    venue_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("venues.id", ondelete="CASCADE"), index=True
    )
    name: Mapped[str] = mapped_column(String(40))
    surface: Mapped[str] = mapped_column(String(8), default="pvc")
    active: Mapped[bool] = mapped_column(default=True)


class PricingRule(Timestamped, Base):
    """BR-07-04/05: one rule covers each open minute; slot price = price_per_hour / 2."""

    __tablename__ = "pricing_rules"
    __table_args__ = (
        CheckConstraint("start_time < end_time", name="time_range"),
        CheckConstraint("weekday_mask BETWEEN 1 AND 127", name="weekday_mask"),
        CheckConstraint("price_per_hour > 0", name="price"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    venue_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("venues.id", ondelete="CASCADE"), index=True
    )
    weekday_mask: Mapped[int] = mapped_column(Integer, default=127)  # bit 1..7 = Mon..Sun
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[time] = mapped_column(Time)
    price_per_hour: Mapped[int] = mapped_column(BigInteger)
    is_peak: Mapped[bool] = mapped_column(default=False)
    valid_from: Mapped[date] = mapped_column(Date)
    valid_to: Mapped[date | None] = mapped_column(Date)


class ClubCourtHold(Timestamped, Base):
    """UC-07-05: weekly fixed hold of one court by a club (discount 10%)."""

    __tablename__ = "club_court_holds"
    __table_args__ = (
        CheckConstraint(check_in("status", COURT_HOLD_STATUSES), name="status"),
        CheckConstraint("weekday BETWEEN 1 AND 7", name="weekday"),
        CheckConstraint("start_time < end_time", name="time_range"),
        CheckConstraint("discount_pct BETWEEN 0 AND 100", name="discount"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("clubs.id", ondelete="CASCADE"), index=True
    )
    court_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("courts.id", ondelete="CASCADE"), index=True
    )
    venue_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("venues.id", ondelete="CASCADE"))
    weekday: Mapped[int] = mapped_column(Integer)  # ISO 1 = Monday … 7 = Sunday
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[time] = mapped_column(Time)
    discount_pct: Mapped[int] = mapped_column(Integer, default=10)
    valid_from: Mapped[date] = mapped_column(Date)
    valid_to: Mapped[date] = mapped_column(Date)
    status: Mapped[str] = mapped_column(String(8), default="active")
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    # Bookings exist up to this day (BR-07-16 horizon, extended by the daily job).
    generated_until: Mapped[date | None] = mapped_column(Date)


class Booking(Timestamped, Base):
    """A court for a time range (BR-07-07). ``period`` is generated from start/end so the
    EXCLUDE constraint (I-03) works on it while the ORM deals with plain timestamps."""

    __tablename__ = "bookings"
    __table_args__ = (
        CheckConstraint(check_in("status", BOOKING_STATUSES), name="status"),
        CheckConstraint("start_at < end_at", name="time_range"),
        CheckConstraint("price_total >= 0", name="price"),
        ExcludeConstraint(
            ("court_id", "="),
            ("period", "&&"),
            name="ex_bookings_court_period",
            using="gist",
            where=text("status IN ('held', 'confirmed')"),
        ),
        Index(
            "ix_bookings_held_by_user",
            "booked_by",
            "status",
            postgresql_where=text("status = 'held'"),
        ),
        Index("ix_bookings_venue_start", "venue_id", "start_at"),
        Index("ix_bookings_booked_by_start", "booked_by", "start_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    # One POST /bookings (or one generated occurrence): confirm / cancel act on the group.
    group_id: Mapped[uuid.UUID] = mapped_column(index=True)
    court_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("courts.id", ondelete="CASCADE"))
    venue_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("venues.id", ondelete="CASCADE"))
    start_at: Mapped[datetime] = mapped_column(UTCDateTime)
    end_at: Mapped[datetime] = mapped_column(UTCDateTime)
    period: Mapped[Any] = mapped_column(
        TSTZRANGE, Computed("tstzrange(start_at, end_at, '[)')", persisted=True)
    )
    booked_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    club_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("clubs.id", ondelete="SET NULL"), index=True
    )
    session_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("sessions.id", ondelete="SET NULL"), index=True
    )
    club_court_hold_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("club_court_holds.id", ondelete="SET NULL"), index=True
    )
    status: Mapped[str] = mapped_column(String(10), default="held")
    price_base: Mapped[int] = mapped_column(BigInteger, default=0)
    discount_pct: Mapped[int] = mapped_column(Integer, default=0)
    discount_amount: Mapped[int] = mapped_column(BigInteger, default=0)
    price_total: Mapped[int] = mapped_column(BigInteger, default=0)  # snapshot (BR-07-06)
    hold_expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    confirmed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    cancelled_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    cancelled_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))


class VenueReview(Timestamped, Base):
    __tablename__ = "venue_reviews"
    __table_args__ = (
        CheckConstraint("stars BETWEEN 1 AND 5", name="stars"),
        Index("uq_venue_reviews_venue_user", "venue_id", "user_id", unique=True),
        Index("ix_venue_reviews_venue_created", "venue_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    venue_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("venues.id", ondelete="CASCADE"))
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    stars: Mapped[int] = mapped_column(Integer)
    body: Mapped[str | None] = mapped_column(Text)
    tags: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")


class VenueBookmark(Base):
    """D-07-05: "Lưu sân"."""

    __tablename__ = "venue_bookmarks"

    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    venue_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("venues.id", ondelete="CASCADE"), primary_key=True
    )
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )
