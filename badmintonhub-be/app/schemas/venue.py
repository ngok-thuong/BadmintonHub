import uuid
from typing import Any

from pydantic import BaseModel


class CourtOut(BaseModel):
    id: uuid.UUID
    name: str
    surface: str
    active: bool


class VenueOut(BaseModel):
    id: uuid.UUID
    name: str
    address: str
    district_code: str | None
    lat: float
    lng: float
    open_hours: dict[str, Any] | None
    amenities: list[str]
    phone: str | None
    rating_avg: float | None
    review_count: int
    is_partner: bool
    price_regular: int | None
    price_peak: int | None
    court_count: int
    # Only when ``near`` is given; rounded to 100 m (BR-07-02).
    distance_m: int | None = None
    # BR-07-03, partner venues only.
    free_courts_tonight: int | None = None


class PriceRuleOut(BaseModel):
    start_time: str
    end_time: str
    price_per_hour: int
    is_peak: bool


class ClubHoldBadge(BaseModel):
    club_id: uuid.UUID
    club_name: str
    courts: list[str]
    weekdays: list[int]
    start_time: str
    end_time: str


class VenueDetailOut(VenueOut):
    courts: list[CourtOut]
    pricing_today: list[PriceRuleOut] = []
    club_holds: list[ClubHoldBadge] = []
    bookmarked: bool = False
