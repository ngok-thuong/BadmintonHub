"""Rating module tables (ERD §3, module M3): seasons, tier_definitions, player_ratings,
rating_events."""

import uuid
from datetime import date

from sqlalchemy import CheckConstraint, Date, ForeignKey, Index, Integer, String, Text, text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, new_id
from app.models.enums import RATING_REASONS, check_in


class Season(Timestamped, Base):
    __tablename__ = "seasons"
    __table_args__ = (
        # I-18: exactly one current season.
        Index(
            "uq_seasons_is_current", "is_current", unique=True, postgresql_where=text("is_current")
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    name: Mapped[str] = mapped_column(String(50))
    starts_on: Mapped[date] = mapped_column(Date)
    ends_on: Mapped[date] = mapped_column(Date)
    is_current: Mapped[bool] = mapped_column(default=False)


class TierDefinition(Base):
    __tablename__ = "tier_definitions"

    code: Mapped[str] = mapped_column(String(32), primary_key=True)
    name: Mapped[str] = mapped_column(String(50))
    min_rating: Mapped[int] = mapped_column(Integer)
    max_rating: Mapped[int | None] = mapped_column(Integer)
    sort_order: Mapped[int] = mapped_column(Integer)


class PlayerRating(Timestamped, Base):
    __tablename__ = "player_ratings"
    __table_args__ = (
        # I-13
        Index("uq_player_ratings_user_season", "user_id", "season_id", unique=True),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    season_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("seasons.id", ondelete="CASCADE"))
    rating: Mapped[int] = mapped_column(Integer)
    peak_rating: Mapped[int] = mapped_column(Integer)
    games_played: Mapped[int] = mapped_column(Integer, default=0)
    wins: Mapped[int] = mapped_column(Integer, default=0)
    provisional_left: Mapped[int] = mapped_column(Integer, default=5)


class RatingEvent(Timestamped, Base):
    __tablename__ = "rating_events"
    __table_args__ = (
        CheckConstraint(check_in("reason", RATING_REASONS), name="reason"),
        Index("ix_rating_events_user_created", "user_id", text("created_at DESC")),
        # UC-06-06 E1 / BR-06-22: a match moves a player's Elo at most once, and is reversed at
        # most once (BR-06-26), so re-running the Elo job is a no-op.
        Index(
            "uq_rating_events_match_user",
            "match_id",
            "user_id",
            "reason",
            unique=True,
            postgresql_where=text("reason IN ('match', 'match_void')"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    match_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("matches.id"))
    season_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("seasons.id", ondelete="CASCADE"))
    rating_before: Mapped[int] = mapped_column(Integer)
    rating_after: Mapped[int] = mapped_column(Integer)
    delta: Mapped[int] = mapped_column(Integer)
    reason: Mapped[str] = mapped_column(String(16))
    adjusted_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    note: Mapped[str | None] = mapped_column(Text)
    # Beyond ERD §3 (ERD §14 v1.7): this ``match`` row consumed one provisional game, so a
    # ``match_void`` gives it back exactly (UC-06-05 A1).
    provisional_used: Mapped[bool] = mapped_column(default=False, server_default="false")
