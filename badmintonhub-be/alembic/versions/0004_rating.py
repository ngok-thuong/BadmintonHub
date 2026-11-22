"""rating: seasons, tier_definitions (+ seed), player_ratings, rating_events

Revision ID: 0004
Revises: 0003
Create Date: 2026-11-22
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0004"
down_revision: str | None = "0003"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# Frozen copy of BR-02-06 (do not import app code from migrations).
TIERS = (
    ("bronze", "Đồng", 0, 1099),
    ("silver_3", "Bạc III", 1100, 1166),
    ("silver_2", "Bạc II", 1167, 1233),
    ("silver_1", "Bạc I", 1234, 1299),
    ("gold_3", "Vàng III", 1300, 1366),
    ("gold_2", "Vàng II", 1367, 1433),
    ("gold_1", "Vàng I", 1434, 1499),
    ("platinum_3", "Bạch Kim III", 1500, 1566),
    ("platinum_2", "Bạch Kim II", 1567, 1633),
    ("platinum_1", "Bạch Kim I", 1634, 1699),
    ("diamond", "Kim Cương", 1700, None),
)


def upgrade() -> None:
    op.create_table(
        "seasons",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("name", sa.String(length=50), nullable=False),
        sa.Column("starts_on", sa.Date(), nullable=False),
        sa.Column("ends_on", sa.Date(), nullable=False),
        sa.Column("is_current", sa.Boolean(), nullable=False),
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
        sa.PrimaryKeyConstraint("id", name=op.f("pk_seasons")),
    )
    op.create_index(
        "uq_seasons_is_current",
        "seasons",
        ["is_current"],
        unique=True,
        postgresql_where=sa.text("is_current"),
    )
    op.create_table(
        "tier_definitions",
        sa.Column("code", sa.String(length=32), nullable=False),
        sa.Column("name", sa.String(length=50), nullable=False),
        sa.Column("min_rating", sa.Integer(), nullable=False),
        sa.Column("max_rating", sa.Integer(), nullable=True),
        sa.Column("sort_order", sa.Integer(), nullable=False),
        sa.PrimaryKeyConstraint("code", name=op.f("pk_tier_definitions")),
    )
    op.create_table(
        "player_ratings",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("season_id", sa.Uuid(), nullable=False),
        sa.Column("rating", sa.Integer(), nullable=False),
        sa.Column("peak_rating", sa.Integer(), nullable=False),
        sa.Column("games_played", sa.Integer(), nullable=False),
        sa.Column("wins", sa.Integer(), nullable=False),
        sa.Column("provisional_left", sa.Integer(), nullable=False),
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
            ["season_id"],
            ["seasons.id"],
            name=op.f("fk_player_ratings_season_id_seasons"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_player_ratings_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_player_ratings")),
    )
    op.create_index(
        "uq_player_ratings_user_season", "player_ratings", ["user_id", "season_id"], unique=True
    )
    op.create_table(
        "rating_events",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("match_id", sa.Uuid(), nullable=True),
        sa.Column("season_id", sa.Uuid(), nullable=False),
        sa.Column("rating_before", sa.Integer(), nullable=False),
        sa.Column("rating_after", sa.Integer(), nullable=False),
        sa.Column("delta", sa.Integer(), nullable=False),
        sa.Column("reason", sa.String(length=16), nullable=False),
        sa.Column("adjusted_by", sa.Uuid(), nullable=True),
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
            "reason IN ('match', 'match_void', 'manual_adjust', 'season_reset', 'self_assessed')",
            name=op.f("ck_rating_events_reason"),
        ),
        sa.ForeignKeyConstraint(
            ["adjusted_by"], ["users.id"], name=op.f("fk_rating_events_adjusted_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["season_id"],
            ["seasons.id"],
            name=op.f("fk_rating_events_season_id_seasons"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_rating_events_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_rating_events")),
    )
    op.create_index(
        "ix_rating_events_user_created",
        "rating_events",
        ["user_id", sa.literal_column("created_at DESC")],
        unique=False,
    )
    op.execute(
        "CREATE TRIGGER trg_seasons_updated_at BEFORE UPDATE ON seasons FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_player_ratings_updated_at BEFORE UPDATE ON player_ratings FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_rating_events_updated_at BEFORE UPDATE ON rating_events FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )

    tiers = sa.table(
        "tier_definitions",
        sa.column("code", sa.String),
        sa.column("name", sa.String),
        sa.column("min_rating", sa.Integer),
        sa.column("max_rating", sa.Integer),
        sa.column("sort_order", sa.Integer),
    )
    op.bulk_insert(
        tiers,
        [
            {"code": c, "name": n, "min_rating": lo, "max_rating": hi, "sort_order": i}
            for i, (c, n, lo, hi) in enumerate(TIERS)
        ],
    )
    # BR-02-04: calendar-year season, exactly one current (I-18).
    op.execute(
        "INSERT INTO seasons (id, name, starts_on, ends_on, is_current) "
        "VALUES (gen_random_uuid(), 'Mùa 2026', '2026-01-01', '2026-12-31', true)"
    )


def downgrade() -> None:
    op.drop_index("ix_rating_events_user_created", table_name="rating_events")
    op.drop_table("rating_events")
    op.drop_index("uq_player_ratings_user_season", table_name="player_ratings")
    op.drop_table("player_ratings")
    op.drop_table("tier_definitions")
    op.drop_index(
        "uq_seasons_is_current", table_name="seasons", postgresql_where=sa.text("is_current")
    )
    op.drop_table("seasons")
