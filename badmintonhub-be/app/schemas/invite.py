"""Invites API schemas (F10 §7)."""

import uuid
from datetime import date, datetime
from typing import Annotated, Literal

from pydantic import AwareDatetime, BaseModel, Field, model_validator

from app.models.enums import Audience, InviteTarget
from app.schemas.session import RegistrationOut

Elo = Annotated[int, Field(ge=800, le=2400)]
InviteStatus = Literal["active", "expired", "revoked", "exhausted"]
ExpiresIn = Literal["24h", "7d", "30d", "never"]


class InviteOut(BaseModel):
    id: uuid.UUID
    code: str
    target_type: InviteTarget
    target_id: uuid.UUID
    occurrence_date: date | None
    status: InviteStatus
    link: str
    qr_content: str
    audience: Audience | None
    requires_approval: bool
    elo_min: int | None
    elo_max: int | None
    max_uses: int | None
    uses: int
    scans: int
    expires_at: datetime | None
    revoked_at: datetime | None
    created_by: uuid.UUID | None
    created_at: datetime
    # session target: quick stats for the invite screen
    capacity: int | None = None
    slots_left: int | None = None
    allow_waitlist: bool | None = None
    # club target
    member_count: int | None = None
    pending_requests: int | None = None


class SessionInviteCreate(BaseModel):
    occurrence_date: date | None = None


class ClubInviteCreate(BaseModel):
    expires_in: ExpiresIn = "7d"  # BR-10-05
    max_uses: int | None = Field(default=None, ge=1, le=10_000)
    requires_approval: bool | None = None  # default from join_mode (BR-10-07)


class InvitePatch(BaseModel):
    # session code (write-through to sessions, BR-10-09)
    audience: Audience | None = None
    elo_min: Elo | None = None
    elo_max: Elo | None = None
    expires_at: AwareDatetime | None = None
    allow_waitlist: bool | None = None
    # both
    requires_approval: bool | None = None
    # club code
    expires_in: ExpiresIn | None = None
    max_uses: int | None = Field(default=None, ge=1, le=10_000)

    @model_validator(mode="after")
    def _elo(self) -> "InvitePatch":
        if self.elo_min is not None and self.elo_max is not None and self.elo_min > self.elo_max:
            raise ValueError("elo_min phải nhỏ hơn hoặc bằng elo_max")
        return self


class InviterOut(BaseModel):
    name: str | None
    role: str | None


class SessionPreview(BaseModel):
    id: uuid.UUID
    title: str
    club: str | None
    club_monogram: str | None
    # Lets the app open /clubs/{id}/public (listed clubs only, BR-03-08) and /venues/{id}.
    club_id: uuid.UUID | None = None
    club_listed: bool = False
    start_at: datetime
    end_at: datetime
    occurrence_date: date | None
    venue: str | None
    venue_id: uuid.UUID | None = None
    district_code: str | None
    audience: Audience
    status: str
    slots_left: int
    capacity: int
    waitlist_available: bool
    est_fee: int | None
    registration_closes_at: datetime | None
    cancel_free_until: datetime
    guest_elo: list[int | None] | None


class ClubPreview(BaseModel):
    id: uuid.UUID
    name: str
    monogram: str
    color: str | None
    area_code: str | None
    join_mode: str
    requires_approval: bool
    member_count: int
    elo_avg: int | None


class MeInvite(BaseModel):
    is_member: bool
    rating: int | None = None
    registration: RegistrationOut | None = None
    pending_request: bool = False


class InvitePreviewOut(BaseModel):
    code: str
    target_type: InviteTarget
    status: InviteStatus
    session: SessionPreview | None = None
    club: ClubPreview | None = None
    inviter: InviterOut | None
    me: MeInvite | None


class InviteAcceptIn(BaseModel):
    occurrence_date: date | None = None
    message: str | None = Field(default=None, max_length=300)
    answers: list[str] | None = Field(default=None, max_length=5)


class InviteAcceptOut(BaseModel):
    result: Literal["registered", "waitlisted", "requested", "joined", "already_registered"]
    target_type: InviteTarget
    session_id: uuid.UUID | None = None
    registration: RegistrationOut | None = None
    club_id: uuid.UUID | None = None
    member_id: uuid.UUID | None = None
    join_request_id: uuid.UUID | None = None
