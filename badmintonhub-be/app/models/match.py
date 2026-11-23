"""Matches module tables (ERD §7, module M7): matches, match_participants, match_games,
score_events, match_confirmations."""

import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    BigInteger,
    CheckConstraint,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    String,
    Text,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import (
    CONFIRM_DECISIONS,
    CONFIRM_METHODS,
    DERIVED_EVENT_KINDS,
    EVENT_TYPES,
    MATCH_END_REASONS,
    MATCH_LIFECYCLE_STATUSES,
    SCORE_EVENT_KINDS,
    SERVE_SIDES,
    TEAMS,
    check_in,
)

_DERIVED = ", ".join(f"'{k}'" for k in DERIVED_EVENT_KINDS)


class Match(Timestamped, Base):
    __tablename__ = "matches"
    __table_args__ = (
        CheckConstraint(check_in("status", MATCH_LIFECYCLE_STATUSES), name="status"),
        CheckConstraint(check_in("event_type", EVENT_TYPES), name="event_type"),
        CheckConstraint(
            "winner_team IS NULL OR " + check_in("winner_team", TEAMS), name="winner_team"
        ),
        CheckConstraint(
            "end_reason IS NULL OR " + check_in("end_reason", MATCH_END_REASONS), name="end_reason"
        ),
        CheckConstraint("best_of IN (1, 3, 5)", name="best_of"),
        CheckConstraint(
            "points_to_win BETWEEN 5 AND 30 AND point_cap BETWEEN points_to_win AND 30",
            name="points",
        ),
        CheckConstraint("k_factor > 0", name="k_factor"),
        # BR-06-03: one live/paused match per court of a session.
        Index(
            "uq_matches_session_court_live",
            "session_id",
            "court_label",
            unique=True,
            postgresql_where=text("status IN ('live', 'paused')"),
        ),
        Index("ix_matches_session_status", "session_id", "status"),
        Index("ix_matches_club_status", "club_id", "status"),
        # match_auto_confirm (BR-06-19)
        Index(
            "ix_matches_confirm_deadline",
            "confirm_deadline_at",
            postgresql_where=text("status = 'finished'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    session_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("sessions.id", ondelete="SET NULL")
    )
    club_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    event_type: Mapped[str] = mapped_column(String(2))
    is_ranked: Mapped[bool] = mapped_column(default=True)
    best_of: Mapped[int] = mapped_column(Integer, default=3)
    points_to_win: Mapped[int] = mapped_column(Integer, default=21)
    point_cap: Mapped[int] = mapped_column(Integer, default=30)
    court_label: Mapped[str | None] = mapped_column(String(40))
    scorer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    status: Mapped[str] = mapped_column(String(10), default="scheduled")
    winner_team: Mapped[str | None] = mapped_column(String(1))
    started_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    ended_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    k_factor: Mapped[int] = mapped_column(Integer, default=32)
    expected_a: Mapped[Decimal | None] = mapped_column(Numeric(5, 4))
    # D-06-03: the device holding the scoring lock (BR-06-14); NULL = not claimed yet.
    scorer_device_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("devices.id", ondelete="SET NULL")
    )
    end_reason: Mapped[str | None] = mapped_column(String(10))
    confirm_deadline_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    # Beyond ERD §7 (ERD §14 v1.7): author, cached last client seq, confirmation time (the
    # 7-day void window, UC-06-05 A1) and the void reason.
    created_by: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    last_seq: Mapped[int] = mapped_column(BigInteger, default=0)
    confirmed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    void_reason: Mapped[str | None] = mapped_column(String(300))


class MatchParticipant(Base):
    __tablename__ = "match_participants"
    __table_args__ = (
        CheckConstraint(check_in("team", TEAMS), name="team"),
        CheckConstraint("position IN (1, 2)", name="position"),
        Index("uq_match_participants_slot", "match_id", "team", "position", unique=True),
        Index("ix_match_participants_user", "user_id"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("matches.id", ondelete="CASCADE"), primary_key=True
    )
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"), primary_key=True)
    team: Mapped[str] = mapped_column(String(1))
    position: Mapped[int] = mapped_column(Integer)
    rating_before: Mapped[int] = mapped_column(Integer)
    rating_after: Mapped[int | None] = mapped_column(Integer)
    delta: Mapped[int | None] = mapped_column(Integer)


class MatchGame(Base):
    __tablename__ = "match_games"
    __table_args__ = (
        CheckConstraint(check_in("winner_team", TEAMS), name="winner_team"),
        CheckConstraint("score_a >= 0 AND score_b >= 0 AND score_a <> score_b", name="score"),
        CheckConstraint("game_no BETWEEN 1 AND 5", name="game_no"),
    )

    match_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("matches.id", ondelete="CASCADE"), primary_key=True
    )
    game_no: Mapped[int] = mapped_column(Integer, primary_key=True)
    score_a: Mapped[int] = mapped_column(Integer)
    score_b: Mapped[int] = mapped_column(Integer)
    winner_team: Mapped[str] = mapped_column(String(1))


class ScoreEvent(Base):
    """Append-only scoring log (BR-06-08, trigger ``score_events_append_only``).

    Client events (point / undo / serve_change / pause / resume) own their ``seq`` (I-09).
    Server-derived rows (switch_ends / game_end / match_end) repeat the ``seq`` of the client
    event that caused them and have no ``client_event_id``.
    """

    __tablename__ = "score_events"
    __table_args__ = (
        CheckConstraint(check_in("kind", SCORE_EVENT_KINDS), name="kind"),
        CheckConstraint("team IS NULL OR " + check_in("team", TEAMS), name="team"),
        CheckConstraint(
            "server_team IS NULL OR " + check_in("server_team", TEAMS), name="server_team"
        ),
        CheckConstraint(
            "server_side IS NULL OR " + check_in("server_side", SERVE_SIDES), name="server_side"
        ),
        CheckConstraint(
            f"(kind IN ({_DERIVED})) = (client_event_id IS NULL)", name="client_event_id"
        ),
        CheckConstraint("seq >= 1", name="seq"),
        # I-09
        Index(
            "uq_score_events_match_seq",
            "match_id",
            "seq",
            unique=True,
            postgresql_where=text(f"kind NOT IN ({_DERIVED})"),
        ),
        Index("uq_score_events_match_client", "match_id", "client_event_id", unique=True),
        Index("ix_score_events_match_seq", "match_id", "seq"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    match_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("matches.id", ondelete="CASCADE"))
    seq: Mapped[int] = mapped_column(BigInteger)
    game_no: Mapped[int] = mapped_column(Integer)
    kind: Mapped[str] = mapped_column(String(12))
    team: Mapped[str | None] = mapped_column(String(1))
    score_a_after: Mapped[int] = mapped_column(Integer)
    score_b_after: Mapped[int] = mapped_column(Integer)
    server_team: Mapped[str | None] = mapped_column(String(1))
    server_side: Mapped[str | None] = mapped_column(String(5))
    client_event_id: Mapped[uuid.UUID | None] = mapped_column()
    occurred_at: Mapped[datetime] = mapped_column(UTCDateTime)
    recorded_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    reverts_seq: Mapped[int | None] = mapped_column(BigInteger)
    received_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )
    device_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("devices.id", ondelete="SET NULL")
    )


class MatchConfirmation(Timestamped, Base):
    __tablename__ = "match_confirmations"
    __table_args__ = (
        CheckConstraint(check_in("team", TEAMS), name="team"),
        CheckConstraint(check_in("method", CONFIRM_METHODS), name="method"),
        CheckConstraint(check_in("decision", CONFIRM_DECISIONS), name="decision"),
    )

    # I-14: one row per team.
    match_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("matches.id", ondelete="CASCADE"), primary_key=True
    )
    team: Mapped[str] = mapped_column(String(1), primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    method: Mapped[str] = mapped_column(String(4))
    decision: Mapped[str] = mapped_column(String(8))
    note: Mapped[str | None] = mapped_column(Text)
