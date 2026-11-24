import uuid
from datetime import date, datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, StringConstraints

from app.models.enums import (
    ClubChoice,
    EloVisibility,
    EventType,
    Gender,
    Handedness,
    InvitePolicy,
    Theme,
    TimeSlot,
)
from app.schemas.auth import UserOut

AreaCode = str  # mã quận/huyện, e.g. "q7", "thu_duc"


class TierOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    code: str
    name: str
    min_rating: int
    max_rating: int | None
    sort_order: int


class SeasonOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    starts_on: date
    ends_on: date
    is_current: bool


class RatingOut(BaseModel):
    season_id: uuid.UUID
    rating: int
    peak_rating: int
    games_played: int
    wins: int
    provisional: bool
    provisional_left: int
    tier_code: str
    tier_name: str
    tier_progress_pct: int | None
    next_tier_name: str | None
    to_next_tier: int | None


class ProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    full_name: str | None
    display_name: str | None
    avatar_key: str | None
    bio: str | None
    birth_date: date | None
    gender: str | None
    handedness: str | None
    racket: str | None
    events: list[str]
    areas: list[str]
    time_slots: list[str]
    self_assessed_rating: int | None
    needs_rating_review: bool
    onboarded_at: datetime | None


HHMM = Annotated[str, StringConstraints(pattern=r"^([01]\d|2[0-3]):[0-5]\d$")]


class QuietHours(BaseModel):
    """F11 BR-11-06: ``start`` > ``end`` wraps over midnight (22:00 -> 06:00)."""

    enabled: bool = True
    start: HHMM = "22:00"
    end: HHMM = "06:00"


class QuietHoursPatch(BaseModel):
    enabled: bool | None = None
    start: HHMM | None = None
    end: HHMM | None = None


class NotifyPrefs(BaseModel):
    session: bool = True
    match: bool = True
    fund: bool = True
    social: bool = False
    club: bool = True
    system: bool = True
    remind_before_min: Literal[30, 60, 120, 240] = 120
    quiet_hours: QuietHours = Field(default_factory=QuietHours)


class SettingsOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    notify: NotifyPrefs
    elo_visibility: str
    searchable: bool
    invite_policy: str
    language: str
    theme: str
    phone_visible_to_club: bool


class MeOut(BaseModel):
    user: UserOut
    profile: ProfileOut
    rating: RatingOut | None
    settings: SettingsOut
    onboarding_step: Literal["profile", "done"]


class OnboardingProfileIn(BaseModel):
    full_name: str | None = Field(default=None, max_length=50)
    self_assessed_rating: int | None = None  # None = "Bỏ qua" (BR-01-18)
    events: list[EventType] = Field(default_factory=list, max_length=5)
    handedness: Handedness | None = None
    areas: list[AreaCode] = Field(default_factory=list, max_length=5)  # BR-01-19
    time_slots: list[TimeSlot] = Field(default_factory=list, max_length=4)


class OnboardingCompleteIn(BaseModel):
    club_choice: ClubChoice = "skip"


class ProfilePatch(BaseModel):
    full_name: str | None = Field(default=None, max_length=50)
    display_name: str | None = Field(default=None, max_length=20)
    bio: str | None = Field(default=None, max_length=150)
    birth_date: date | None = None
    gender: Gender | None = None
    handedness: Handedness | None = None
    racket: str | None = Field(default=None, max_length=40)
    events: list[EventType] | None = Field(default=None, max_length=5)
    areas: list[AreaCode] | None = Field(default=None, max_length=5)
    time_slots: list[TimeSlot] | None = Field(default=None, max_length=4)
    self_assessed_rating: int | None = None


class NotifyPatch(BaseModel):
    session: bool | None = None
    match: bool | None = None
    fund: bool | None = None
    social: bool | None = None
    remind_before_min: Literal[30, 60, 120, 240] | None = None
    quiet_hours: QuietHoursPatch | None = None


class SettingsPatch(BaseModel):
    notify: NotifyPatch | None = None
    elo_visibility: EloVisibility | None = None
    searchable: bool | None = None
    invite_policy: InvitePolicy | None = None
    language: Literal["vi"] | None = None
    theme: Theme | None = None
    phone_visible_to_club: bool | None = None


class DevicePut(BaseModel):
    platform: Literal["ios", "android", "web"]
    push_token: str | None = Field(default=None, max_length=4096)
    app_version: str | None = Field(default=None, max_length=32)
    timezone: str | None = Field(default=None, max_length=64)
    locale: str | None = Field(default=None, max_length=16)


class DeviceOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    installation_id: uuid.UUID
    platform: str
    app_version: str | None
    has_push_token: bool
    last_active_at: datetime


class DeletionCheckOut(BaseModel):
    can_delete: bool
    blockers: list[dict[str, str]]
    warnings: list[str]
    confirm_text: str = "XOÁ"
    requires_step_up: bool


class DeleteMeIn(BaseModel):
    confirm: str = Field(max_length=16)
