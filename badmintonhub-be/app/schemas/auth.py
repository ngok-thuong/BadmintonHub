import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator, model_validator

from app.models.enums import OtpChannel, Platform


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
    """Either ``phone_e164`` (login / link_phone) or ``link_token`` (after
    ACCOUNT_LINK_REQUIRED: the code goes to that account's phone)."""

    phone_e164: str | None = Field(default=None, max_length=32)
    link_token: str | None = Field(default=None, max_length=128)
    channel: OtpChannel = "sms"
    purpose: Literal["login", "link_phone"] = "login"

    @model_validator(mode="after")
    def _one_target(self) -> "OtpRequestIn":
        if bool(self.phone_e164) == bool(self.link_token):
            raise ValueError("cần đúng một trong phone_e164 hoặc link_token")
        return self


class OtpRequestOut(BaseModel):
    challenge_id: uuid.UUID
    expires_at: datetime
    resend_after_s: int
    masked: str
    channel: OtpChannel
    debug_code: str | None = None  # development only (OTP_DEBUG_ECHO)


class OtpResendIn(BaseModel):
    challenge_id: uuid.UUID
    channel: OtpChannel = "sms"


class OtpVerifyIn(BaseModel):
    challenge_id: uuid.UUID
    code: str = Field(pattern=r"^\d{6}$")
    device: DeviceIn | None = None


class LinkConfirmIn(OtpVerifyIn):
    link_token: str = Field(min_length=10, max_length=128)


# ---------------------------------------------------------------- email / social
class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    full_name: str = Field(min_length=2, max_length=50)
    device: DeviceIn | None = None

    @field_validator("full_name")
    @classmethod
    def _strip(cls, v: str) -> str:
        v = v.strip()
        if len(v) < 2:
            raise ValueError("full_name too short")
        return v


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)
    device: DeviceIn | None = None


class SocialLoginRequest(BaseModel):
    provider: Literal["google", "apple", "facebook"]
    # Google / Apple: the id_token (JWT). Facebook: the user access_token.
    token: str = Field(min_length=10, max_length=4096)
    nonce: str | None = Field(default=None, max_length=256)
    # Apple only: one-time code (for revocation) and the name Apple returns on first login.
    authorization_code: str | None = Field(default=None, max_length=1024)
    full_name: str | None = Field(default=None, max_length=100)
    device: DeviceIn | None = None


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
    has_password: bool
    providers: list[str]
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
    provider: Literal["phone", "google", "apple", "facebook"]
    # phone: OTP challenge (purpose=link_phone) + code
    challenge_id: uuid.UUID | None = None
    code: str | None = Field(default=None, pattern=r"^\d{6}$")
    # social
    token: str | None = Field(default=None, min_length=10, max_length=4096)
    nonce: str | None = Field(default=None, max_length=256)
    authorization_code: str | None = Field(default=None, max_length=1024)


class StepUpStartIn(BaseModel):
    purpose: str = Field(min_length=3, max_length=64)
    payload_hash: str | None = Field(default=None, max_length=64)
    club_id: uuid.UUID | None = None


class StepUpStartOut(BaseModel):
    challenge_id: uuid.UUID
    methods: list[str]
    masked_phone: str
    expires_at: datetime
    resend_after_s: int
    debug_code: str | None = None


class StepUpCompleteIn(BaseModel):
    otp: str = Field(pattern=r"^\d{6}$")


class StepUpTokenOut(BaseModel):
    step_up_token: str
    expires_in: int
