"""F07 booking: pricing_rules, club_court_holds, bookings (EXCLUDE I-03), venue_reviews,
venue_bookmarks; venues.status / rating_base; FK session_courts.booking_id; CANON seed
(partner venues, pricing rules from the CANON prices, imported rating distribution).

Revision ID: 0019
Revises: 0018
Create Date: 2026-12-09
"""

import json
from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0019"
down_revision: str | None = "0018"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

TAN_PHONG = "0193a000-0000-7000-8000-000000000001"
THAN_SON = "0193a000-0000-7000-8000-000000000002"
RACH_MIEU = "0193a000-0000-7000-8000-000000000003"
KY_HOA = "0193a000-0000-7000-8000-000000000004"

# Kỳ Hòa stays a non-partner venue (no booking grid, UC-07-02 A1).
PARTNERS = (TAN_PHONG, THAN_SON, RACH_MIEU)
# Imported star distribution, consistent with the CANON rating / count (F07 UC-07-06 example).
RATING_BASE = {
    TAN_PHONG: {"5": 231, "4": 62, "3": 12, "2": 5, "1": 2},  # 4,65 → 4,7 (312)
    THAN_SON: {"5": 330, "4": 160, "3": 35, "2": 10, "1": 5},  # 4,48 → 4,5 (540)
    RACH_MIEU: {"5": 195, "4": 73, "3": 14, "2": 4, "1": 2},  # 4,58 → 4,6 (288)
    KY_HOA: {"5": 105, "4": 55, "3": 20, "2": 6, "1": 4},  # 4,32 → 4,3 (190)
}
AMENITIES = {
    TAN_PHONG: [
        "Thảm PVC 4,5 mm",
        "Đèn LED chống lóa",
        "Đỗ ô tô & xe máy",
        "Căng vợt lấy liền",
        "Tắm nóng lạnh",
        "Căng tin, nước",
    ],
    THAN_SON: ["Sàn gỗ", "Đèn LED chống lóa", "Đỗ xe máy", "Căng tin, nước"],
    RACH_MIEU: ["Thảm PVC", "Máy lạnh", "Đỗ ô tô & xe máy", "Tắm nóng lạnh", "Wifi"],
    KY_HOA: ["Thảm PVC", "Đỗ xe máy", "Căng tin, nước"],
}
PHONES = {
    TAN_PHONG: "02837751234",
    THAN_SON: "02838112233",
    RACH_MIEU: "02838445566",
    KY_HOA: "02838667788",
}
# (venue, regular, peak, peak_from, peak_to): CANON prices, open 05:00–23:00 every day.
PRICING = (
    (TAN_PHONG, 90_000, 120_000, "17:00", "22:00"),
    (THAN_SON, 100_000, 140_000, "17:00", "21:00"),
    (RACH_MIEU, 110_000, 150_000, "17:00", "21:00"),
    (KY_HOA, 80_000, 110_000, "17:00", "21:00"),
)
PRICING_VALID_FROM = "2026-01-01"


def pricing_rows() -> list[tuple[str, str, str, int, bool]]:
    """(venue_id, start, end, price_per_hour, is_peak) for every CANON venue."""
    rows: list[tuple[str, str, str, int, bool]] = []
    for vid, regular, peak, a, b in PRICING:
        rows += [
            (vid, "05:00", a, regular, False),
            (vid, a, b, peak, True),
            (vid, b, "23:00", regular, False),
        ]
    return rows


def seed_statements() -> list[sa.TextClause]:
    """CANON seed shared by the migration and the test helper (tests truncate every table)."""
    out: list[sa.TextClause] = []
    for vid in RATING_BASE:
        out.append(
            sa.text(
                "UPDATE venues SET is_partner = :p, rating_base = CAST(:rb AS jsonb), "
                "amenities = CAST(:am AS text[]), phone = :ph WHERE id = CAST(:id AS uuid)"
            ).bindparams(
                id=vid,
                p=vid in PARTNERS,
                rb=json.dumps(RATING_BASE[vid]),
                am="{" + ",".join(f'"{a}"' for a in AMENITIES[vid]) + "}",
                ph=PHONES[vid],
            )
        )
    for vid, a, b, price, peak in pricing_rows():
        out.append(
            sa.text(
                "INSERT INTO pricing_rules (id, venue_id, weekday_mask, start_time, end_time, "
                "price_per_hour, is_peak, valid_from) SELECT gen_random_uuid(), CAST(:v AS uuid), "
                "127, CAST(:a AS time), CAST(:b AS time), :price, :peak, CAST(:vf AS date) "
                "WHERE EXISTS (SELECT 1 FROM venues WHERE id = CAST(:v AS uuid))"
            ).bindparams(v=vid, a=a, b=b, price=price, peak=peak, vf=PRICING_VALID_FROM)
        )
    return out


