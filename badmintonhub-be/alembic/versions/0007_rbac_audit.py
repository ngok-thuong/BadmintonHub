"""rbac + audit: club_member_roles (I-01, I-15), audit_logs (hash chain, append-only)

Revision ID: 0007
Revises: 0006
Create Date: 2026-11-22
"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

revision: str = "0007"
down_revision: str | None = "0006"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "club_member_roles",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("club_member_id", sa.Uuid(), nullable=False),
        sa.Column("role", sa.String(length=16), nullable=False),
        sa.Column(
            "scope", postgresql.JSONB(astext_type=sa.Text()), server_default="{}", nullable=False
        ),
        sa.Column("granted_by", sa.Uuid(), nullable=True),
        sa.Column("granted_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("revoked_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("revoked_by", sa.Uuid(), nullable=True),
        sa.CheckConstraint(
            "role IN ('chairman', 'treasurer', 'pro_committee', 'member')",
            name=op.f("ck_club_member_roles_role"),
        ),
        sa.ForeignKeyConstraint(
            ["club_id"],
            ["clubs.id"],
            name=op.f("fk_club_member_roles_club_id_clubs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["club_member_id"],
            ["club_members.id"],
            name=op.f("fk_club_member_roles_club_member_id_club_members"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["granted_by"], ["users.id"], name=op.f("fk_club_member_roles_granted_by_users")
        ),
        sa.ForeignKeyConstraint(
            ["revoked_by"], ["users.id"], name=op.f("fk_club_member_roles_revoked_by_users")
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_club_member_roles")),
    )
    op.create_index(
        op.f("ix_club_member_roles_club_id"), "club_member_roles", ["club_id"], unique=False
    )
    op.create_index(
        op.f("ix_club_member_roles_club_member_id"),
        "club_member_roles",
        ["club_member_id"],
        unique=False,
    )
    op.create_index(
        "uq_member_roles_active",
        "club_member_roles",
        ["club_member_id"],
        unique=True,
        postgresql_where=sa.text("revoked_at IS NULL"),
    )
    op.create_index(
        "uq_member_roles_chairman",
        "club_member_roles",
        ["club_id"],
        unique=True,
        postgresql_where=sa.text("role = 'chairman' AND revoked_at IS NULL"),
    )
    op.create_table(
        "audit_logs",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("club_id", sa.Uuid(), nullable=False),
        sa.Column("actor_id", sa.Uuid(), nullable=True),
        sa.Column("action", sa.String(length=48), nullable=False),
        sa.Column("target_type", sa.String(length=32), nullable=False),
        sa.Column("target_id", sa.Uuid(), nullable=True),
        sa.Column("before", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column("after", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column("auth_method", sa.String(length=16), nullable=False),
        sa.Column("device", sa.String(length=120), nullable=True),
        sa.Column("ip", postgresql.INET(), nullable=True),
        sa.Column("prev_hash", sa.LargeBinary(), nullable=True),
        sa.Column("hash", sa.LargeBinary(), nullable=True),
        sa.Column("seq", sa.BigInteger(), nullable=True),
        sa.Column("step_up_id", sa.Uuid(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "auth_method IN ('biometric+otp', 'biometric', 'otp', 'system', 'none')",
            name=op.f("ck_audit_logs_auth_method"),
        ),
        sa.ForeignKeyConstraint(
            ["actor_id"], ["users.id"], name=op.f("fk_audit_logs_actor_id_users")
        ),
        sa.ForeignKeyConstraint(
            ["club_id"], ["clubs.id"], name=op.f("fk_audit_logs_club_id_clubs"), ondelete="CASCADE"
        ),
        sa.ForeignKeyConstraint(
            ["step_up_id"],
            ["step_up_challenges.id"],
            name=op.f("fk_audit_logs_step_up_id_step_up_challenges"),
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_audit_logs")),
    )
    op.create_index(
        "ix_audit_logs_club_created",
        "audit_logs",
        ["club_id", sa.literal_column("created_at DESC")],
        unique=False,
    )
    op.create_index("uq_audit_logs_club_seq", "audit_logs", ["club_id", "seq"], unique=True)

    # I-12 / BR-04-18/19: hash chain per club under an advisory lock; append-only.
    op.execute(
        """
        CREATE OR REPLACE FUNCTION audit_chain() RETURNS trigger LANGUAGE plpgsql AS $$
        DECLARE last record;
        BEGIN
          PERFORM pg_advisory_xact_lock(hashtext(NEW.club_id::text));
          SELECT seq, hash INTO last FROM audit_logs WHERE club_id = NEW.club_id
            ORDER BY seq DESC LIMIT 1;
          NEW.seq := COALESCE(last.seq, 0) + 1;
          NEW.prev_hash := COALESCE(last.hash, decode(repeat('00', 32), 'hex'));
          NEW.created_at := COALESCE(NEW.created_at, now());
          NEW.hash := digest(
            NEW.prev_hash || convert_to(jsonb_build_object(
              'id', NEW.id, 'club_id', NEW.club_id, 'seq', NEW.seq, 'actor_id', NEW.actor_id,
              'action', NEW.action, 'target_type', NEW.target_type, 'target_id', NEW.target_id,
              'before', NEW.before, 'after', NEW.after, 'auth_method', NEW.auth_method,
              'step_up_id', NEW.step_up_id, 'created_at', NEW.created_at
            )::text, 'UTF8'), 'sha256');
          RETURN NEW;
        END $$;
        """
    )
    op.execute(
        "CREATE TRIGGER trg_audit_chain BEFORE INSERT ON audit_logs "
        "FOR EACH ROW EXECUTE FUNCTION audit_chain()"
    )
    op.execute(
        """
        CREATE OR REPLACE FUNCTION audit_immutable() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
          RAISE EXCEPTION 'audit_logs is append-only' USING ERRCODE = 'insufficient_privilege';
        END $$;
        """
    )
    op.execute(
        "CREATE TRIGGER trg_audit_immutable BEFORE UPDATE OR DELETE ON audit_logs "
        "FOR EACH ROW EXECUTE FUNCTION audit_immutable()"
    )


def downgrade() -> None:
    op.execute("DROP TRIGGER IF EXISTS trg_audit_immutable ON audit_logs")
    op.execute("DROP TRIGGER IF EXISTS trg_audit_chain ON audit_logs")
    op.execute("DROP FUNCTION IF EXISTS audit_immutable()")
    op.execute("DROP FUNCTION IF EXISTS audit_chain()")
    op.drop_index("uq_audit_logs_club_seq", table_name="audit_logs")
    op.drop_index("ix_audit_logs_club_created", table_name="audit_logs")
    op.drop_table("audit_logs")
    op.drop_index(
        "uq_member_roles_chairman",
        table_name="club_member_roles",
        postgresql_where=sa.text("role = 'chairman' AND revoked_at IS NULL"),
    )
    op.drop_index(
        "uq_member_roles_active",
        table_name="club_member_roles",
        postgresql_where=sa.text("revoked_at IS NULL"),
    )
    op.drop_index(op.f("ix_club_member_roles_club_member_id"), table_name="club_member_roles")
    op.drop_index(op.f("ix_club_member_roles_club_id"), table_name="club_member_roles")
    op.drop_table("club_member_roles")
