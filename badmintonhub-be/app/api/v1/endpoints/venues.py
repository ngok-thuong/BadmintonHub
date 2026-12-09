"""/venues (F07 §7.1): search, detail, availability grid, reviews, open sessions, bookmark."""

import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Response, status

from app.core.deps import DbSession, Onboarded
from app.core.errors import validation_error
from app.core.pagination import Page, PageParams, page_params
from app.schemas.booking import (
    AvailabilityOut,
    OpenSessionOut,
    ReviewIn,
    ReviewPage,
    ReviewSavedOut,
)
from app.schemas.venue import VenueDetailOut, VenueOut
from app.services.venues.booking import MAX_DAYS, BookingService
from app.services.venues.explore import OpenSessionService
from app.services.venues.reviews import BookmarkService, ReviewService
from app.services.venues.service import VenueService, parse_near

router = APIRouter(prefix="/venues", tags=["venues"])


def location(near: str | None, lat: float | None, lng: float | None) -> tuple[float, float] | None:
    """``near=lat,lng`` (app) or ``lat`` + ``lng`` (F07 spec)."""
    if near:
        return parse_near(near)
    if lat is None and lng is None:
        return None
    if lat is None or lng is None or not (-90 <= lat <= 90 and -180 <= lng <= 180):
        raise validation_error("lat", "Cần cả lat và lng hợp lệ.")
    return lat, lng


@router.get("", response_model=Page[VenueOut])
async def search_venues(
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    near: Annotated[str | None, Query(max_length=64, description="lat,lng")] = None,
    lat: float | None = None,
    lng: float | None = None,
    radius_m: Annotated[int | None, Query(ge=1, le=1_000_000)] = None,
    q: Annotated[str | None, Query(max_length=100)] = None,
    max_price: Annotated[int | None, Query(ge=0)] = None,
    min_rating: Annotated[float | None, Query(ge=0, le=5)] = None,
    amenities: Annotated[str | None, Query(max_length=200, description="a,b")] = None,
    available: Annotated[str | None, Query(pattern="^tonight$")] = None,
    sort: Annotated[str | None, Query(pattern="^(distance|name)$")] = None,
) -> Page[VenueOut]:
    return await VenueService(db).search(
        page,
        near=location(near, lat, lng),
        radius_m=radius_m,
        q=q,
        max_price=max_price,
        min_rating=min_rating,
        amenities=[a for a in (amenities or "").split(",") if a.strip()],
        available_tonight=available == "tonight",
        sort=sort,
    )


@router.get("/{venue_id}", response_model=VenueDetailOut)
async def get_venue(venue_id: uuid.UUID, auth: Onboarded, db: DbSession) -> VenueDetailOut:
    return await VenueService(db).get(venue_id, auth.user.id)


@router.get("/{venue_id}/availability", response_model=AvailabilityOut)
async def availability(
    venue_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    date_: Annotated[date | None, Query(alias="date")] = None,
    days: Annotated[int, Query(ge=1, le=MAX_DAYS)] = 1,
) -> AvailabilityOut:
    return await BookingService(db).availability(venue_id, auth.user.id, date_, days)


@router.get("/{venue_id}/open-sessions", response_model=Page[OpenSessionOut])
async def venue_open_sessions(
    venue_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    fits_my_elo: bool = False,
) -> Page[OpenSessionOut]:
    return await OpenSessionService(db).search(
        auth.user.id, page, venue_id=venue_id, fits_my_elo=fits_my_elo
    )


# ---------------------------------------------------------------------- reviews
@router.get("/{venue_id}/reviews", response_model=ReviewPage)
async def list_reviews(
    venue_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
) -> ReviewPage:
    return await ReviewService(db).page(venue_id, auth.user.id, page)


@router.put("/{venue_id}/reviews/me", response_model=ReviewSavedOut)
async def put_my_review(
    venue_id: uuid.UUID, body: ReviewIn, auth: Onboarded, db: DbSession, response: Response
) -> ReviewSavedOut:
    out, created = await ReviewService(db).put(venue_id, auth.user.id, body)
    await db.commit()
    if created:
        response.status_code = status.HTTP_201_CREATED
    return out


@router.delete("/{venue_id}/reviews/me", status_code=status.HTTP_204_NO_CONTENT)
async def delete_my_review(venue_id: uuid.UUID, auth: Onboarded, db: DbSession) -> Response:
    await ReviewService(db).delete(venue_id, auth.user.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# --------------------------------------------------------------------- bookmark
@router.post("/{venue_id}/bookmark", status_code=status.HTTP_204_NO_CONTENT)
async def bookmark(venue_id: uuid.UUID, auth: Onboarded, db: DbSession) -> Response:
    await BookmarkService(db).add(venue_id, auth.user.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete("/{venue_id}/bookmark", status_code=status.HTTP_204_NO_CONTENT)
async def unbookmark(venue_id: uuid.UUID, auth: Onboarded, db: DbSession) -> Response:
    await BookmarkService(db).remove(venue_id, auth.user.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
