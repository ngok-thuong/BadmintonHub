"""Notifications module (M12, ERD §9): notifications."""

import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import CheckConstraint, ForeignKey, Index, String, Text, text
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, UTCDateTime, new_id, utcnow
from app.models.enums import NOTIFICATION_CATEGORIES, NOTIFICATION_PRIORITIES, check_in


class Notification(Base):
    """One in-app notification of one user (F11 §6.1). Hard-deleted (BR-11-21), 90-day TTL
    (BR-11-17). ``pushed_at`` NULL + ``push_due_at`` set = a push still waiting (quiet hours
    or the dispatcher has not run yet); ``push_due_at`` is cleared once the push was decided."""

    __tablename__ = "notifications"
    __table_args__ = (
        CheckConstraint(check_in("category", NOTIFICATION_CATEGORIES), name="category"),
        CheckConstraint(check_in("priority", NOTIFICATION_PRIORITIES), name="priority"),
        Index("ix_notifications_user_read", "user_id", "read_at", text("created_at DESC")),
        Index("ix_notifications_user_category", "user_id", "category", text("created_at DESC")),
        Index(
            "ix_notifications_collapse",
            "collapse_key",
            postgresql_where=text("read_at IS NULL AND collapse_key IS NOT NULL"),
        ),
        Index(
            "ix_notifications_push_due",
            "push_due_at",
            postgresql_where=text("pushed_at IS NULL AND push_due_at IS NOT NULL"),
        ),
        Index("ix_notifications_created", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    category: Mapped[str] = mapped_column(String(8))
    type: Mapped[str] = mapped_column(String(48))
    title: Mapped[str] = mapped_column(Text)
    body: Mapped[str] = mapped_column(Text)
    data: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    read_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    pushed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    club_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("clubs.id", ondelete="SET NULL"))
    actor_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    priority: Mapped[str] = mapped_column(String(8), default="normal")
    collapse_key: Mapped[str | None] = mapped_column(String(128))
    # (outbox event id, user, type) - BR-11-12 / I-21; unique when set.
    dedupe_key: Mapped[str | None] = mapped_column(String(160), unique=True)
    # Outcome of the in-notification action (approved, rejected, accepted, declined, confirmed);
    # NULL while nobody handled it (BR-11-22, BR-11-28).
    action_state: Mapped[str | None] = mapped_column(String(16))
    expires_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    push_due_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
