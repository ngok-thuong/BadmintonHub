"""clubs: clubs, club_members, club_schedules, club_finance_policies, club_join_requests, club_invitations

Revision ID: 0006
Revises: 0005
Create Date: 2026-11-22
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0006"
down_revision: str | None = "0005"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "clubs",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("name", sa.String(length=40), nullable=False),
        sa.Column("slug", sa.String(length=64), nullable=False),
        sa.Column("monogram", sa.String(length=3), nullable=False),
        sa.Column("color", sa.String(length=9), nullable=True),
        sa.Column("description", sa.String(length=160), nullable=True),
        sa.Column("area_code", sa.String(length=32), nullable=True),
        sa.Column("home_venue_id", sa.Uuid(), nullable=True),
        sa.Column("join_mode", sa.String(length=16), nullable=False),
        sa.Column(
            "join_questions",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default="[]",
            nullable=False,
        ),
        sa.Column("listed", sa.Boolean(), nullable=False),
        sa.Column("monthly_dues", sa.BigInteger(), nullable=False),
        sa.Column("elo_min", sa.Integer(), nullable=True),
        sa.Column("elo_max", sa.Integer(), nullable=True),
        sa.Column("plan", sa.String(length=8), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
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
            "join_mode <> 'invite_only' OR NOT listed", name=op.f("ck_clubs_invite_only_unlisted")
        ),
        sa.CheckConstraint(
            "join_mode IN ('open', 'approval', 'invite_only')", name=op.f("ck_clubs_join_mode")
        ),
        sa.CheckConstraint("plan IN ('free', 'pro')", name=op.f("ck_clubs_plan")),
        sa.CheckConstraint(
            "elo_min IS NULL OR elo_max IS NULL OR elo_min <= elo_max",
            name=op.f("ck_clubs_elo_range"),
        ),
        sa.ForeignKeyConstraint(
            ["created_by"], ["users.id"], name=op.f("fk_clubs_created_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["home_venue_id"],
            ["venues.id"],
            name=op.f("fk_clubs_home_venue_id_venues"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_clubs")),
        sa.UniqueConstraint("slug", name=op.f("uq_clubs_slug")),
    )
    op.create_table(
        "club_members",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("status", sa.String(length=8), nullable=False),
        sa.Column("is_primary", sa.Boolean(), nullable=False),
        sa.Column("standing", sa.String(length=12), nullable=False),
        sa.Column("joined_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("left_at", sa.DateTime(timezone=True), nullable=True),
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
            "standing IN ('good', 'restricted')", name=op.f("ck_club_members_standing")
        ),
        sa.CheckConstraint(
            "status IN ('active', 'left', 'removed', 'banned')", name=op.f("ck_club_members_status")
        ),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_club_members_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_club_members_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_club_members")),
    )
    op.create_index(op.f("ix_club_members_club_id"), "club_members", ["club_id"], unique=False)
    op.create_index(op.f("ix_club_members_user_id"), "club_members", ["user_id"], unique=False)
    op.create_index(
        "uq_club_members_club_user", "club_members", ["club_id", "user_id"], unique=True
    )
    op.create_index(
        "uq_club_members_primary",
        "club_members",
        ["user_id"],
        unique=True,
        postgresql_where=sa.text("is_primary AND status = 'active'"),
    )
    op.create_table(
        "club_schedules",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("weekday", sa.SmallInteger(), nullable=False),
        sa.Column("start_time", sa.Time(), nullable=False),
        sa.Column("end_time", sa.Time(), nullable=False),
        sa.Column("venue_id", sa.Uuid(), nullable=True),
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
        sa.CheckConstraint("start_time < end_time", name=op.f("ck_club_schedules_time_range")),
        sa.CheckConstraint("weekday BETWEEN 1 AND 7", name=op.f("ck_club_schedules_weekday")),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_club_schedules_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["venue_id"],
            ["venues.id"],
            name=op.f("fk_club_schedules_venue_id_venues"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_club_schedules")),
    )
    op.create_index(op.f("ix_club_schedules_club_id"), "club_schedules", ["club_id"], unique=False)
    op.create_table(
        "club_finance_policies",
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("dual_approval_threshold", sa.BigInteger(), nullable=False),
        sa.Column("creator_cannot_approve", sa.Boolean(), nullable=False),
        sa.Column("dues_day_of_month", sa.SmallInteger(), nullable=False),
        sa.Column("restrict_after_months_overdue", sa.SmallInteger(), nullable=False),
        sa.Column("restrict_debt_over", sa.BigInteger(), nullable=False),
        sa.Column("grace_days", sa.SmallInteger(), nullable=False),
        sa.Column("cancel_free_hours", sa.SmallInteger(), nullable=False),
        sa.Column("dues_due_day", sa.SmallInteger(), nullable=False),
        sa.Column("require_receipt_above", sa.BigInteger(), nullable=True),
        sa.Column("expense_pending_ttl_days", sa.SmallInteger(), nullable=False),
        sa.Column("feed_blocked_when_restricted", sa.Boolean(), nullable=False),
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
            name=op.f("fk_club_finance_policies_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("club_id", name=op.f("pk_club_finance_policies")),
    )
    op.create_table(
        "club_join_requests",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("invite_id", sa.Uuid(), nullable=True),
        sa.Column("message", sa.String(length=300), nullable=True),
        sa.Column(
            "answers", postgresql.JSONB(astext_type=sa.Text()), server_default="[]", nullable=False
        ),
        sa.Column("status", sa.String(length=12), nullable=False),
        sa.Column("decided_by", sa.Uuid(), nullable=True),
        sa.Column("decided_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("reject_reason", sa.String(length=300), nullable=True),
        sa.Column("share_reason", sa.Boolean(), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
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
            "status IN ('pending', 'approved', 'rejected', 'withdrawn', 'expired')",
            name=op.f("ck_club_join_requests_status"),
        ),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_club_join_requests_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["decided_by"], ["users.id"], name=op.f("fk_club_join_requests_decided_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_club_join_requests_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_club_join_requests")),
    )
    op.create_index(
        op.f("ix_club_join_requests_club_id"), "club_join_requests", ["club_id"], unique=False
    )
    op.create_index(
        op.f("ix_club_join_requests_user_id"), "club_join_requests", ["user_id"], unique=False
    )
    op.create_index(
        "uq_join_requests_pending",
        "club_join_requests",
        ["club_id", "user_id"],
        unique=True,
        postgresql_where=sa.text("status = 'pending'"),
    )
    op.create_table(
        "club_invitations",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("invitee_id", sa.Uuid(), nullable=False),
        sa.Column("invited_by", sa.Uuid(), nullable=False),
        sa.Column("status", sa.String(length=10), nullable=False),
        sa.Column("message", sa.String(length=300), nullable=True),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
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
            "status IN ('pending', 'accepted', 'declined', 'expired')",
            name=op.f("ck_club_invitations_status"),
        ),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_club_invitations_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["invited_by"], ["users.id"], name=op.f("fk_club_invitations_invited_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["invitee_id"],
            ["users.id"],
            name=op.f("fk_club_invitations_invitee_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_club_invitations")),
    )
    op.create_index(
        op.f("ix_club_invitations_club_id"), "club_invitations", ["club_id"], unique=False
    )
    op.create_index(
        op.f("ix_club_invitations_invitee_id"), "club_invitations", ["invitee_id"], unique=False
    )
    op.create_index(
        "uq_club_invitations_pending",
        "club_invitations",
        ["club_id", "invitee_id"],
        unique=True,
        postgresql_where=sa.text("status = 'pending'"),
    )
    op.execute(
        "CREATE TRIGGER trg_clubs_updated_at BEFORE UPDATE ON clubs FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_club_members_updated_at BEFORE UPDATE ON club_members FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_club_schedules_updated_at BEFORE UPDATE ON club_schedules FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_club_finance_policies_updated_at BEFORE UPDATE ON club_finance_policies FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_club_join_requests_updated_at BEFORE UPDATE ON club_join_requests FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_club_invitations_updated_at BEFORE UPDATE ON club_invitations FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.create_foreign_key(
        op.f("fk_step_up_challenges_club_id_clubs"),
        "step_up_challenges",
        "clubs",
        ["club_id"],
        ["id"],
        ondelete="CASCADE",
    )


def downgrade() -> None:
    op.drop_constraint(
        op.f("fk_step_up_challenges_club_id_clubs"), "step_up_challenges", type_="foreignkey"
    )
    op.drop_index(
        "uq_club_invitations_pending",
        table_name="club_invitations",
        postgresql_where=sa.text("status = 'pending'"),
    )
    op.drop_index(op.f("ix_club_invitations_invitee_id"), table_name="club_invitations")
    op.drop_index(op.f("ix_club_invitations_club_id"), table_name="club_invitations")
    op.drop_table("club_invitations")
    op.drop_index(
        "uq_join_requests_pending",
        table_name="club_join_requests",
        postgresql_where=sa.text("status = 'pending'"),
    )
    op.drop_index(op.f("ix_club_join_requests_user_id"), table_name="club_join_requests")
    op.drop_index(op.f("ix_club_join_requests_club_id"), table_name="club_join_requests")
    op.drop_table("club_join_requests")
    op.drop_table("club_finance_policies")
    op.drop_index(op.f("ix_club_schedules_club_id"), table_name="club_schedules")
    op.drop_table("club_schedules")
    op.drop_index(
        "uq_club_members_primary",
        table_name="club_members",
        postgresql_where=sa.text("is_primary AND status = 'active'"),
    )
    op.drop_index("uq_club_members_club_user", table_name="club_members")
    op.drop_index(op.f("ix_club_members_user_id"), table_name="club_members")
    op.drop_index(op.f("ix_club_members_club_id"), table_name="club_members")
    op.drop_table("club_members")
    op.drop_table("clubs")
