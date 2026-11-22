"""/venues (F07 core, read-only catalogue; booking is P1)."""

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Query

from app.core.deps import DbSession, Onboarded
from app.core.pagination import Page, PageParams, page_params
from app.schemas.venue import VenueDetailOut, VenueOut
from app.services.venues.service import VenueService, parse_near

router = APIRouter(prefix="/venues", tags=["venues"])


@router.get("", response_model=Page[VenueOut])
async def search_venues(
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    near: Annotated[str | None, Query(max_length=64, description="lat,lng")] = None,
    radius_m: Annotated[int | None, Query(ge=1, le=1_000_000)] = None,
    q: Annotated[str | None, Query(max_length=100)] = None,
) -> Page[VenueOut]:
    return await VenueService(db).search(
        page, near=parse_near(near) if near else None, radius_m=radius_m, q=q
    )


@router.get("/{venue_id}", response_model=VenueDetailOut)
async def get_venue(venue_id: uuid.UUID, auth: Onboarded, db: DbSession) -> VenueDetailOut:
    return await VenueService(db).get(venue_id)