def _ts() -> list[sa.Column[object]]:
    return [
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
    ]


def upgrade() -> None:
    op.add_column(
        "venues", sa.Column("status", sa.String(length=8), server_default="active", nullable=False)
    )
    op.add_column(
        "venues",
        sa.Column(
            "rating_base",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default="{}",
            nullable=False,
        ),
    )
    op.create_check_constraint("status", "venues", "status IN ('active', 'closed')")

    op.create_table(
        "pricing_rules",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=False),
        sa.Column("weekday_mask", sa.Integer(), nullable=False),
        sa.Column("start_time", sa.Time(), nullable=False),
        sa.Column("end_time", sa.Time(), nullable=False),
        sa.Column("price_per_hour", sa.BigInteger(), nullable=False),
        sa.Column("is_peak", sa.Boolean(), nullable=False),
        sa.Column("valid_from", sa.Date(), nullable=False),
        sa.Column("valid_to", sa.Date(), nullable=True),
        *_ts(),
        sa.CheckConstraint("start_time < end_time", name=op.f("ck_pricing_rules_time_range")),
        sa.CheckConstraint(
            "weekday_mask BETWEEN 1 AND 127", name=op.f("ck_pricing_rules_weekday_mask")
        ),
        sa.CheckConstraint("price_per_hour > 0", name=op.f("ck_pricing_rules_price")),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_pricing_rules_venue_id_venues"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_pricing_rules")),
    )
    op.create_index(op.f("ix_pricing_rules_venue_id"), "pricing_rules", ["venue_id"])

    op.create_table(
        "club_court_holds",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("court_id", sa.Uuid(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=False),
        sa.Column("weekday", sa.Integer(), nullable=False),
        sa.Column("start_time", sa.Time(), nullable=False),
        sa.Column("end_time", sa.Time(), nullable=False),
        sa.Column("discount_pct", sa.Integer(), nullable=False),
        sa.Column("valid_from", sa.Date(), nullable=False),
        sa.Column("valid_to", sa.Date(), nullable=False),
        sa.Column("status", sa.String(length=8), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("generated_until", sa.Date(), nullable=True),
        *_ts(),
        sa.CheckConstraint(
            "status IN ('active', 'ended')", name=op.f("ck_club_court_holds_status")
        ),
        sa.CheckConstraint("weekday BETWEEN 1 AND 7", name=op.f("ck_club_court_holds_weekday")),
        sa.CheckConstraint("start_time < end_time", name=op.f("ck_club_court_holds_time_range")),
        sa.CheckConstraint(
            "discount_pct BETWEEN 0 AND 100", name=op.f("ck_club_court_holds_discount")
        ),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_club_court_holds_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["court_id"],
            ["courts.id"],
            name=op.f("fk_club_court_holds_court_id_courts"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_club_court_holds_venue_id_venues"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_club_court_holds_created_by_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_club_court_holds")),
    )
    op.create_index(op.f("ix_club_court_holds_club_id"), "club_court_holds", ["club_id"])
    op.create_index(op.f("ix_club_court_holds_court_id"), "club_court_holds", ["court_id"])

    op.create_table(
        "bookings",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("group_id", sa.Uuid(), nullable=False),
        sa.Column("court_id", sa.Uuid(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=False),
        sa.Column("start_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("end_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "period",
            postgresql.TSTZRANGE(),
            sa.Computed("tstzrange(start_at, end_at, '[)')", persisted=True),
            nullable=False,
        ),
        sa.Column("booked_by", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=True),
        sa.Column("session_id", sa.Uuid(), nullable=True),
        sa.Column("club_court_hold_id", sa.Uuid(), nullable=True),
        sa.Column("status", sa.String(length=10), nullable=False),
        sa.Column("price_base", sa.BigInteger(), nullable=False),
        sa.Column("discount_pct", sa.Integer(), nullable=False),
        sa.Column("discount_amount", sa.BigInteger(), nullable=False),
        sa.Column("price_total", sa.BigInteger(), nullable=False),
        sa.Column("hold_expires_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("confirmed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("cancelled_by", sa.Uuid(), nullable=True),
        *_ts(),
        sa.CheckConstraint(
            "status IN ('held', 'confirmed', 'cancelled', 'expired')",
            name=op.f("ck_bookings_status"),
        ),
        sa.CheckConstraint("start_at < end_at", name=op.f("ck_bookings_time_range")),
        sa.CheckConstraint("price_total >= 0", name=op.f("ck_bookings_price")),
        sa.ForeignKeyConstraint(
            ["court_id"],
            ["courts.id"],
            name=op.f("fk_bookings_court_id_courts"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_bookings_venue_id_venues"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["booked_by"], ["users.id"], name=op.f("fk_bookings_booked_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["cancelled_by"], ["users.id"], name=op.f("fk_bookings_cancelled_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["club_id"], ["clubs.id"], name=op.f("fk_bookings_club_id_clubs"), ondelete="SET NULL"
        ),
        sa.ForeignKeyConstraint(
            ["session_id"],
            ["sessions.id"],
            name=op.f("fk_bookings_session_id_sessions"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["club_court_hold_id"],
            ["club_court_holds.id"],
            name=op.f("fk_bookings_club_court_hold_id_club_court_holds"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_bookings")),
    )
    # I-03 / BR-07-08: no two live bookings overlap on one court (needs btree_gist, 0001).
    op.execute(
        "ALTER TABLE bookings ADD CONSTRAINT ex_bookings_court_period EXCLUDE USING gist "
        "(court_id WITH =, period WITH &&) WHERE (status IN ('held', 'confirmed'))"
    )
    op.create_index(
        "ix_bookings_held_by_user",
        "bookings",
        ["booked_by", "status"],
        postgresql_where=sa.text("status = 'held'"),
    )
    op.create_index("ix_bookings_venue_start", "bookings", ["venue_id", "start_at"])
    op.create_index("ix_bookings_booked_by_start", "bookings", ["booked_by", "start_at"])
    op.create_index(op.f("ix_bookings_group_id"), "bookings", ["group_id"])
    op.create_index(op.f("ix_bookings_club_id"), "bookings", ["club_id"])
    op.create_index(op.f("ix_bookings_session_id"), "bookings", ["session_id"])
    op.create_index(op.f("ix_bookings_club_court_hold_id"), "bookings", ["club_court_hold_id"])

    op.create_table(
        "venue_reviews",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("stars", sa.Integer(), nullable=False),
        sa.Column("body", sa.Text(), nullable=True),
        sa.Column("tags", postgresql.ARRAY(sa.Text()), server_default="{}", nullable=False),
        *_ts(),
        sa.CheckConstraint("stars BETWEEN 1 AND 5", name=op.f("ck_venue_reviews_stars")),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_venue_reviews_venue_id_venues"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_venue_reviews_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_venue_reviews")),
    )
    op.create_index(
        "uq_venue_reviews_venue_user", "venue_reviews", ["venue_id", "user_id"], unique=True
    )
    op.create_index("ix_venue_reviews_venue_created", "venue_reviews", ["venue_id", "created_at"])

    op.create_table(
        "venue_bookmarks",
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_venue_bookmarks_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_venue_bookmarks_venue_id_venues"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("user_id", "venue_id", name=op.f("pk_venue_bookmarks")),
    )

    op.create_foreign_key(
        op.f("fk_session_courts_booking_id_bookings"),
        "session_courts",
        "bookings",
        ["booking_id"],
        ["id"],
        ondelete="SET NULL",
    )
    for t in ("pricing_rules", "club_court_holds", "bookings", "venue_reviews"):
        op.execute(
            f"CREATE TRIGGER trg_{t}_updated_at BEFORE UPDATE ON {t} "
            "FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
        )
    for stmt in seed_statements():
        op.execute(stmt)


def downgrade() -> None:
    op.drop_constraint(
        op.f("fk_session_courts_booking_id_bookings"), "session_courts", type_="foreignkey"
    )
    op.drop_table("venue_bookmarks")
    op.drop_table("venue_reviews")
    op.drop_table("bookings")
    op.drop_table("club_court_holds")
    op.drop_table("pricing_rules")
    op.drop_constraint("status", "venues", type_="check")
    op.drop_column("venues", "rating_base")
    op.drop_column("venues", "status")
