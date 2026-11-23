import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.models.enums import OtpChannel, PhoneChannel, Platform


class DeviceIn(BaseModel):
    """Sent with every login so the session is bound to an installation (BR-01-26)."""

    installation_id: uuid.UUID
    platform: Platform
    app_version: str | None = Field(default=None, max_length=32)
    push_token: str | None = Field(default=None, max_length=4096)
    timezone: str | None = Field(default=None, max_length=64)
    locale: str | None = Field(default=None, max_length=16)


# ------------------------------------------------------------------------- OTP
class OtpRequestIn(BaseModel):
    """Exactly one target: ``email`` (UC-01-08: login / link_email; UC-01-11: reset_password),
    ``phone_e164`` (login /
    link_phone, only when phone login is enabled) or ``link_token`` (after
    ACCOUNT_LINK_REQUIRED: the code goes to that account's phone)."""

    email: str | None = Field(default=None, max_length=320)
    phone_e164: str | None = Field(default=None, max_length=32)
    link_token: str | None = Field(default=None, max_length=128)
    channel: PhoneChannel = "sms"  # phone only; email always uses "email"
    purpose: Literal["login", "link_phone", "link_email", "reset_password"] = "login"
    device: DeviceIn | None = None
    # Cloudflare Turnstile token, sent again after a CAPTCHA_REQUIRED answer (BR-01-33).
    captcha_token: str | None = Field(default=None, max_length=4096)

    @model_validator(mode="after")
    def _one_target(self) -> "OtpRequestIn":
        if sum(bool(x) for x in (self.email, self.phone_e164, self.link_token)) != 1:
            raise ValueError("cần đúng một trong email, phone_e164 hoặc link_token")
        if self.purpose in ("link_email", "reset_password") and not self.email:
            raise ValueError(f"purpose {self.purpose} cần email")
        if self.purpose == "link_phone" and not self.phone_e164:
            raise ValueError("purpose link_phone cần phone_e164")
        return self


class OtpRequestOut(BaseModel):
    """Always the same shape whether or not the target has an account (BR-01-07, BR-01-37)."""

    challenge_id: uuid.UUID
    expires_at: datetime
    resend_after_s: int
    masked: str
    masked_email: str | None = None  # email challenges
    channel: OtpChannel
    debug_code: str | None = None  # development only (OTP_DEBUG_ECHO)


class OtpStatusOut(BaseModel):
    """``GET /auth/otp/{id}/status``: delivery state of the email (UC-01-08 step 14)."""

    challenge_id: uuid.UUID
    channel: OtpChannel
    delivery_status: Literal["queued", "sent", "delivery_failed"]


class OtpResendIn(BaseModel):
    challenge_id: uuid.UUID
    channel: OtpChannel = "sms"  # ignored for email challenges


class OtpVerifyIn(BaseModel):
    challenge_id: uuid.UUID
    code: str = Field(pattern=r"^\d{6}$")
    device: DeviceIn | None = None


class LinkConfirmIn(OtpVerifyIn):
    link_token: str = Field(min_length=10, max_length=128)


# ---------------------------------------------------------------------- social
class SocialLoginRequest(BaseModel):
    provider: Literal["google", "facebook"]
    # Google: the id_token (JWT). Facebook: the user access_token (Android) or the Limited
    # Login authentication_token (JWT, iOS) — the server tells them apart.
    token: str = Field(min_length=10, max_length=4096)
    # Raw nonce (the SDK got sha256(nonce)); required for Facebook Limited Login.
    nonce: str | None = Field(default=None, max_length=256)
    full_name: str | None = Field(default=None, max_length=100)
    device: DeviceIn | None = None


# -------------------------------------------------------------------- password
# Bodies accept up to 1024 characters so the policy can answer WEAK_PASSWORD/too_long (128)
# while still bounding the argon2 work.
class PasswordLoginIn(BaseModel):
    """UC-01-10: email + password, no OTP. Never creates an account."""

    email: str = Field(min_length=1, max_length=320)
    password: str = Field(min_length=1, max_length=1024)
    device: DeviceIn | None = None


class PasswordResetIn(BaseModel):
    """UC-01-11: code from ``/auth/otp/request {purpose:"reset_password"}`` + new password."""

    challenge_id: uuid.UUID
    code: str = Field(pattern=r"^\d{6}$")
    password: str = Field(min_length=1, max_length=1024)
    device: DeviceIn | None = None


class SetPasswordIn(BaseModel):
    """``POST /me/password``: first password (fresh session or step-up) or a change (current
    password or step-up)."""

    password: str = Field(min_length=1, max_length=1024)
    current_password: str | None = Field(default=None, max_length=1024)
    step_up_token: str | None = Field(default=None, max_length=128)


class RefreshRequest(BaseModel):
    refresh_token: str = Field(min_length=10, max_length=512)


# ------------------------------------------------------------------------ out
class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    email: str | None
    email_verified: bool
    phone_masked: str | None = None
    full_name: str | None
    avatar_url: str | None
    providers: list[str]
    has_password: bool
    created_at: datetime


class AuthResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: Literal["bearer"] = "bearer"
    expires_in: int
    user: UserOut
    is_new_user: bool = False
    onboarding_step: Literal["profile", "done"] = "profile"


class AuthSessionOut(BaseModel):
    id: uuid.UUID
    current: bool
    platform: str | None
    app_version: str | None
    ip: str | None
    user_agent: str | None
    created_at: datetime
    last_active_at: datetime


class IdentityOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    provider: str
    display: str | None  # masked phone / provider email
    linked_at: datetime


class LinkIdentityIn(BaseModel):
    provider: Literal["phone", "email", "google", "facebook"]
    # phone / email: OTP challenge (purpose=link_phone / link_email) + code
    challenge_id: uuid.UUID | None = None
    code: str | None = Field(default=None, pattern=r"^\d{6}$")
    # social
    token: str | None = Field(default=None, min_length=10, max_length=4096)
    nonce: str | None = Field(default=None, max_length=256)


class StepUpStartIn(BaseModel):
    purpose: str = Field(min_length=3, max_length=64)
    payload_hash: str | None = Field(default=None, max_length=64)
    club_id: uuid.UUID | None = None


class StepUpStartOut(BaseModel):
    challenge_id: uuid.UUID
    methods: list[str]
    channel: Literal["sms", "email"]
    masked_phone: str | None = None
    masked_email: str | None = None
    expires_at: datetime
    resend_after_s: int
    debug_code: str | None = None


class StepUpCompleteIn(BaseModel):
    otp: str = Field(pattern=r"^\d{6}$")


class StepUpTokenOut(BaseModel):
    step_up_token: str
    expires_in: int
