"""Sessions API schemas (F05 §7)."""

import uuid
from datetime import date, datetime
from typing import Annotated, Literal

from pydantic import AwareDatetime, BaseModel, Field, model_validator

from app.models.enums import Audience, CostSplit, EventType, ExpenseCategory, RegistrationStatus

Elo = Annotated[int, Field(ge=800, le=2400)]
Money = Annotated[int, Field(ge=0, le=1_000_000_000)]


class ExpenseIn(BaseModel):
    category: ExpenseCategory
    label: str = Field(min_length=1, max_length=80)
    amount: Money


class ExpenseOut(ExpenseIn):
    id: uuid.UUID


def _check_elo(lo: int | None, hi: int | None) -> None:
    if lo is not None and hi is not None and lo > hi:
        raise ValueError("elo_min phải nhỏ hơn hoặc bằng elo_max")


class SessionCreate(BaseModel):
    title: str = Field(min_length=1, max_length=60)
    venue_id: uuid.UUID
    court_ids: list[uuid.UUID] = Field(min_length=1, max_length=12)
    start_at: AwareDatetime
    end_at: AwareDatetime
    capacity: int = Field(default=8, ge=2, le=24)
    audience: Audience = "club_members"
    elo_min: Elo | None = None
    elo_max: Elo | None = None
    allow_waitlist: bool = True
    waitlist_max: int = Field(default=4, ge=0, le=4)
    guests_need_approval: bool = False
    shuttle_type: str | None = Field(default=None, max_length=40)
    fund_subsidy: Money = 0
    cost_split: CostSplit = "equal_checked_in"
    fixed_fee: Money | None = None
    registration_closes_at: AwareDatetime | None = None
    cancel_free_hours: Literal[2, 4, 12, 24] | None = None
    ranked_default: bool = True
    event_types: list[EventType] = Field(default_factory=list)
    notes: str | None = Field(default=None, max_length=500)
    expenses: list[ExpenseIn] = Field(default_factory=list, max_length=30)
    # BR-05-04: FREQ=WEEKLY;BYDAY=TH[;UNTIL=…|;COUNT=…]
    rrule: str | None = Field(default=None, max_length=200)
    # F07 UC-07-04: holds (POST /bookings) this session is created from → confirmed.
    booking_ids: list[uuid.UUID] = Field(default_factory=list, max_length=4)

    @model_validator(mode="after")
    def _ranges(self) -> "SessionCreate":
        _check_elo(self.elo_min, self.elo_max)
        return self


class SessionPatch(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=60)
    venue_id: uuid.UUID | None = None
    court_ids: list[uuid.UUID] | None = Field(default=None, min_length=1, max_length=12)
    start_at: AwareDatetime | None = None
    end_at: AwareDatetime | None = None
    capacity: int | None = Field(default=None, ge=2, le=24)
    audience: Audience | None = None
    elo_min: Elo | None = None
    elo_max: Elo | None = None
    allow_waitlist: bool | None = None
    waitlist_max: int | None = Field(default=None, ge=0, le=4)
    guests_need_approval: bool | None = None
    shuttle_type: str | None = Field(default=None, max_length=40)
    cost_split: CostSplit | None = None
    fixed_fee: Money | None = None
    registration_closes_at: AwareDatetime | None = None
    cancel_free_hours: Literal[2, 4, 12, 24] | None = None
    ranked_default: bool | None = None
    event_types: list[EventType] | None = None
    notes: str | None = Field(default=None, max_length=500)


class SessionCancelIn(BaseModel):
    reason: str = Field(min_length=2, max_length=300)


class VenueBrief(BaseModel):
    id: uuid.UUID
    name: str
    address: str
    district_code: str | None


class CourtBrief(BaseModel):
    id: uuid.UUID
    name: str


class RegistrationOut(BaseModel):
    id: uuid.UUID
    session_id: uuid.UUID
    user_id: uuid.UUID | None
    display_name: str | None
    # BR-05-14: only filled for viewers who are members of the club.
    full_name: str | None = None
    avatar_key: str | None = None
    rating: int | None = None
    guest_name: str | None
    is_guest: bool
    status: RegistrationStatus
    slot_no: int | None
    waitlist_pos: int | None
    source: str
    checked_in_at: datetime | None
    check_in_method: str | None
    cancelled_at: datetime | None
    cancel_fee_waived: bool
    promoted_at: datetime | None
    created_at: datetime


class SessionOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID | None
    club_name: str | None
    series_id: uuid.UUID | None
    occurrence_date: date | None
    created_by: uuid.UUID
    title: str
    venue: VenueBrief | None
    courts: list[CourtBrief]
    start_at: datetime
    end_at: datetime
    capacity: int
    audience: Audience
    elo_min: int | None
    elo_max: int | None
    allow_waitlist: bool
    waitlist_max: int
    guests_need_approval: bool
    shuttle_type: str | None
    fund_subsidy: int
    cost_split: CostSplit
    fixed_fee: int | None
    registration_closes_at: datetime | None
    cancel_free_hours: int
    cancel_free_until: datetime
    status: str
    cancel_reason: str | None
    ranked_default: bool
    event_types: list[str]
    notes: str | None
    version: int
    registered_count: int
    checked_in_count: int
    waitlist_count: int
    pending_count: int
    slots_left: int
    expenses_total: int
    # BR-05-23: always an estimate before settlement (per capacity).
    est_fee_per_head: int | None
    my_registration: RegistrationOut | None = None


class SessionDetailOut(SessionOut):
    expenses: list[ExpenseOut]


class RegistrationCreate(BaseModel):
    """Self registration (empty body) or, with ``session.roster.manage``, adding someone else
    (``user_id``) or a guest without an account (``guest_name``)."""

    user_id: uuid.UUID | None = None
    guest_name: str | None = Field(default=None, min_length=2, max_length=50)
    override_reason: str | None = Field(default=None, min_length=2, max_length=300)

    @model_validator(mode="after")
    def _one(self) -> "RegistrationCreate":
        if self.user_id is not None and self.guest_name is not None:
            raise ValueError("Chỉ chọn user_id hoặc guest_name")
        return self


class RegistrationRemoveIn(BaseModel):
    reason: str | None = Field(default=None, max_length=300)


class RegistrationPatch(BaseModel):
    status: Literal["checked_in", "no_show"] | None = None
    cancel_fee_waived: bool | None = None


class CheckInIn(BaseModel):
    method: Literal["manual", "qr", "geo"]
    token: str | None = Field(default=None, max_length=64)
    lat: float | None = Field(default=None, ge=-90, le=90)
    lng: float | None = Field(default=None, ge=-180, le=180)
    accuracy_m: float | None = Field(default=None, ge=0)


class CheckInQrOut(BaseModel):
    token: str
    payload: str
    rotate_s: int
    expires_at: datetime


class CheckInOut(BaseModel):
    registration: RegistrationOut
    already: bool
    distance_m: int | None = None


class ExpensesPut(BaseModel):
    items: list[ExpenseIn] = Field(max_length=30)
    fund_subsidy: Money = 0
    cost_split: CostSplit | None = None
    fixed_fee: Money | None = None
    version: int | None = None


class SettlementPreviewOut(BaseModel):
    total: int
    subsidy: int
    net: int
    cost_split: CostSplit
    # capacity_estimate (before anyone checked in) | checked_in | registered
    basis: Literal["capacity_estimate", "checked_in", "registered"]
    estimated: bool
    chargeable_count: int
    per_head: int
    collected: int
    remainder_to_fund: int
    fund_covers: int
    items: list[ExpenseOut]
