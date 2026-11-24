"""Notifications module table (ERD §9, module M12): notifications (I-21)."""

import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, UTCDateTime, new_id, utcnow
from app.models.enums import (
    NOTIFICATION_ACTION_STATES,
    NOTIFICATION_CATEGORIES,
    NOTIFICATION_PRIORITIES,
    check_in,
)


class Notification(Base):
    __tablename__ = "notifications"
    __table_args__ = (
        CheckConstraint(check_in("category", NOTIFICATION_CATEGORIES), name="category"),
        CheckConstraint(check_in("priority", NOTIFICATION_PRIORITIES), name="priority"),
        CheckConstraint(
            "action_state IS NULL OR " + check_in("action_state", NOTIFICATION_ACTION_STATES),
            name="action_state",
        ),
        Index("ix_notifications_user_read", "user_id", "read_at", text("created_at DESC")),
        Index("ix_notifications_user_category", "user_id", "category", text("created_at DESC")),
        Index(
            "ix_notifications_collapse",
            "collapse_key",
            postgresql_where=text("read_at IS NULL"),
        ),
        Index(
            "ix_notifications_unpushed",
            "created_at",
            postgresql_where=text("pushed_at IS NULL AND read_at IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    category: Mapped[str] = mapped_column(String(8))
    type: Mapped[str] = mapped_column(String(48))
    title: Mapped[str] = mapped_column(Text)
    body: Mapped[str] = mapped_column(Text)
    # F11 §6.2: route, query, entity, club_id, actor_id, actions, handled_by, meta.
    data: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict, server_default="{}")
    read_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    pushed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    club_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("clubs.id", ondelete="SET NULL"))
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    priority: Mapped[str] = mapped_column(String(8), default="normal")
    collapse_key: Mapped[str | None] = mapped_column(String(128))
    dedupe_key: Mapped[str | None] = mapped_column(String(160), unique=True)  # I-21
    action_state: Mapped[str | None] = mapped_column(String(8))
    expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
