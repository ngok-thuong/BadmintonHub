"""Identity module tables (ERD §2, module M1): users, user_identities, auth_sessions, devices,
otp_challenges, user_consents, email_suppressions."""

import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, ForeignKey, Index, Integer, String, Text, UniqueConstraint
from sqlalchemy.dialects.postgresql import INET
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.db import Base, Timestamped, UTCDateTime, new_id, utcnow
from app.models.enums import (
    CONSENT_DOCUMENTS,
    EMAIL_SUPPRESSION_REASONS,
    IDENTITY_PROVIDERS,
    OTP_CHANNELS,
    OTP_DELIVERY_STATUSES,
    OTP_PURPOSES,
    OTP_STATUSES,
    PLATFORMS,
    USER_STATUSES,
    check_in,
)


class User(Timestamped, Base):
    __tablename__ = "users"
    __table_args__ = (CheckConstraint(check_in("status", USER_STATUSES), name="status"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    # Stored lower-cased (ERD uses citext; app-level normalisation keeps it portable).
    email: Mapped[str | None] = mapped_column(String(320), unique=True, index=True)
    email_verified_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    phone_e164: Mapped[str | None] = mapped_column(String(20), unique=True)
    full_name: Mapped[str | None] = mapped_column(String(100))
    avatar_url: Mapped[str | None] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(16), default="active")
    # argon2id hash (F01 BR-01-45); NULL = no password, sign in with email code / social only.
    password_hash: Mapped[str | None] = mapped_column(Text)
    password_changed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    last_seen_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    deletion_requested_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    anonymized_at: Mapped[datetime | None] = mapped_column(UTCDateTime)

    identities: Mapped[list["UserIdentity"]] = relationship(
        back_populates="user", cascade="all, delete-orphan", lazy="selectin"
    )


class UserIdentity(Base):
    """Links a user to a login method (phone | email | google | facebook). For ``email`` the
    provider_uid is the normalised address (BR-01-31)."""

    __tablename__ = "user_identities"
    __table_args__ = (
        UniqueConstraint("provider", "provider_uid", name="uq_identity_provider_uid"),
        # BR-01-11: at most one identity per provider per user.
        UniqueConstraint("user_id", "provider", name="uq_identity_user_provider"),
        CheckConstraint(check_in("provider", IDENTITY_PROVIDERS), name="provider"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    provider: Mapped[str] = mapped_column(String(16))
    provider_uid: Mapped[str] = mapped_column(String(128))
    provider_email: Mapped[str | None] = mapped_column(String(320))
    email_verified: Mapped[bool] = mapped_column(default=False)
    linked_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)

    user: Mapped[User] = relationship(back_populates="identities")


class Device(Timestamped, Base):
    """One row per app installation (BR-01-26). push_token belongs to exactly one user."""

    __tablename__ = "devices"
    __table_args__ = (
        CheckConstraint(check_in("platform", PLATFORMS), name="platform"),
        Index(
            "uq_devices_push_token",
            "push_token",
            unique=True,
            postgresql_where="push_token IS NOT NULL",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL"), index=True
    )
    installation_id: Mapped[uuid.UUID] = mapped_column(unique=True)
    platform: Mapped[str] = mapped_column(String(16))
    push_token: Mapped[str | None] = mapped_column(Text)
    app_version: Mapped[str | None] = mapped_column(String(32))
    timezone: Mapped[str | None] = mapped_column(String(64))
    locale: Mapped[str | None] = mapped_column(String(16))
    public_key: Mapped[str | None] = mapped_column(Text)
    trusted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    last_active_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)


class AuthSession(Base):
    """One row per login. Holds the hashed, rotating refresh token (BR-01-22, BR-01-23)."""

    __tablename__ = "auth_sessions"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    device_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("devices.id", ondelete="SET NULL"), index=True
    )
    refresh_token_hash: Mapped[str] = mapped_column(String(64), unique=True, index=True)
    prev_refresh_token_hash: Mapped[str | None] = mapped_column(String(64), index=True)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    revoked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    rotated_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    last_active_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    ip: Mapped[str | None] = mapped_column(String(45))
    user_agent: Mapped[str | None] = mapped_column(Text)


class OtpChallenge(Timestamped, Base):
    """A 6-digit code sent to a phone (BR-01-01 … BR-01-08) or an email (UC-01-08,
    BR-01-31 … BR-01-37). Exactly one of ``phone_e164`` / ``email`` is set. ``status`` is
    pending until verified, failed (attempts exhausted) or cancelled (a newer code for the same
    email + purpose replaced it); expiry is still derived from ``expires_at``."""

    __tablename__ = "otp_challenges"
    __table_args__ = (
        CheckConstraint(check_in("channel", OTP_CHANNELS), name="channel"),
        CheckConstraint(check_in("purpose", OTP_PURPOSES), name="purpose"),
        CheckConstraint(check_in("status", OTP_STATUSES), name="status"),
        CheckConstraint(check_in("delivery_status", OTP_DELIVERY_STATUSES), name="delivery_status"),
        CheckConstraint("num_nonnulls(phone_e164, email) = 1", name="target"),
        CheckConstraint("(channel = 'email') = (email IS NOT NULL)", name="email_channel"),
        Index("ix_otp_challenges_phone_created", "phone_e164", "created_at"),
        Index("ix_otp_challenges_email_created", "email", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    phone_e164: Mapped[str | None] = mapped_column(String(20))
    email: Mapped[str | None] = mapped_column(String(320))
    code_hash: Mapped[str] = mapped_column(String(64))
    channel: Mapped[str] = mapped_column(String(8), default="sms")
    purpose: Mapped[str] = mapped_column(String(16), default="login")
    status: Mapped[str] = mapped_column(String(16), default="pending", server_default="pending")
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    send_count: Mapped[int] = mapped_column(Integer, default=1)
    last_sent_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    consumed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    ip: Mapped[str | None] = mapped_column(INET)
    delivery_status: Mapped[str] = mapped_column(String(16), default="sent", server_default="sent")
    provider: Mapped[str | None] = mapped_column(String(16))
    provider_message_id: Mapped[str | None] = mapped_column(String(128))


class EmailSuppression(Timestamped, Base):
    """Addresses we must not mail (hard bounce / spam complaint, BR-01-36 step 16):
    ``EMAIL_UNDELIVERABLE`` until ``until``."""

    __tablename__ = "email_suppressions"
    __table_args__ = (
        CheckConstraint(check_in("reason", EMAIL_SUPPRESSION_REASONS), name="reason"),
    )

    email: Mapped[str] = mapped_column(String(320), primary_key=True)
    reason: Mapped[str] = mapped_column(String(16))
    provider: Mapped[str | None] = mapped_column(String(16))
    until: Mapped[datetime] = mapped_column(UTCDateTime)


class UserConsent(Base):
    """Terms / privacy / location / marketing consent records (BR-01-30, Nghị định 13/2023)."""

    __tablename__ = "user_consents"
    __table_args__ = (CheckConstraint(check_in("document", CONSENT_DOCUMENTS), name="document"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    document: Mapped[str] = mapped_column(String(16))
    version: Mapped[str] = mapped_column(String(32))
    granted_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    withdrawn_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
