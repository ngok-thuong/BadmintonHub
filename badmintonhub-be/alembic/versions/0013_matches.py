"""matches (ERD §7, F06): matches, match_participants, match_games, score_events (I-09,
append-only), match_confirmations (I-14); FK rating_events.match_id + one Elo row per player
per match (UC-06-06 E1)

Revision ID: 0013
Revises: 0012
Create Date: 2026-11-23
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0013"
down_revision: str | None = "0012"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

APPEND_ONLY = """
CREATE FUNCTION score_events_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE'
       AND (to_jsonb(NEW) - 'device_id' - 'recorded_by')
           = (to_jsonb(OLD) - 'device_id' - 'recorded_by') THEN
        RETURN NEW;
    END IF;
    RAISE EXCEPTION 'SCORE_EVENTS_APPEND_ONLY: score_events is append-only, send an undo'
        USING ERRCODE = 'insufficient_privilege';
END $$;
"""


def upgrade() -> None:
    op.create_table(
        "matches",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("session_id", sa.Uuid(), nullable=True),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("event_type", sa.String(length=2), nullable=False),
        sa.Column("is_ranked", sa.Boolean(), nullable=False),
        sa.Column("best_of", sa.Integer(), nullable=False),
        sa.Column("points_to_win", sa.Integer(), nullable=False),
        sa.Column("point_cap", sa.Integer(), nullable=False),
        sa.Column("court_label", sa.String(length=40), nullable=True),
        sa.Column("scorer_id", sa.Uuid(), nullable=False),
        sa.Column("status", sa.String(length=10), nullable=False),
        sa.Column("winner_team", sa.String(length=1), nullable=True),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("ended_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("k_factor", sa.Integer(), nullable=False),
        sa.Column("expected_a", sa.Numeric(precision=5, scale=4), nullable=True),
        sa.Column("scorer_device_id", sa.Uuid(), nullable=True),
        sa.Column("end_reason", sa.String(length=10), nullable=True),
        sa.Column("confirm_deadline_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("last_seq", sa.BigInteger(), nullable=False),
        sa.Column("confirmed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("void_reason", sa.String(length=300), nullable=True),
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
            "end_reason IS NULL OR end_reason IN ('completed', 'retired', 'walkover', 'cancelled')",
            name=op.f("ck_matches_end_reason"),
        ),
        sa.CheckConstraint(
            "event_type IN ('MS', 'WS', 'MD', 'WD', 'XD')", name=op.f("ck_matches_event_type")
        ),
        sa.CheckConstraint(
            "status IN ('scheduled', 'live', 'paused', 'finished', 'confirmed', 'disputed', 'void')",
            name=op.f("ck_matches_status"),
        ),
        sa.CheckConstraint(
            "winner_team IS NULL OR winner_team IN ('A', 'B')", name=op.f("ck_matches_winner_team")
        ),
        sa.CheckConstraint("best_of IN (1, 3, 5)", name=op.f("ck_matches_best_of")),
        sa.CheckConstraint("k_factor > 0", name=op.f("ck_matches_k_factor")),
        sa.CheckConstraint(
            "points_to_win BETWEEN 5 AND 30 AND point_cap BETWEEN points_to_win AND 30",
            name=op.f("ck_matches_points"),
        ),
        sa.ForeignKeyConstraint(
            ["club_id"], ["clubs.id"], name=op.f("fk_matches_club_id_clubs"), ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_matches_created_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["scorer_device_id"],
            ["devices.id"],
            name=op.f("fk_matches_scorer_device_id_devices"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["scorer_id"], ["users.id"], name=op.f("fk_matches_scorer_id_users")
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_matches_session_id_sessions"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_matches")),
    )
    op.create_index("ix_matches_club_status", "matches", ["club_id", "status"], unique=False)
    op.create_index(
        "ix_matches_confirm_deadline",
        "matches",
        ["confirm_deadline_at"],
        unique=False,
        postgresql_where=sa.text("status = 'finished'"),
    )
    op.create_index("ix_matches_session_status", "matches", ["session_id", "status"], unique=False)
    op.create_index(
        "uq_matches_session_court_live",
        "matches",
        ["session_id", "court_label"],
        unique=True,
        postgresql_where=sa.text("status IN ('live', 'paused')"),
    )
    op.create_table(
        "match_confirmations",
        sa.Column("match_id", sa.Uuid(), nullable=False),
        sa.Column("team", sa.String(length=1), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("method", sa.String(length=4), nullable=False),
        sa.Column("decision", sa.String(length=8), nullable=False),
        sa.Column("note", sa.Text(), nullable=True),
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
            "decision IN ('confirm', 'dispute')", name=op.f("ck_match_confirmations_decision")
        ),
        sa.CheckConstraint("method IN ('tap', 'qr')", name=op.f("ck_match_confirmations_method")),
        sa.CheckConstraint("team IN ('A', 'B')", name=op.f("ck_match_confirmations_team")),
        sa.ForeignKeyConstraint(
            ["match_id"],
            ["matches.id"],
            name=op.f("fk_match_confirmations_match_id_matches"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name=op.f("fk_match_confirmations_user_id_users")
        ),
        sa.PrimaryKeyConstraint("match_id", "team", name=op.f("pk_match_confirmations")),
    )
    op.create_table(
        "match_games",
        sa.Column("match_id", sa.Uuid(), nullable=False),
        sa.Column("game_no", sa.Integer(), nullable=False),
        sa.Column("score_a", sa.Integer(), nullable=False),
        sa.Column("score_b", sa.Integer(), nullable=False),
        sa.Column("winner_team", sa.String(length=1), nullable=False),
        sa.CheckConstraint("winner_team IN ('A', 'B')", name=op.f("ck_match_games_winner_team")),
        sa.CheckConstraint("game_no BETWEEN 1 AND 5", name=op.f("ck_match_games_game_no")),
        sa.CheckConstraint(
            "score_a >= 0 AND score_b >= 0 AND score_a <> score_b",
            name=op.f("ck_match_games_score"),
        ),
        sa.ForeignKeyConstraint(
            ["match_id"],
            ["matches.id"],
            name=op.f("fk_match_games_match_id_matches"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("match_id", "game_no", name=op.f("pk_match_games")),
    )
    op.create_table(
        "match_participants",
        sa.Column("match_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("team", sa.String(length=1), nullable=False),
        sa.Column("position", sa.Integer(), nullable=False),
        sa.Column("rating_before", sa.Integer(), nullable=False),
        sa.Column("rating_after", sa.Integer(), nullable=True),
        sa.Column("delta", sa.Integer(), nullable=True),
        sa.CheckConstraint("team IN ('A', 'B')", name=op.f("ck_match_participants_team")),
        sa.CheckConstraint("position IN (1, 2)", name=op.f("ck_match_participants_position")),
        sa.ForeignKeyConstraint(
            ["match_id"],
            ["matches.id"],
            name=op.f("fk_match_participants_match_id_matches"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"], ["users.id"], name=op.f("fk_match_participants_user_id_users")
        ),
        sa.PrimaryKeyConstraint("match_id", "user_id", name=op.f("pk_match_participants")),
    )
    op.create_index("ix_match_participants_user", "match_participants", ["user_id"], unique=False)
    op.create_index(
        "uq_match_participants_slot",
        "match_participants",
        ["match_id", "team", "position"],
        unique=True,
    )
    op.create_table(
        "score_events",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("match_id", sa.Uuid(), nullable=False),
        sa.Column("seq", sa.BigInteger(), nullable=False),
        sa.Column("game_no", sa.Integer(), nullable=False),
        sa.Column("kind", sa.String(length=12), nullable=False),
        sa.Column("team", sa.String(length=1), nullable=True),
        sa.Column("score_a_after", sa.Integer(), nullable=False),
        sa.Column("score_b_after", sa.Integer(), nullable=False),
        sa.Column("server_team", sa.String(length=1), nullable=True),
        sa.Column("server_side", sa.String(length=5), nullable=True),
        sa.Column("client_event_id", sa.Uuid(), nullable=True),
        sa.Column("occurred_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("recorded_by", sa.Uuid(), nullable=True),
        sa.Column("reverts_seq", sa.BigInteger(), nullable=True),
        sa.Column(
            "received_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column("device_id", sa.Uuid(), nullable=True),
        sa.CheckConstraint(
            "(kind IN ('switch_ends', 'game_end', 'match_end')) = (client_event_id IS NULL)",
            name=op.f("ck_score_events_client_event_id"),
        ),
        sa.CheckConstraint(
            "kind IN ('point', 'undo', 'serve_change', 'pause', 'resume', 'switch_ends', 'game_end', 'match_end')",
            name=op.f("ck_score_events_kind"),
        ),
        sa.CheckConstraint(
            "server_side IS NULL OR server_side IN ('left', 'right')",
            name=op.f("ck_score_events_server_side"),
        ),
        sa.CheckConstraint(
            "server_team IS NULL OR server_team IN ('A', 'B')",
            name=op.f("ck_score_events_server_team"),
        ),
        sa.CheckConstraint("team IS NULL OR team IN ('A', 'B')", name=op.f("ck_score_events_team")),
        sa.CheckConstraint("seq >= 1", name=op.f("ck_score_events_seq")),
        sa.ForeignKeyConstraint(
            ["device_id"],
            ["devices.id"],
            name=op.f("fk_score_events_device_id_devices"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["match_id"],
            ["matches.id"],
            name=op.f("fk_score_events_match_id_matches"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["recorded_by"], ["users.id"], name=op.f("fk_score_events_recorded_by_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_score_events")),
    )
    op.create_index("ix_score_events_match_seq", "score_events", ["match_id", "seq"], unique=False)
    op.create_index(
        "uq_score_events_match_client", "score_events", ["match_id", "client_event_id"], unique=True
    )
    op.create_index(
        "uq_score_events_match_seq",
        "score_events",
        ["match_id", "seq"],
        unique=True,
        postgresql_where=sa.text("kind NOT IN ('switch_ends', 'game_end', 'match_end')"),
    )
    op.add_column(
        "rating_events",
        sa.Column("provisional_used", sa.Boolean(), server_default="false", nullable=False),
    )
    op.create_index(
        "uq_rating_events_match_user",
        "rating_events",
        ["match_id", "user_id", "reason"],
        unique=True,
        postgresql_where=sa.text("reason IN ('match', 'match_void')"),
    )
    op.create_foreign_key(
        op.f("fk_rating_events_match_id_matches"), "rating_events", "matches", ["match_id"], ["id"]
    )
    for t in ("matches", "match_confirmations"):
        op.execute(
            f"CREATE TRIGGER trg_{t}_updated_at BEFORE UPDATE ON {t} "
            "FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
        )
    # BR-06-08: the scoring log is append-only (undo is a new event). Only the FK clean-up
    # columns (device_id / recorded_by set to NULL) may change.
    op.execute(APPEND_ONLY)
    op.execute(
        "CREATE TRIGGER trg_score_events_append_only BEFORE UPDATE OR DELETE ON score_events "
        "FOR EACH ROW EXECUTE FUNCTION score_events_append_only()"
    )


def downgrade() -> None:
    op.execute("DROP TRIGGER IF EXISTS trg_score_events_append_only ON score_events")
    op.execute("DROP FUNCTION IF EXISTS score_events_append_only()")
    for t in ("matches", "match_confirmations"):
        op.execute(f"DROP TRIGGER IF EXISTS trg_{t}_updated_at ON {t}")
    op.drop_constraint(
        op.f("fk_rating_events_match_id_matches"), "rating_events", type_="foreignkey"
    )
    op.drop_column("rating_events", "provisional_used")
    op.drop_index(
        "uq_rating_events_match_user",
        table_name="rating_events",
        postgresql_where=sa.text("reason IN ('match', 'match_void')"),
    )
    op.drop_index(
        "uq_score_events_match_seq",
        table_name="score_events",
        postgresql_where=sa.text("kind NOT IN ('switch_ends', 'game_end', 'match_end')"),
    )
    op.drop_index("uq_score_events_match_client", table_name="score_events")
    op.drop_index("ix_score_events_match_seq", table_name="score_events")
    op.drop_table("score_events")
    op.drop_index("uq_match_participants_slot", table_name="match_participants")
    op.drop_index("ix_match_participants_user", table_name="match_participants")
    op.drop_table("match_participants")
    op.drop_table("match_games")
    op.drop_table("match_confirmations")
    op.drop_index(
        "uq_matches_session_court_live",
        table_name="matches",
        postgresql_where=sa.text("status IN ('live', 'paused')"),
    )
    op.drop_index("ix_matches_session_status", table_name="matches")
    op.drop_index(
        "ix_matches_confirm_deadline",
        table_name="matches",
        postgresql_where=sa.text("status = 'finished'"),
    )
    op.drop_index("ix_matches_club_status", table_name="matches")
    op.drop_table("matches")
