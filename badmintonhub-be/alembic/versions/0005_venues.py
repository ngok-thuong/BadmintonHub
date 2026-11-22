"""venues core: venues (GIST), courts + CANON seed

Revision ID: 0005
Revises: 0004
Create Date: 2026-11-22
"""

import json
from collections.abc import Sequence

import sqlalchemy as sa
from geoalchemy2 import Geography
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0005"
down_revision: str | None = "0004"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# CANON venues (docs/design/CANON.md "Sân"). Fixed ids so seeds/tests can refer to them.
VENUES = (
    (
        "0193a000-0000-7000-8000-000000000001",
        "Sân Cầu Lông Tân Phong",
        "12 Nguyễn Thị Thập, Q7, TP.HCM",
        "hcm_q7",
        106.7192,
        10.7380,
        6,
        90000,
        120000,
        4.7,
        312,
        ["17:00", "22:00"],
    ),
    (
        "0193a000-0000-7000-8000-000000000002",
        "Sân Thần Sơn",
        "5 Trường Sơn, Tân Bình, TP.HCM",
        "hcm_tan_binh",
        106.6650,
        10.8090,
        8,
        100000,
        140000,
        4.5,
        540,
        ["17:00", "21:00"],
    ),
    (
        "0193a000-0000-7000-8000-000000000003",
        "Nhà thi đấu Rạch Miễu",
        "1 Hoa Phượng, Phú Nhuận, TP.HCM",
        "hcm_phu_nhuan",
        106.6880,
        10.7990,
        10,
        110000,
        150000,
        4.6,
        288,
        ["17:00", "21:00"],
    ),
    (
        "0193a000-0000-7000-8000-000000000004",
        "Sân Kỳ Hòa",
        "824 Sư Vạn Hạnh, Q10, TP.HCM",
        "hcm_q10",
        106.6670,
        10.7740,
        5,
        80000,
        110000,
        4.3,
        190,
        ["17:00", "21:00"],
    ),
)


def upgrade() -> None:
    op.create_table(
        "venues",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("name", sa.String(length=120), nullable=False),
        sa.Column("address", sa.String(length=200), nullable=False),
        sa.Column("district_code", sa.String(length=32), nullable=True),
        sa.Column(
            "location",
            Geography(
                geometry_type="POINT",
                srid=4326,
                dimension=2,
                spatial_index=False,
                from_text="ST_GeogFromText",
                name="geography",
                nullable=False,
            ),
            nullable=False,
        ),
        sa.Column("open_hours", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column("amenities", postgresql.ARRAY(sa.Text()), server_default="{}", nullable=False),
        sa.Column("phone", sa.String(length=20), nullable=True),
        sa.Column("rating_avg", sa.Numeric(precision=2, scale=1), nullable=True),
        sa.Column("review_count", sa.Integer(), nullable=False),
        sa.Column("is_partner", sa.Boolean(), nullable=False),
        sa.Column("price_regular", sa.Integer(), nullable=True),
        sa.Column("price_peak", sa.Integer(), nullable=True),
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
        sa.PrimaryKeyConstraint("id", name=op.f("pk_venues")),
    )
    op.create_index(
        "ix_venues_location", "venues", ["location"], unique=False, postgresql_using="gist"
    )
    op.create_table(
        "courts",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=False),
        sa.Column("name", sa.String(length=40), nullable=False),
        sa.Column("surface", sa.String(length=8), nullable=False),
        sa.Column("active", sa.Boolean(), nullable=False),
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
        sa.CheckConstraint("surface IN ('pvc', 'wood', 'other')", name=op.f("ck_courts_surface")),
        sa.ForeignKeyConstraint(
            ["venue_id"], ["venues.id"], name=op.f("fk_courts_venue_id_venues"), ondelete="CASCADE"
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_courts")),
    )
    op.create_index(op.f("ix_courts_venue_id"), "courts", ["venue_id"], unique=False)
    op.execute(
        "CREATE TRIGGER trg_venues_updated_at BEFORE UPDATE ON venues FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_courts_updated_at BEFORE UPDATE ON courts FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )

    for (
        vid,
        name,
        addr,
        district,
        lon,
        lat,
        courts,
        regular,
        peak,
        rating,
        reviews,
        peak_hours,
    ) in VENUES:
        op.execute(
            sa.text(
                "INSERT INTO venues (id, name, address, district_code, location, open_hours, "
                "rating_avg, review_count, price_regular, price_peak, is_partner) VALUES "
                "(CAST(:id AS uuid), :name, :addr, :district, ST_SetSRID(ST_MakePoint(:lon, :lat), 4326)::geography, "
                "CAST(:hours AS jsonb), :rating, :reviews, :regular, :peak, false)"
            ).bindparams(
                id=vid,
                name=name,
                addr=addr,
                district=district,
                lon=lon,
                lat=lat,
                hours=json.dumps({"daily": ["05:00", "23:00"], "peak": peak_hours}),
                rating=rating,
                reviews=reviews,
                regular=regular,
                peak=peak,
            )
        )
        op.execute(
            "INSERT INTO courts (id, venue_id, name, surface, active) "
            f"SELECT gen_random_uuid(), '{vid}', 'Sân ' || n, 'pvc', true "
            f"FROM generate_series(1, {courts}) n"
        )


def downgrade() -> None:
    op.drop_index(op.f("ix_courts_venue_id"), table_name="courts")
    op.drop_table("courts")
    op.drop_index("ix_venues_location", table_name="venues", postgresql_using="gist")
    op.drop_table("venues")
