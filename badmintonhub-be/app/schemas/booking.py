"""F07 booking, court holds, reviews, open sessions (F07-venues-booking.md §7)."""

import uuid
from datetime import date, datetime, time
from typing import Any, Literal

from pydantic import AwareDatetime, BaseModel, Field

from app.schemas.session import SessionOut

SlotStatus = Literal["free", "booked", "club_hold", "past"]


# ------------------------------------------------------------------ availability
class SlotOut(BaseModel):
    start_at: datetime
    end_at: datetime
    status: SlotStatus
    is_peak: bool
    price: int
    # My own live hold / booking on this slot (still "booked" for everybody else).
    mine: bool = False
    booking_id: uuid.UUID | None = None
    # club_hold: "Smashers Q7 · giữ cố định"
    label: str | None = None


class CourtSlotsOut(BaseModel):
    court_id: uuid.UUID
    name: str
    slots: list[SlotOut]


class AvailabilityDayOut(BaseModel):
    date: date
    open: str
    close: str
    free_count: int
    courts: list[CourtSlotsOut]


class AvailabilityOut(BaseModel):
    venue_id: uuid.UUID
    server_now: datetime
    slot_minutes: int = 30
    hold_minutes: int
    days: list[AvailabilityDayOut]


# ------------------------------------------------------------------------ quote
class BookingItemIn(BaseModel):
    court_id: uuid.UUID
    start_at: AwareDatetime
    end_at: AwareDatetime


class QuoteIn(BaseModel):
    items: list[BookingItemIn] = Field(min_length=1, max_length=4)
    club_id: uuid.UUID | None = None


class SlotPriceOut(BaseModel):
    start_at: datetime
    is_peak: bool
    price: int


class QuoteItemOut(BaseModel):
    court_id: uuid.UUID
    court_name: str
    start_at: datetime
    end_at: datetime
    minutes: int
    peak_minutes: int
    price: int
    slots: list[SlotPriceOut]


class QuoteOut(BaseModel):
    venue_id: uuid.UUID
    items: list[QuoteItemOut]
    price_total: int
    valid_until: datetime


class BookingCreate(QuoteIn):
    # The total the user saw (POST /bookings/quote): a different price answers PRICE_CHANGED.
    expected_total: int | None = Field(default=None, ge=0)


# --------------------------------------------------------------------- bookings
class BookingOut(BaseModel):
    id: uuid.UUID
    group_id: uuid.UUID
    venue_id: uuid.UUID
    venue_name: str
    court_id: uuid.UUID
    court_name: str
    start_at: datetime
    end_at: datetime
    status: str
    booked_by: uuid.UUID
    club_id: uuid.UUID | None
    club_name: str | None
    session_id: uuid.UUID | None
    club_court_hold_id: uuid.UUID | None
    price_base: int
    discount_pct: int
    discount_amount: int
    price_total: int
    hold_expires_at: datetime | None
    created_at: datetime


class BookingGroupOut(BaseModel):
    group_id: uuid.UUID
    status: str
    price_total: int
    hold_expires_at: datetime | None
    server_now: datetime
    items: list[BookingOut]


# ------------------------------------------------------------------ court holds
class CourtHoldCreate(BaseModel):
    venue_id: uuid.UUID | None = None
    court_ids: list[uuid.UUID] = Field(min_length=1, max_length=6)
    weekday: int = Field(ge=1, le=7, description="ISO: 1 = Thứ 2 … 7 = Chủ nhật")
    start_time: time
    end_time: time
    valid_from: date
    valid_to: date
    skip_conflicts: bool = False


class CourtHoldOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID
    club_name: str
    venue_id: uuid.UUID
    venue_name: str
    court_id: uuid.UUID
    court_name: str
    weekday: int
    start_time: str
    end_time: str
    discount_pct: int
    valid_from: date
    valid_to: date
    status: str
    price_base: int
    price_per_session: int
    upcoming_bookings: int
    next_date: date | None


class CourtHoldCreateOut(BaseModel):
    holds: list[CourtHoldOut]
    bookings_created: int
    skipped: list[dict[str, Any]]


# ---------------------------------------------------------------------- reviews
class ReviewIn(BaseModel):
    stars: int
    body: str | None = Field(default=None, max_length=1000)
    tags: list[str] = Field(default_factory=list, max_length=8)


class ReviewAuthor(BaseModel):
    id: uuid.UUID
    display_name: str | None
    avatar_url: str | None
    rating: int | None
    tier: str | None


class ReviewOut(BaseModel):
    id: uuid.UUID
    venue_id: uuid.UUID
    author: ReviewAuthor
    stars: int
    body: str | None
    tags: list[str]
    checkins_here: int
    created_at: datetime
    updated_at: datetime


class TagCount(BaseModel):
    tag: str
    count: int


class ReviewSummary(BaseModel):
    rating_avg: float | None
    review_count: int
    distribution: dict[str, int]
    tags: list[TagCount]


class ReviewPage(BaseModel):
    items: list[ReviewOut]
    next_cursor: str | None = None
    summary: ReviewSummary
    mine: ReviewOut | None = None
    can_review: bool = False


class ReviewSavedOut(BaseModel):
    review: ReviewOut
    summary: ReviewSummary


# ---------------------------------------------------------------- open sessions
class OpenSessionOut(SessionOut):
    distance_m: int | None = None
    fits_my_elo: bool = True


# ----------------------------------------------------------------- admin import
class ImportRowError(BaseModel):
    row: int
    field: str
    code: str
    message: str


class ImportReport(BaseModel):
    dry_run: bool
    rows: int
    valid: int
    created: int = 0
    updated: int = 0
    errors: list[ImportRowError]
