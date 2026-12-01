"""Clubs & membership DTOs (F03 §7)."""

import unicodedata
import uuid
from datetime import datetime, time
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.models.enums import ClubInvitationStatus, ClubRole, JoinMode, JoinRequestStatus, Standing

Color = Annotated[str, Field(pattern=r"^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$")]
EloBound = Annotated[int, Field(ge=0, le=4000)]
Question = Annotated[str, Field(min_length=1, max_length=100)]


def _clean(v: str) -> str:
    return unicodedata.normalize("NFC", " ".join(v.split()))


class _ClubFields(BaseModel):
    """Shared validation of BR-03-03 (lengths, monogram, questions, Elo range)."""

    @field_validator("name", check_fields=False)
    @classmethod
    def _name(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = _clean(v)
        if not 3 <= len(v) <= 40:
            raise ValueError("Tên CLB dài 3–40 ký tự.")
        return v

    @field_validator("monogram", check_fields=False)
    @classmethod
    def _monogram(cls, v: str | None) -> str | None:
        if v is None:
            return v
        v = v.strip()
        if not 1 <= len(v) <= 3 or v != v.upper() or " " in v:
            raise ValueError("Monogram tối đa 3 ký tự in hoa.")
        return v

    @field_validator("description", check_fields=False)
    @classmethod
    def _description(cls, v: str | None) -> str | None:
        return _clean(v) or None if v is not None else None

    @field_validator("join_questions", check_fields=False)
    @classmethod
    def _questions(cls, v: list[str] | None) -> list[str] | None:
        if v is None:
            return v
        return [q for q in (_clean(q) for q in v) if q]


class ScheduleIn(BaseModel):
    weekday: int = Field(ge=1, le=7, description="1 = Thứ 2 … 7 = Chủ nhật")
    start_time: time
    end_time: time | None = Field(default=None, description="Mặc định start_time + 2 giờ")
    venue_id: uuid.UUID | None = None

    @model_validator(mode="after")
    def _range(self) -> "ScheduleIn":
        if self.end_time is not None and self.end_time <= self.start_time:
            raise ValueError("Giờ kết thúc phải sau giờ bắt đầu.")
        return self


class ScheduleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    weekday: int
    start_time: time
    end_time: time
    venue_id: uuid.UUID | None


class SchedulesPut(BaseModel):
    schedules: list[ScheduleIn] = Field(default_factory=list, max_length=14)


class ClubCreate(_ClubFields):
    name: str
    monogram: str | None = None
    color: Color | None = None
    description: str | None = Field(default=None, max_length=160)
    area_code: str | None = Field(default=None, max_length=32)
    home_venue_id: uuid.UUID | None = None
    join_mode: JoinMode = "approval"
    listed: bool = True
    join_questions: list[Question] = Field(default_factory=list, max_length=2)
    elo_min: EloBound | None = None
    elo_max: EloBound | None = None
    monthly_dues: int = Field(default=0, ge=0, le=10_000_000)
    schedules: list[ScheduleIn] = Field(default_factory=list, max_length=14)

    @model_validator(mode="after")
    def _elo(self) -> "ClubCreate":
        if self.elo_min is not None and self.elo_max is not None and self.elo_min > self.elo_max:
            raise ValueError("elo_min phải nhỏ hơn hoặc bằng elo_max.")
        return self


class ClubPatch(_ClubFields):
    """monthly_dues is changed through F08 (fund.policy.update, step-up L2), not here."""

    name: str | None = None
    monogram: str | None = None
    color: Color | None = None
    description: str | None = Field(default=None, max_length=160)
    area_code: str | None = Field(default=None, max_length=32)
    home_venue_id: uuid.UUID | None = None
    join_mode: JoinMode | None = None
    listed: bool | None = None
    join_questions: list[Question] | None = Field(default=None, max_length=2)
    elo_min: EloBound | None = None
    elo_max: EloBound | None = None


class VenueBrief(BaseModel):
    id: uuid.UUID
    name: str
    address: str


class InviteBrief(BaseModel):
    id: uuid.UUID
    code: str
    expires_at: datetime | None
    requires_approval: bool


class MyMembershipOut(BaseModel):
    member_id: uuid.UUID
    role: ClubRole
    role_label: str
    standing: Standing
    is_primary: bool
    joined_at: datetime
    scope: dict[str, object]
    permissions: list[str]


class MemberLimitOut(BaseModel):
    """BR-03-15 (P0: warning only, never blocks)."""

    plan: str
    limit: int | None
    count: int
    exceeded: bool


class ClubOut(BaseModel):
    id: uuid.UUID
    name: str
    slug: str
    monogram: str
    color: str | None
    description: str | None
    area_code: str | None
    home_venue: VenueBrief | None
    join_mode: JoinMode
    join_questions: list[str]
    listed: bool
    monthly_dues: int
    elo_min: int | None
    elo_max: int | None
    plan: str
    version: int
    created_at: datetime
    schedules: list[ScheduleOut]
    member_count: int
    sessions_per_week: int
    avg_elo: int | None
    member_limit: MemberLimitOut
    me: MyMembershipOut | None = None
    pending_join_requests: int | None = Field(
        default=None, description="Chỉ có khi tôi có members.approve"
    )


class ClubCreatedOut(ClubOut):
    invite: InviteBrief


class ClubPublicOut(BaseModel):
    """BR-03-08: minimal public page — no member list, phone numbers or fund ledger."""

    id: uuid.UUID
    name: str
    slug: str
    monogram: str
    color: str | None
    description: str | None
    member_count: int
    avg_elo: int | None
    sessions_per_week: int
    schedules: list[ScheduleOut]
    monthly_dues: int
    home_venue: VenueBrief | None
    chairman_name: str | None
    join_mode: JoinMode
    join_questions: list[str]
    elo_min: int | None
    elo_max: int | None
    pinned_announcements: list[dict[str, object]] = Field(
        default_factory=list, description="F09 (chưa có): tối đa 3 bài ghim announcement"
    )
    is_member: bool = False


class MyClubOut(BaseModel):
    club_id: uuid.UUID
    name: str
    slug: str
    monogram: str
    color: str | None
    join_mode: JoinMode
    plan: str
    member_count: int
    home_venue: VenueBrief | None
    schedules: list[ScheduleOut]
    role: ClubRole
    role_label: str
    group: Literal["managed", "joined"]
    standing: Standing
    is_primary: bool
    joined_at: datetime
    can_invite: bool
    # The "Tạo buổi" host picker lists only clubs where this is true (F04 §2.2 `session.create`).
    can_create_session: bool = False
    pending_join_requests: int | None = None
    member_limit_exceeded: bool = False


class MyClubsOut(BaseModel):
    primary_club_id: uuid.UUID | None
    total: int
    managed: int
    joined: int
    items: list[MyClubOut]


class PrimaryClubPut(BaseModel):
    club_id: uuid.UUID


class ClubBrief(BaseModel):
    id: uuid.UUID
    name: str
    monogram: str
    color: str | None
    member_count: int
    join_mode: JoinMode


class PersonBrief(BaseModel):
    user_id: uuid.UUID
    display_name: str | None
    full_name: str | None
    avatar_key: str | None
    rating: int | None
    tier_name: str | None
    provisional: bool = False


class JoinRequestIn(BaseModel):
    message: str | None = Field(default=None, max_length=200)
    answers: list[Annotated[str, Field(max_length=300)]] = Field(default_factory=list, max_length=2)


class JoinRequestOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID
    status: JoinRequestStatus
    message: str | None
    answers: list[str]
    invite_id: uuid.UUID | None
    created_at: datetime
    expires_at: datetime
    decided_at: datetime | None = None
    decided_by: uuid.UUID | None = None
    reject_reason: str | None = None
    applicant: PersonBrief | None = None
    phone_verified: bool | None = None


class JoinResultOut(BaseModel):
    result: Literal["joined", "requested"]
    member_id: uuid.UUID | None = None
    request: JoinRequestOut | None = None
    elo_out_of_range: bool = False
    member_limit_warning: bool = Field(
        default=False, description="BR-03-15: CLB đã đủ số thành viên của gói Miễn phí"
    )


class JoinRequestDecisionOut(BaseModel):
    request: JoinRequestOut
    member_id: uuid.UUID | None = None
    member_count: int
    member_limit_warning: bool = False


class RejectIn(BaseModel):
    reason: str | None = Field(default=None, max_length=200)
    share_reason: bool = False


class InvitationIn(BaseModel):
    invitee_id: uuid.UUID
    message: str | None = Field(default=None, max_length=200)


class InvitationOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID
    invitee_id: uuid.UUID
    invited_by: uuid.UUID
    status: ClubInvitationStatus
    message: str | None
    created_at: datetime
    expires_at: datetime


class InvitationAcceptOut(BaseModel):
    invitation: InvitationOut
    member_id: uuid.UUID
    member_limit_warning: bool = False


class PendingRequestItem(BaseModel):
    request: JoinRequestOut
    club: ClubBrief


class InvitationItem(BaseModel):
    invitation: InvitationOut
    club: ClubBrief
    inviter: PersonBrief | None


class MyClubRequestsOut(BaseModel):
    join_requests: list[PendingRequestItem]
    invitations: list[InvitationItem]


# ------------------------------------------------------------------ members
MemberFilter = Literal["all", "admins", "debt", "pending"]


class MemberOut(BaseModel):
    """One row of the directory. With ``filter=pending`` rows are applicants:
    ``member_id`` is null and ``join_request_id`` is set."""

    member_id: uuid.UUID | None
    join_request_id: uuid.UUID | None = None
    user_id: uuid.UUID
    display_name: str | None
    full_name: str | None
    avatar_key: str | None
    rating: int | None
    tier_name: str | None
    role: ClubRole | None
    role_label: str | None
    scope: dict[str, object] = Field(default_factory=dict)
    restricted: bool = False
    phone_e164: str | None = Field(
        default=None, description="Chỉ khi user_settings.phone_visible_to_club"
    )
    joined_at: datetime | None
    is_me: bool = False


class MemberStatsOut(BaseModel):
    total: int
    by_role: dict[str, int]
    restricted: int
    pending_join_requests: int | None
    member_limit: MemberLimitOut


class RemoveMemberIn(BaseModel):
    reason: str = Field(min_length=1, max_length=200)
    ban: bool = False


# ---------------------------------------------------------------- discovery (UC-03-03, UC-01-05)
DiscoverSlot = Literal["early", "noon", "evening", "weekend"]
MatchReason = Literal["elo", "slot", "near", "area"]


class ClubDiscoverItem(BaseModel):
    """One card of "Tìm CLB" / the onboarding suggestions. Public fields only (BR-03-08)."""

    id: uuid.UUID
    name: str
    slug: str
    monogram: str
    color: str | None
    area_code: str | None
    member_count: int
    avg_elo: int | None
    join_mode: JoinMode
    schedules: list[ScheduleOut]
    home_venue: VenueBrief | None
    elo_min: int | None
    elo_max: int | None
    distance_m: int | None = Field(None, description="Từ `near` tới sân nhà; null nếu thiếu `near`")
    match_score: int = Field(description="BR-03-06, 0–100")
    match_reasons: list[MatchReason] = Field(default_factory=list)
    is_member: bool = False


class ClubSuggestionsOut(BaseModel):
    items: list[ClubDiscoverItem]
