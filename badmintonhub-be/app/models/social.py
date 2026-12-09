"""Social module tables (ERD §9, module M10, F09): posts, post_media, post_tags, comments,
reactions; ``reports`` (ERD §2, F02/F09 shared) lives here too because F09 is its first writer.

ERD proposals applied in migration 0020: P-01…P-08 (visibility, edited_at, allow_comments,
notify_members, pin columns, media upload metadata, session_id, comment status / counters,
report queue columns)."""

import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    String,
    Text,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import (
    COMMENT_STATUSES,
    MEDIA_KINDS,
    MEDIA_PURPOSES,
    MEDIA_STATUSES,
    POST_STATUSES,
    POST_TYPES,
    POST_VISIBILITIES,
    REACTION_KINDS,
    REACTION_TARGETS,
    REPORT_REASONS,
    REPORT_STATUSES,
    REPORT_TARGETS,
    check_in,
)


class Post(Timestamped, Base):
    __tablename__ = "posts"
    __table_args__ = (
        CheckConstraint(check_in("type", POST_TYPES), name="type"),
        CheckConstraint(check_in("status", POST_STATUSES), name="status"),
        CheckConstraint(check_in("visibility", POST_VISIBILITIES), name="visibility"),
        CheckConstraint("reaction_count >= 0 AND comment_count >= 0", name="counts"),
        # P-08: cursor pagination of a club feed
        Index("ix_posts_club_feed", "club_id", "status", text("created_at DESC"), text("id DESC")),
        # P-03: pinned posts first (BR-09-19)
        Index(
            "ix_posts_club_pinned",
            "club_id",
            text("pinned_at DESC"),
            postgresql_where=text("pinned"),
        ),
        Index(
            "ix_posts_public_feed",
            text("created_at DESC"),
            text("id DESC"),
            postgresql_where=text("visibility = 'public' AND status = 'published'"),
        ),
        Index("ix_posts_author", "author_id", "created_at"),
        Index("ix_posts_pinned_until", "pinned_until", postgresql_where=text("pinned")),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    club_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    author_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    type: Mapped[str] = mapped_column(String(16))
    body: Mapped[str | None] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(16), default="published")
    visibility: Mapped[str] = mapped_column(String(8), default="club", server_default="club")
    allow_comments: Mapped[bool] = mapped_column(Boolean, default=True, server_default="true")
    notify_members: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")
    pinned: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")
    pinned_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    pinned_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    pinned_until: Mapped[datetime | None] = mapped_column(UTCDateTime)
    match_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("matches.id", ondelete="SET NULL")
    )
    venue_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("venues.id", ondelete="SET NULL"))
    session_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("sessions.id", ondelete="SET NULL")
    )
    reaction_count: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    comment_count: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    edited_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    # UC-09-06 A2 / BR-09-24: who hid it and why; ``auto_hidden`` = hidden by the report rule.
    hidden_reason: Mapped[str | None] = mapped_column(String(32))
    hidden_note: Mapped[str | None] = mapped_column(Text)
    hidden_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    hidden_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    auto_hidden: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class PostMedia(Timestamped, Base):
    """One uploaded file. ``post_id`` stays NULL until the post is created (P-04); avatar
    uploads (``purpose='avatar'``) never get one."""

    __tablename__ = "post_media"
    __table_args__ = (
        CheckConstraint(check_in("kind", MEDIA_KINDS), name="kind"),
        CheckConstraint(check_in("purpose", MEDIA_PURPOSES), name="purpose"),
        CheckConstraint(check_in("status", MEDIA_STATUSES), name="status"),
        CheckConstraint("size_bytes > 0", name="size"),
        Index("ix_post_media_post", "post_id", "sort_order"),
        Index("ix_post_media_uploader", "uploader_id", "created_at"),
        # BR-09-11: unattached uploads are swept after 24 h
        Index(
            "ix_post_media_orphans",
            "created_at",
            postgresql_where=text("post_id IS NULL AND purpose = 'post'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    post_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("posts.id", ondelete="CASCADE"))
    uploader_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    club_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    purpose: Mapped[str] = mapped_column(String(8), default="post", server_default="post")
    kind: Mapped[str] = mapped_column(String(8))
    mime: Mapped[str] = mapped_column(String(64))
    size_bytes: Mapped[int] = mapped_column(BigInteger)
    sha256: Mapped[str | None] = mapped_column(String(64))
    status: Mapped[str] = mapped_column(String(12), default="uploading")
    storage_key: Mapped[str] = mapped_column(Text)
    # Processed renditions: ``display_key`` (image ≤ 2048 px WebP / video MP4 720p),
    # ``small_key`` (image 1080 px WebP), ``hls_key`` (video playlist), ``thumbnail_key``.
    display_key: Mapped[str | None] = mapped_column(Text)
    small_key: Mapped[str | None] = mapped_column(Text)
    hls_key: Mapped[str | None] = mapped_column(Text)
    thumbnail_key: Mapped[str | None] = mapped_column(Text)
    width: Mapped[int | None] = mapped_column(Integer)
    height: Mapped[int | None] = mapped_column(Integer)
    duration_ms: Mapped[int | None] = mapped_column(Integer)
    parts: Mapped[int] = mapped_column(Integer, default=1, server_default="1")
    upload_expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    moderation_score: Mapped[Decimal | None] = mapped_column(Numeric(4, 3))
    failure_reason: Mapped[str | None] = mapped_column(String(48))
    sort_order: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    processed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class PostTag(Base):
    __tablename__ = "post_tags"
    __table_args__ = (Index("ix_post_tags_user", "user_id"),)

    post_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("posts.id", ondelete="CASCADE"), primary_key=True
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )


class Comment(Timestamped, Base):
    __tablename__ = "comments"
    __table_args__ = (
        CheckConstraint(check_in("status", COMMENT_STATUSES), name="status"),
        CheckConstraint("parent_id IS NULL OR parent_id <> id", name="not_self_parent"),
        # P-08
        Index("ix_comments_post_parent_created", "post_id", "parent_id", "created_at"),
        Index("ix_comments_author", "author_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    post_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("posts.id", ondelete="CASCADE"))
    parent_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("comments.id", ondelete="CASCADE")
    )
    author_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(12), default="published", server_default="published")
    reaction_count: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    reply_count: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    edited_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    hidden_reason: Mapped[str | None] = mapped_column(String(32))
    hidden_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class Reaction(Base):
    """I-11: one reaction per user and target (the PK)."""

    __tablename__ = "reactions"
    __table_args__ = (
        CheckConstraint(check_in("target_type", REACTION_TARGETS), name="target_type"),
        CheckConstraint(check_in("kind", REACTION_KINDS), name="kind"),
        Index("ix_reactions_target", "target_type", "target_id", "kind"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), primary_key=True
    )
    target_type: Mapped[str] = mapped_column(String(8), primary_key=True)
    target_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    kind: Mapped[str] = mapped_column(String(8))
    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=text("now()")
    )


class Report(Timestamped, Base):
    """ERD §2 ``reports`` + P-07. ``reporter_id`` is NULL for reports raised by the content
    filter (BR-09-20 grey zone, reason ``auto``)."""

    __tablename__ = "reports"
    __table_args__ = (
        CheckConstraint(check_in("target_type", REPORT_TARGETS), name="target_type"),
        CheckConstraint(check_in("reason", REPORT_REASONS), name="reason"),
        CheckConstraint(check_in("status", REPORT_STATUSES), name="status"),
        CheckConstraint(
            "resolution IS NULL OR resolution IN ('dismiss', 'hide')", name="resolution"
        ),
        Index(
            "uq_reports_reporter_target",
            "reporter_id",
            "target_type",
            "target_id",
            unique=True,
            postgresql_where=text("reporter_id IS NOT NULL"),
        ),
        Index("ix_reports_club_status", "club_id", "status", "created_at"),
        Index("ix_reports_target", "target_type", "target_id"),
        Index("ix_reports_reporter_created", "reporter_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    reporter_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL")
    )
    club_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("clubs.id", ondelete="CASCADE"))
    target_type: Mapped[str] = mapped_column(String(12))
    target_id: Mapped[uuid.UUID]
    reason: Mapped[str] = mapped_column(String(16))
    note: Mapped[str | None] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(12), default="open", server_default="open")
    match_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("matches.id", ondelete="SET NULL")
    )
    handled_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    handled_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    resolution: Mapped[str | None] = mapped_column(String(8))
    # BR-09-24: the filter score attached to an ``auto`` report.
    moderation_score: Mapped[Decimal | None] = mapped_column(Numeric(4, 3))
