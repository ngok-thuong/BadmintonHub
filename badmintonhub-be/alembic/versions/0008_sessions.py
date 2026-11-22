"""sessions: session_series, sessions, session_courts, session_registrations (I-04), session_expenses

Revision ID: 0008
Revises: 0007
Create Date: 2026-11-22
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0008"
down_revision: str | None = "0007"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "session_series",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("rrule", sa.String(length=200), nullable=False),
        sa.Column("template", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("until", sa.Date(), nullable=True),
        sa.Column("exdates", postgresql.ARRAY(sa.Date()), server_default="{}", nullable=False),
        sa.Column("materialized_until", sa.Date(), nullable=True),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_session_series_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_session_series_created_by_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_session_series")),
    )
    op.create_index(op.f("ix_session_series_club_id"), "session_series", ["club_id"], unique=False)
    op.create_table(
        "sessions",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=True),
        sa.Column("series_id", sa.Uuid(), nullable=True),
        sa.Column("occurrence_date", sa.Date(), nullable=True),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("title", sa.String(length=80), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=True),
        sa.Column("start_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("end_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("capacity", sa.Integer(), nullable=False),
        sa.Column("audience", sa.String(length=20), nullable=False),
        sa.Column("elo_min", sa.Integer(), nullable=True),
        sa.Column("elo_max", sa.Integer(), nullable=True),
        sa.Column("allow_waitlist", sa.Boolean(), nullable=False),
        sa.Column("waitlist_max", sa.Integer(), nullable=False),
        sa.Column("guests_need_approval", sa.Boolean(), nullable=False),
        sa.Column("shuttle_type", sa.String(length=40), nullable=True),
        sa.Column("fund_subsidy", sa.BigInteger(), nullable=False),
        sa.Column("cost_split", sa.String(length=20), nullable=False),
        sa.Column("fixed_fee", sa.BigInteger(), nullable=True),
        sa.Column("registration_closes_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("status", sa.String(length=12), nullable=False),
        sa.Column("cancel_reason", sa.String(length=300), nullable=True),
        sa.Column("cancel_free_hours", sa.Integer(), nullable=True),
        sa.Column("ranked_default", sa.Boolean(), nullable=False),
        sa.Column("event_types", postgresql.ARRAY(sa.Text()), server_default="{}", nullable=False),
        sa.Column("notes", sa.String(length=500), nullable=True),
        sa.Column("expenses_confirmed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("settled_by", sa.Uuid(), nullable=True),
        sa.Column("settled_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "audience IN ('club_members', 'members_and_guests', 'public')",
            name=op.f("ck_sessions_audience"),
        ),
        sa.CheckConstraint(
            "cost_split IN ('equal_checked_in', 'equal_registered', 'fixed')",
            name=op.f("ck_sessions_cost_split"),
        ),
        sa.CheckConstraint(
            "status IN ('draft', 'open', 'full', 'closed', 'ongoing', 'finished', 'settled', 'cancelled')",
            name=op.f("ck_sessions_status"),
        ),
        sa.CheckConstraint("capacity BETWEEN 2 AND 24", name=op.f("ck_sessions_capacity")),
        sa.CheckConstraint(
            "elo_min IS NULL OR elo_max IS NULL OR elo_min <= elo_max",
            name=op.f("ck_sessions_elo_range"),
        ),
        sa.CheckConstraint("start_at < end_at", name=op.f("ck_sessions_time_range")),
        sa.ForeignKeyConstraint(
            ["club_id"], ["clubs.id"], name=op.f("fk_sessions_club_id_clubs"), ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_sessions_created_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["series_id"],
            ["session_series.id"],
            name=op.f("fk_sessions_series_id_session_series"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["settled_by"], ["users.id"], name=op.f("fk_sessions_settled_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_sessions_venue_id_venues"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_sessions")),
    )
    op.create_index("ix_sessions_club_start", "sessions", ["club_id", "start_at"], unique=False)
    op.create_index(
        "ix_sessions_open_games",
        "sessions",
        ["start_at"],
        unique=False,
        postgresql_where=sa.text("audience <> 'club_members' AND status IN ('open', 'full')"),
    )
    op.create_index(
        "uq_sessions_series_day", "sessions", ["series_id", "occurrence_date"], unique=True
    )
    op.create_table(
        "session_courts",
        sa.Column("session_id", sa.Uuid(), nullable=False),
        sa.Column("court_id", sa.Uuid(), nullable=False),
        sa.Column("booking_id", sa.Uuid(), nullable=True),
        sa.ForeignKeyConstraint(
            ["court_id"],
            ["courts.id"],
            name=op.f("fk_session_courts_court_id_courts"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_session_courts_session_id_sessions"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("session_id", "court_id", name=op.f("pk_session_courts")),
    )
    op.create_table(
        "session_registrations",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("session_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=True),
        sa.Column("guest_name", sa.String(length=50), nullable=True),
        sa.Column("status", sa.String(length=16), nullable=False),
        sa.Column("slot_no", sa.Integer(), nullable=True),
        sa.Column("waitlist_pos", sa.Integer(), nullable=True),
        sa.Column("source", sa.String(length=8), nullable=False),
        sa.Column("invite_id", sa.Uuid(), nullable=True),
        sa.Column("is_guest", sa.Boolean(), nullable=False),
        sa.Column("checked_in_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("check_in_method", sa.String(length=8), nullable=True),
        sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("cancel_fee_waived", sa.Boolean(), nullable=False),
        sa.Column("cancelled_by", sa.Uuid(), nullable=True),
        sa.Column("cancel_reason", sa.String(length=300), nullable=True),
        sa.Column("decided_by", sa.Uuid(), nullable=True),
        sa.Column("promoted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "check_in_method IS NULL OR check_in_method IN ('qr', 'geo', 'manual')",
            name=op.f("ck_session_registrations_check_in_method"),
        ),
        sa.CheckConstraint(
            "source IN ('manual', 'invite', 'search', 'admin')",
            name=op.f("ck_session_registrations_source"),
        ),
        sa.CheckConstraint(
            "status IN ('pending_approval', 'registered', 'waitlisted', 'checked_in', 'no_show', 'cancelled')",
            name=op.f("ck_session_registrations_status"),
        ),
        sa.CheckConstraint(
            "user_id IS NOT NULL OR guest_name IS NOT NULL",
            name=op.f("ck_session_registrations_who"),
        ),
        sa.ForeignKeyConstraint(
            ["cancelled_by"], ["users.id"], name=op.f("fk_session_registrations_cancelled_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["decided_by"], ["users.id"], name=op.f("fk_session_registrations_decided_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_session_registrations_session_id_sessions"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_session_registrations_user_id_users"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_session_registrations")),
    )
    op.create_index(
        "ix_registrations_session_status",
        "session_registrations",
        ["session_id", "status"],
        unique=False,
    )
    op.create_index(
        "ix_registrations_user_status",
        "session_registrations",
        ["user_id", "status", "session_id"],
        unique=False,
    )
    op.create_index(
        "uq_registrations_slot",
        "session_registrations",
        ["session_id", "slot_no"],
        unique=True,
        postgresql_where=sa.text("status IN ('registered', 'checked_in')"),
    )
    op.create_index(
        "uq_registrations_user",
        "session_registrations",
        ["session_id", "user_id"],
        unique=True,
        postgresql_where=sa.text("status <> 'cancelled' AND user_id IS NOT NULL"),
    )
    op.create_table(
        "session_expenses",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("session_id", sa.Uuid(), nullable=False),
        sa.Column("category", sa.String(length=8), nullable=False),
        sa.Column("label", sa.String(length=80), nullable=False),
        sa.Column("amount", sa.BigInteger(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "category IN ('court', 'shuttle', 'water', 'other')",
            name=op.f("ck_session_expenses_category"),
        ),
        sa.CheckConstraint("amount >= 0", name=op.f("ck_session_expenses_amount")),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_session_expenses_session_id_sessions"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_session_expenses")),
    )
    op.create_index(
        op.f("ix_session_expenses_session_id"), "session_expenses", ["session_id"], unique=False
    )
    op.execute(
        "CREATE TRIGGER trg_session_series_updated_at BEFORE UPDATE ON session_series FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_sessions_updated_at BEFORE UPDATE ON sessions FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_session_registrations_updated_at BEFORE UPDATE ON session_registrations FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_session_expenses_updated_at BEFORE UPDATE ON session_expenses FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )


def downgrade() -> None:
    op.drop_index(op.f("ix_session_expenses_session_id"), table_name="session_expenses")
    op.drop_table("session_expenses")
    op.drop_index(
        "uq_registrations_user",
        table_name="session_registrations",
        postgresql_where=sa.text("status <> 'cancelled' AND user_id IS NOT NULL"),
    )
    op.drop_index(
        "uq_registrations_slot",
        table_name="session_registrations",
        postgresql_where=sa.text("status IN ('registered', 'checked_in')"),
    )
    op.drop_index("ix_registrations_user_status", table_name="session_registrations")
    op.drop_index("ix_registrations_session_status", table_name="session_registrations")
    op.drop_table("session_registrations")
    op.drop_table("session_courts")
    op.drop_index("uq_sessions_series_day", table_name="sessions")
    op.drop_index(
        "ix_sessions_open_games",
        table_name="sessions",
        postgresql_where=sa.text("audience <> 'club_members' AND status IN ('open', 'full')"),
    )
    op.drop_index("ix_sessions_club_start", table_name="sessions")
    op.drop_table("sessions")
    op.drop_index(op.f("ix_session_series_club_id"), table_name="session_series")
    op.drop_table("session_series")
