"""F07 booking (UC-07-03…05, 07, 08): quote, hold / confirm / cancel, my bookings, saved venues,
club fixed holds, open sessions nearby, venue CSV import."""

import uuid
from datetime import date
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Header, Query, Request, status

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.api.v1.endpoints.venues import location
from app.core.deps import DbSession, Onboarded, StepUpToken
from app.core.idempotency import Idempotency
from app.core.pagination import Page, PageParams, page_params
from app.schemas.booking import (
    BookingCreate,
    BookingGroupOut,
    BookingOut,
    CourtHoldCreate,
    CourtHoldCreateOut,
    CourtHoldOut,
    ImportReport,
    OpenSessionOut,
    QuoteIn,
    QuoteOut,
)
from app.schemas.venue import VenueOut
from app.services.rbac.step_up import StepUpService
from app.services.venues.admin_import import import_csv
from app.services.venues.booking import BookingService
from app.services.venues.court_holds import CourtHoldService
from app.services.venues.explore import OpenSessionService, When
from app.services.venues.reviews import BookmarkService
from app.services.venues.service import VenueService

router = APIRouter(tags=["bookings"])

IdemKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]


def hold_purpose(club_id: uuid.UUID) -> str:
    """Step-up purpose for ``venue.hold.manage`` (F04 §2.2: L1)."""
    return f"court_hold.manage:{club_id}"


# --------------------------------------------------------------------- bookings
@router.post("/bookings/quote", response_model=QuoteOut)
async def quote(body: QuoteIn, auth: Onboarded, db: DbSession) -> QuoteOut:
    return await BookingService(db).quote(body)


@router.post("/bookings", response_model=BookingGroupOut, status_code=status.HTTP_201_CREATED)
async def create_booking(
    body: BookingCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> object:
    idem = await Idempotency.begin(db, auth.user.id, idempotency_key, request, body)
    if idem.replay is not None:
        return idem.replay
    out = await BookingService(db).create(auth.user.id, body)
    await idem.store(201, out)
    await db.commit()
    return out


@router.get("/bookings/{booking_id}", response_model=BookingGroupOut)
async def get_booking(booking_id: uuid.UUID, auth: Onboarded, db: DbSession) -> BookingGroupOut:
    return await BookingService(db).get(booking_id, auth.user.id)


@router.post("/bookings/{booking_id}/confirm", response_model=BookingGroupOut)
async def confirm_booking(booking_id: uuid.UUID, auth: Onboarded, db: DbSession) -> BookingGroupOut:
    out = await BookingService(db).confirm(booking_id, auth.user.id)
    await db.commit()
    return out


@router.delete("/bookings/{booking_id}", response_model=BookingGroupOut)
async def cancel_booking(booking_id: uuid.UUID, auth: Onboarded, db: DbSession) -> BookingGroupOut:
    out = await BookingService(db).cancel(booking_id, auth.user.id)
    await db.commit()
    return out


@router.get("/me/bookings", response_model=list[BookingOut])
async def my_bookings(
    auth: Onboarded,
    db: DbSession,
    status_: Annotated[
        Literal["held", "confirmed", "cancelled", "expired", "upcoming", "past"] | None,
        Query(alias="status"),
    ] = None,
) -> list[BookingOut]:
    out = await BookingService(db).list_mine(auth.user.id, status_)
    await db.commit()  # lazy expiry of my lapsed holds
    return out


@router.get("/me/venue-bookmarks", response_model=Page[VenueOut])
async def my_bookmarks(
    auth: Onboarded, db: DbSession, page: Annotated[PageParams, Depends(page_params)]
) -> Page[VenueOut]:
    ids = await BookmarkService(db).ids(auth.user.id)
    if not ids:
        return Page[VenueOut](items=[])
    return await VenueService(db).search(page, ids=ids)


# ------------------------------------------------------------------ court holds
@router.get("/clubs/{club_id}/court-holds", response_model=list[CourtHoldOut])
async def list_court_holds(
    club_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> list[CourtHoldOut]:
    return await CourtHoldService(db).list_holds(club_id, auth.user.id)


@router.post(
    "/clubs/{club_id}/court-holds",
    response_model=CourtHoldCreateOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_court_hold(
    club_id: uuid.UUID,
    body: CourtHoldCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    otp: Otp,
    step_up_token: StepUpToken = None,
) -> CourtHoldCreateOut:
    svc = CourtHoldService(db)
    (await svc.perms.context(club_id, auth.user.id)).require("venue.hold.manage")
    ch = await StepUpService(db, otp).consume(auth.user, hold_purpose(club_id), step_up_token)
    actor = actor_of(request, auth)
    actor.auth_method, actor.step_up_id = "otp", ch.id
    out = await svc.create(club_id, auth.user.id, body, actor)
    await db.commit()
    return out


@router.delete("/clubs/{club_id}/court-holds/{hold_id}", response_model=CourtHoldOut)
async def end_court_hold(
    club_id: uuid.UUID,
    hold_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    otp: Otp,
    from_: Annotated[date | None, Query(alias="from")] = None,
    step_up_token: StepUpToken = None,
) -> CourtHoldOut:
    svc = CourtHoldService(db)
    (await svc.perms.context(club_id, auth.user.id)).require("venue.hold.manage")
    ch = await StepUpService(db, otp).consume(auth.user, hold_purpose(club_id), step_up_token)
    actor = actor_of(request, auth)
    actor.auth_method, actor.step_up_id = "otp", ch.id
    out = await svc.end(club_id, hold_id, auth.user.id, from_, actor)
    await db.commit()
    return out


# ---------------------------------------------------------------- open sessions
@router.get("/explore/open-sessions", response_model=Page[OpenSessionOut])
async def open_sessions(
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    near: Annotated[str | None, Query(max_length=64)] = None,
    lat: float | None = None,
    lng: float | None = None,
    radius_m: Annotated[int | None, Query(ge=1, le=1_000_000)] = None,
    when: When = "any",
    fits_my_elo: bool = False,
) -> Page[OpenSessionOut]:
    return await OpenSessionService(db).search(
        auth.user.id,
        page,
        near=location(near, lat, lng),
        radius_m=radius_m,
        when=when,
        fits_my_elo=fits_my_elo,
    )


# ------------------------------------------------------------------------ admin
@router.post("/admin/venues/import", response_model=ImportReport)
async def import_venues(
    request: Request, auth: Onboarded, db: DbSession, dry_run: bool = True
) -> ImportReport:
    """Body: the CSV file itself (``text/csv``) or multipart field ``file``."""
    ctype = request.headers.get("content-type", "")
    if ctype.startswith("multipart/"):
        form = await request.form()
        f = form.get("file")
        raw = await f.read() if f is not None and not isinstance(f, str) else (f or "").encode()
    else:
        raw = await request.body()
    report = await import_csv(db, auth.user, raw.decode("utf-8", errors="replace"), dry_run)
    if not dry_run:
        await db.commit()
    return report
