"""/clubs, /me/clubs, join requests and direct invitations (F03 §7)."""

import uuid
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Header, Query, Request, status
from fastapi.responses import JSONResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.deps import (
    CurrentAuth,
    DbSession,
    Onboarded,
    RedisDep,
    client_meta,
    get_current_auth,
)
from app.core.errors import AppError
from app.core.idempotency import Idempotency
from app.core.pagination import Page, PageParams, page_params
from app.schemas.club import (
    ClubCreate,
    ClubCreatedOut,
    ClubDiscoverItem,
    ClubOut,
    ClubPatch,
    ClubPublicOut,
    ClubSuggestionsOut,
    DiscoverSlot,
    InvitationAcceptOut,
    InvitationIn,
    InvitationOut,
    JoinRequestDecisionOut,
    JoinRequestIn,
    JoinRequestOut,
    JoinResultOut,
    MyClubRequestsOut,
    MyClubsOut,
    PrimaryClubPut,
    RejectIn,
    SchedulesPut,
)
from app.services.clubs.discovery import ClubDiscoveryService
from app.services.clubs.join import JoinService
from app.services.clubs.service import ClubService
from app.services.rbac.audit import AuditActor
from app.services.venues.service import parse_near

router = APIRouter(tags=["clubs"])
_optional_bearer = HTTPBearer(auto_error=False)
IfMatch = Annotated[str | None, Header(alias="If-Match", max_length=64)]
IdempotencyKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]


def actor_of(request: Request, auth: CurrentAuth) -> AuditActor:
    ip, ua = client_meta(request)
    return AuditActor(auth.user.id, ip=ip, device=ua)


async def optional_auth(
    db: DbSession,
    redis: RedisDep,
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_optional_bearer)],
) -> CurrentAuth | None:
    if creds is None:
        return None
    try:
        return await get_current_auth(db, redis, creds)
    except AppError:
        return None  # public page: a stale token just means "anonymous"


# ------------------------------------------------------------------ my clubs
@router.get("/me/clubs", response_model=MyClubsOut)
async def my_clubs(
    auth: Onboarded,
    db: DbSession,
    group: Annotated[Literal["managed", "joined"] | None, Query()] = None,
) -> MyClubsOut:
    res = await ClubService(db).my_clubs(auth.user.id, group)
    await db.commit()  # lazily-created current season on fresh databases
    return res


@router.put("/me/primary-club", response_model=MyClubsOut)
async def set_primary_club(body: PrimaryClubPut, auth: Onboarded, db: DbSession) -> MyClubsOut:
    res = await ClubService(db).set_primary(auth.user.id, body.club_id)
    await db.commit()
    return res


@router.get("/me/club-requests", response_model=MyClubRequestsOut)
async def my_club_requests(auth: Onboarded, db: DbSession) -> MyClubRequestsOut:
    return await ClubService(db).my_requests(auth.user.id)


# --------------------------------------------------------------------- clubs
@router.post("/clubs", response_model=ClubCreatedOut, status_code=status.HTTP_201_CREATED)
async def create_club(
    body: ClubCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdempotencyKey = None,
) -> ClubCreatedOut | JSONResponse:
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, body.model_dump(mode="json"), required=False
    )
    if idem.replay is not None:
        return idem.replay
    res = await ClubService(db).create(auth.user.id, body, actor_of(request, auth))
    await idem.store(201, res.model_dump(mode="json"))
    await db.commit()
    return res


# Declared before /clubs/{club_id} so "search" / "suggestions" are not parsed as a club id.
@router.get("/clubs/search", response_model=Page[ClubDiscoverItem])
async def search_clubs(
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    q: Annotated[str | None, Query(max_length=60, description="Tên CLB, bỏ dấu")] = None,
    near: Annotated[str | None, Query(max_length=64, description="lat,lng")] = None,
    near_only: Annotated[
        bool, Query(description="Chip 'Gần tôi': chỉ CLB có sân nhà ≤ 6 km (cần near)")
    ] = False,
    elo: Annotated[
        int | None, Query(ge=0, le=4000, description="Chip 'Cùng trình độ': Elo TB CLB trong ±150")
    ] = None,
    slot: Annotated[DiscoverSlot | None, Query(description="early|noon|evening|weekend")] = None,
    mode: Annotated[Literal["open", "approval"] | None, Query()] = None,
) -> Page[ClubDiscoverItem]:
    """UC-03-03: listed, non invite-only clubs ranked by BR-03-06 match score."""
    res = await ClubDiscoveryService(db).search(
        auth.user.id,
        page,
        q=q,
        near=parse_near(near) if near else None,
        near_only=near_only,
        elo=elo,
        slot=slot,
        mode=mode,
    )
    await db.commit()  # lazily-created current season on fresh databases
    return res


