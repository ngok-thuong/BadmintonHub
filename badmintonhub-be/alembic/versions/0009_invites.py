"""invites: invites (I-10), invite_redemptions; FKs from join requests / registrations

Revision ID: 0009
Revises: 0008
Create Date: 2026-11-22
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0009"
down_revision: str | None = "0008"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "invites",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("code", sa.String(length=6), nullable=False),
        sa.Column("target_type", sa.String(length=8), nullable=False),
        sa.Column("target_id", sa.Uuid(), nullable=False),
        sa.Column("occurrence_date", sa.Date(), nullable=True),
        sa.Column("created_by", sa.Uuid(), nullable=True),
        sa.Column("audience", sa.String(length=20), nullable=True),
        sa.Column("requires_approval", sa.Boolean(), nullable=False),
        sa.Column("elo_min", sa.Integer(), nullable=True),
        sa.Column("elo_max", sa.Integer(), nullable=True),
        sa.Column("max_uses", sa.Integer(), nullable=True),
        sa.Column("uses", sa.Integer(), nullable=False),
        sa.Column("scans", sa.Integer(), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("revoked_at", sa.DateTime(timezone=True), nullable=True),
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
            "audience IS NULL OR audience IN ('club_members', 'members_and_guests', 'public')",
            name=op.f("ck_invites_audience"),
        ),
        sa.CheckConstraint(
            "code ~ '^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$'",
            name=op.f("ck_invites_code_alphabet"),
        ),
        sa.CheckConstraint(
            "target_type IN ('session', 'club')", name=op.f("ck_invites_target_type")
        ),
        sa.ForeignKeyConstraint(
            ["created_by"],
            ["users.id"],
            name=op.f("fk_invites_created_by_users"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_invites")),
        sa.UniqueConstraint("code", name=op.f("uq_invites_code")),
    )
    op.create_index("ix_invites_target", "invites", ["target_type", "target_id"], unique=False)
    op.create_table(
        "invite_redemptions",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("invite_id", sa.Uuid(), nullable=False),
        sa.Column("user_id", sa.Uuid(), nullable=True),
        sa.Column("result", sa.String(length=16), nullable=False),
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
            "result IN ('scanned', 'registered', 'waitlisted', 'requested', 'joined', 'already_member', 'rejected_elo', 'rejected_debt', 'rejected_full', 'expired', 'revoked')",
            name=op.f("ck_invite_redemptions_result"),
        ),
        sa.ForeignKeyConstraint(
            ["invite_id"],
            ["invites.id"],
            name=op.f("fk_invite_redemptions_invite_id_invites"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.id"],
            name=op.f("fk_invite_redemptions_user_id_users"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_invite_redemptions")),
    )
    op.create_index(
        op.f("ix_invite_redemptions_invite_id"), "invite_redemptions", ["invite_id"], unique=False
    )
    op.execute(
        "CREATE TRIGGER trg_invites_updated_at BEFORE UPDATE ON invites FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )
    op.execute(
        "CREATE TRIGGER trg_invite_redemptions_updated_at BEFORE UPDATE ON invite_redemptions FOR EACH ROW EXECUTE FUNCTION set_updated_at()"
    )

    op.create_foreign_key(
        op.f("fk_club_join_requests_invite_id_invites"),
        "club_join_requests",
        "invites",
        ["invite_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_foreign_key(
        op.f("fk_session_registrations_invite_id_invites"),
        "session_registrations",
        "invites",
        ["invite_id"],
        ["id"],
        ondelete="SET NULL",
    )


def downgrade() -> None:
    op.drop_constraint(
        op.f("fk_session_registrations_invite_id_invites"),
        "session_registrations",
        type_="foreignkey",
    )
    op.drop_constraint(
        op.f("fk_club_join_requests_invite_id_invites"), "club_join_requests", type_="foreignkey"
    )
    op.drop_index(op.f("ix_invite_redemptions_invite_id"), table_name="invite_redemptions")
    op.drop_table("invite_redemptions")
    op.drop_index("ix_invites_target", table_name="invites")
    op.drop_table("invites")
