"""Invite codes / QR (F10 §7): session + club codes, settings, public preview, accept."""

import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, Header, Query, Request, Response, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.api.v1.endpoints.sessions import actor_of
from app.core.deps import DbSession, Onboarded, RedisDep, client_meta, get_current_auth
from app.core.errors import AppError
from app.core.idempotency import Idempotency
from app.models import User
from app.schemas.invite import (
    ClubInviteCreate,
    InviteAcceptIn,
    InviteAcceptOut,
    InviteOut,
    InvitePatch,
    InvitePreviewOut,
    SessionInviteCreate,
)
from app.services.invites.service import InviteService

router = APIRouter(tags=["invites"])
_bearer = HTTPBearer(auto_error=False)
IdemKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]


async def optional_user(
    db: DbSession,
    redis: RedisDep,
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
) -> User | None:
    """The preview is public; a valid bearer only fills ``me``."""
    if creds is None:
        return None
    try:
        return (await get_current_auth(db, redis, creds)).user
    except AppError:
        return None


# -------------------------------------------------------------- session codes
@router.get("/sessions/{session_id}/invite", response_model=InviteOut)
async def get_session_invite(
    session_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    on: Annotated[date | None, Query(alias="date")] = None,
) -> InviteOut:
    svc = InviteService(db)
    inv = await svc.session_invite(session_id, auth.user.id, on)
    out = await svc.out(inv)
    await db.commit()  # a legacy session may just have received its code (UC-10-01 A1)
    return out


@router.post(
    "/sessions/{session_id}/invites", response_model=InviteOut, status_code=status.HTTP_201_CREATED
)
async def create_session_invite(
    session_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    body: SessionInviteCreate | None = None,
) -> InviteOut:
    svc = InviteService(db)
    inv = await svc.new_session_invite(
        session_id, auth.user.id, body.occurrence_date if body else None, actor_of(auth, request)
    )
    out = await svc.out(inv)
    await db.commit()
    return out


# ----------------------------------------------------------------- club codes
@router.get("/clubs/{club_id}/invite", response_model=InviteOut)
async def get_club_invite(
    club_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> InviteOut:
    svc = InviteService(db)
    inv = await svc.club_invite(club_id, auth.user.id, actor_of(auth, request))
    out = await svc.out(inv)
    await db.commit()
    return out


@router.post(
    "/clubs/{club_id}/invites", response_model=InviteOut, status_code=status.HTTP_201_CREATED
)
async def create_club_invite(
    club_id: uuid.UUID,
    body: ClubInviteCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
) -> InviteOut:
    svc = InviteService(db)
    inv = await svc.new_club_invite(club_id, auth.user.id, body, actor_of(auth, request))
    out = await svc.out(inv)
    await db.commit()
    return out


# ------------------------------------------------------------ manage a code
@router.patch("/invites/{invite_id}", response_model=InviteOut)
async def patch_invite(
    invite_id: uuid.UUID, body: InvitePatch, auth: Onboarded, db: DbSession, request: Request
) -> InviteOut:
    svc = InviteService(db)
    inv = await svc.patch(invite_id, auth.user.id, body, actor_of(auth, request))
    out = await svc.out(inv)
    await db.commit()
    return out


@router.post("/invites/{invite_id}:regenerate", response_model=InviteOut)
async def regenerate_invite(
    invite_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> InviteOut:
    svc = InviteService(db)
    inv = await svc.regenerate(invite_id, auth.user.id, actor_of(auth, request))
    out = await svc.out(inv)
    await db.commit()
    return out


@router.delete("/invites/{invite_id}", status_code=status.HTTP_204_NO_CONTENT)
async def revoke_invite(
    invite_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> Response:
    await InviteService(db).revoke(invite_id, auth.user.id, actor_of(auth, request))
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ------------------------------------------------------------ public + accept
@router.get("/invites/{code}", response_model=InvitePreviewOut)
async def preview_invite(
    code: str,
    db: DbSession,
    redis: RedisDep,
    request: Request,
    viewer: Annotated[User | None, Depends(optional_user)],
) -> InvitePreviewOut:
    ip, _ = client_meta(request)
    out = await InviteService(db, redis).preview(code[:32], viewer, ip)
    await db.commit()  # scans counter (BR-10-15)
    return out


@router.post("/invites/{code}/accept", response_model=InviteAcceptOut)
async def accept_invite(
    code: str,
    auth: Onboarded,
    db: DbSession,
    redis: RedisDep,
    request: Request,
    idempotency_key: IdemKey = None,
    body: InviteAcceptIn | None = None,
) -> InviteAcceptOut | Response:
    body = body or InviteAcceptIn()
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, {"code": code, **body.model_dump()}
    )
    if idem.replay is not None:
        return idem.replay
    ip, _ = client_meta(request)
    out = await InviteService(db, redis).accept(
        code[:32], auth.user, body, actor_of(auth, request), ip
    )
    await idem.store(200, out)
    await db.commit()
    return out