@router.get("/clubs/suggestions", response_model=ClubSuggestionsOut)
async def club_suggestions(
    auth: Onboarded,
    db: DbSession,
    context: Annotated[Literal["onboarding", "home"], Query()] = "onboarding",
    near: Annotated[str | None, Query(max_length=64, description="lat,lng")] = None,
) -> ClubSuggestionsOut:
    """UC-01-05: up to 5 clubs I am not a member of, best match first (BR-03-06)."""
    res = await ClubDiscoveryService(db).suggestions(
        auth.user.id, near=parse_near(near) if near else None
    )
    await db.commit()
    return res


@router.get("/clubs/{club_id}", response_model=ClubOut)
async def get_club(club_id: uuid.UUID, auth: Onboarded, db: DbSession) -> ClubOut:
    res = await ClubService(db).detail(club_id, auth.user.id)
    await db.commit()
    return res


@router.get("/clubs/{club_id}/public", response_model=ClubPublicOut)
async def get_club_public(
    club_id: uuid.UUID,
    db: DbSession,
    auth: Annotated[CurrentAuth | None, Depends(optional_auth)],
) -> ClubPublicOut:
    res = await ClubService(db).public(club_id, auth.user.id if auth else None)
    await db.commit()
    return res


@router.patch("/clubs/{club_id}", response_model=ClubOut)
async def patch_club(
    club_id: uuid.UUID,
    body: ClubPatch,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    if_match: IfMatch = None,
) -> ClubOut:
    res = await ClubService(db).update(
        club_id, auth.user.id, body, if_match, actor_of(request, auth)
    )
    await db.commit()
    return res


@router.put("/clubs/{club_id}/schedules", response_model=ClubOut)
async def put_schedules(
    club_id: uuid.UUID,
    body: SchedulesPut,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    if_match: IfMatch = None,
) -> ClubOut:
    res = await ClubService(db).put_schedules(
        club_id, auth.user.id, body.schedules, if_match, actor_of(request, auth)
    )
    await db.commit()
    return res


# ------------------------------------------------------------- join requests
@router.post(
    "/clubs/{club_id}/join-requests",
    response_model=JoinResultOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_join_request(
    club_id: uuid.UUID, body: JoinRequestIn, auth: Onboarded, db: DbSession, request: Request
) -> JoinResultOut:
    res = await JoinService(db).request(club_id, auth.user.id, body, actor_of(request, auth))
    await db.commit()
    return res


@router.get("/clubs/{club_id}/join-requests", response_model=list[JoinRequestOut])
async def list_join_requests(
    club_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    status_: Annotated[
        Literal["pending", "approved", "rejected", "withdrawn", "expired"],
        Query(alias="status"),
    ] = "pending",
) -> list[JoinRequestOut]:
    res = await JoinService(db).list_requests(club_id, auth.user.id, status_)
    await db.commit()
    return res


@router.post(
    "/clubs/{club_id}/join-requests/{request_id}:approve", response_model=JoinRequestDecisionOut
)
async def approve_join_request(
    club_id: uuid.UUID, request_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> JoinRequestDecisionOut:
    res = await JoinService(db).approve(club_id, request_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return res


@router.post(
    "/clubs/{club_id}/join-requests/{request_id}:reject", response_model=JoinRequestDecisionOut
)
async def reject_join_request(
    club_id: uuid.UUID,
    request_id: uuid.UUID,
    body: RejectIn,
    auth: Onboarded,
    db: DbSession,
    request: Request,
) -> JoinRequestDecisionOut:
    res = await JoinService(db).reject(
        club_id, request_id, auth.user.id, body, actor_of(request, auth)
    )
    await db.commit()
    return res


@router.post("/join-requests/{request_id}:withdraw", response_model=JoinRequestOut)
async def withdraw_join_request(
    request_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> JoinRequestOut:
    res = await JoinService(db).withdraw(request_id, auth.user.id)
    await db.commit()
    return res


# --------------------------------------------------------- direct invitations
@router.post(
    "/clubs/{club_id}/invitations",
    response_model=InvitationOut,
    status_code=status.HTTP_201_CREATED,
)
async def invite_member(
    club_id: uuid.UUID, body: InvitationIn, auth: Onboarded, db: DbSession, request: Request
) -> InvitationOut:
    res = await JoinService(db).invite(club_id, auth.user.id, body, actor_of(request, auth))
    await db.commit()
    return res


@router.post("/club-invitations/{invitation_id}:accept", response_model=InvitationAcceptOut)
async def accept_invitation(
    invitation_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> InvitationAcceptOut:
    res = await JoinService(db).accept(invitation_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return res


@router.post("/club-invitations/{invitation_id}:decline", response_model=InvitationOut)
async def decline_invitation(
    invitation_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> InvitationOut:
    res = await JoinService(db).decline(invitation_id, auth.user.id)
    await db.commit()
    return res
