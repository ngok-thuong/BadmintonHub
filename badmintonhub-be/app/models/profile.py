"""Profile module tables (ERD §2, module M2): player_profiles, user_settings."""

import uuid
from datetime import date, datetime
from typing import Any

from sqlalchemy import CheckConstraint, Date, ForeignKey, Integer, String, Text, func
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, utcnow
from app.models.enums import (
    ELO_VISIBILITIES,
    GENDERS,
    HANDEDNESS,
    INVITE_POLICIES,
    THEMES,
    check_in,
)

DEFAULT_NOTIFY: dict[str, Any] = {
    "session": True,
    "match": True,
    "fund": True,
    "social": False,
    "club": True,
    "system": True,
    "remind_before_min": 120,
    # F11 BR-11-06: default quiet hours 22:00-06:00 (device time zone).
    "quiet_hours": {"enabled": True, "start": "22:00", "end": "06:00"},
}


class PlayerProfile(Timestamped, Base):
    __tablename__ = "player_profiles"
    __table_args__ = (
        CheckConstraint(
            "handedness IS NULL OR " + check_in("handedness", HANDEDNESS), name="handedness"
        ),
        CheckConstraint("gender IS NULL OR " + check_in("gender", GENDERS), name="gender"),
        CheckConstraint(
            "self_assessed_rating IS NULL OR self_assessed_rating IN (1000, 1200, 1350, 1500)",
            name="self_assessed_rating",
        ),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    full_name: Mapped[str | None] = mapped_column(String(50))
    display_name: Mapped[str | None] = mapped_column(String(20))
    avatar_key: Mapped[str | None] = mapped_column(Text)
    bio: Mapped[str | None] = mapped_column(String(150))
    birth_date: Mapped[date | None] = mapped_column(Date)
    gender: Mapped[str | None] = mapped_column(String(8))
    handedness: Mapped[str | None] = mapped_column(String(8))
    racket: Mapped[str | None] = mapped_column(String(40))
    events: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    areas: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    time_slots: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    self_assessed_rating: Mapped[int | None] = mapped_column(Integer)
    # BR-01-18: skipped the level question -> 1.200 used, remind to complete.
    needs_rating_review: Mapped[bool] = mapped_column(default=False, server_default="false")
    onboarded_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    onboarding_completed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    onboarding_club_choice: Mapped[str | None] = mapped_column(String(16))


class UserSettings(Timestamped, Base):
    __tablename__ = "user_settings"
    __table_args__ = (
        CheckConstraint(check_in("elo_visibility", ELO_VISIBILITIES), name="elo_visibility"),
        CheckConstraint(check_in("invite_policy", INVITE_POLICIES), name="invite_policy"),
        CheckConstraint(check_in("theme", THEMES), name="theme"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    notify: Mapped[dict[str, Any]] = mapped_column(JSONB, default=lambda: dict(DEFAULT_NOTIFY))
    elo_visibility: Mapped[str] = mapped_column(String(16), default="club_members")
    searchable: Mapped[bool] = mapped_column(default=True)
    invite_policy: Mapped[str] = mapped_column(String(16), default="anyone")
    language: Mapped[str] = mapped_column(String(8), default="vi")
    theme: Mapped[str] = mapped_column(String(8), default="light")
    phone_visible_to_club: Mapped[bool] = mapped_column(default=False)


class UserBlock(Base):
    """``blocker_id`` blocked ``blocked_id`` (ERD §2, F02 BR-02-20). The block endpoints land
    with the profile sprint; F11 already reads the table (BR-11-10)."""

    __tablename__ = "user_blocks"
    __table_args__ = (CheckConstraint("blocker_id <> blocked_id", name="not_self"),)

    blocker_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    blocked_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=func.now()
    )
