"""Sessions, registrations, waitlist, check-in and cost preview (F05 §7)."""

import uuid
from datetime import date
from typing import Annotated, Literal

from fastapi import APIRouter, Header, Query, Request, Response, status

from app.core.deps import CurrentAuth, DbSession, Onboarded, client_meta
from app.core.errors import validation_error
from app.core.idempotency import Idempotency
from app.models.enums import RegistrationStatus
from app.schemas.session import (
    CheckInIn,
    CheckInOut,
    CheckInQrOut,
    ExpensesPut,
    RegistrationCreate,
    RegistrationOut,
    RegistrationPatch,
    RegistrationRemoveIn,
    SessionCancelIn,
    SessionCreate,
    SessionDetailOut,
    SessionOut,
    SessionPatch,
    SettlementPreviewOut,
)
from app.services.rbac.audit import AuditActor
from app.services.sessions.registrations import RegistrationService
from app.services.sessions.service import SessionService

router = APIRouter(tags=["sessions"])

IdemKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]
FromQ = Annotated[date | None, Query(alias="from")]
ToQ = Annotated[date | None, Query()]


def actor_of(auth: CurrentAuth, request: Request) -> AuditActor:
    ip, ua = client_meta(request)
    return AuditActor(auth.user.id, ip=ip, device=ua)


def _etag(response: Response, out: SessionDetailOut) -> SessionDetailOut:
    response.headers["ETag"] = f'"{out.version}"'
    return out


def _if_match(raw: str | None) -> int | None:
    if raw is None:
        return None
    v = raw.strip().removeprefix("W/").strip('"')
    if not v.isdigit():
        raise validation_error("If-Match", "If-Match phải là version của buổi.")
    return int(v)


# ------------------------------------------------------------------ calendar
@router.get("/me/sessions", response_model=list[SessionOut])
async def my_sessions(
    auth: Onboarded,
    db: DbSession,
    from_: FromQ = None,
    to: ToQ = None,
    filter: Literal["all", "registered", "available"] = "all",
    club_id: uuid.UUID | None = None,
) -> list[SessionOut]:
    return await SessionService(db).list_me(
        auth.user.id, from_, to, filter_=filter, club_id=club_id
    )


@router.get("/clubs/{club_id}/sessions", response_model=list[SessionOut])
async def club_sessions(
    club_id: uuid.UUID, auth: Onboarded, db: DbSession, from_: FromQ = None, to: ToQ = None
) -> list[SessionOut]:
    return await SessionService(db).list_club(club_id, auth.user.id, from_, to)


@router.post(
    "/clubs/{club_id}/sessions",
    response_model=SessionDetailOut,
    status_code=status.HTTP_201_CREATED,
)
async def create_session(
    club_id: uuid.UUID,
    body: SessionCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    response: Response,
) -> SessionDetailOut:
    svc = SessionService(db)
    s = await svc.create(club_id, auth.user.id, body, actor_of(auth, request))
    out = await svc.detail_of(s, auth.user.id)
    await db.commit()
    return _etag(response, out)


# -------------------------------------------------------------------- session
@router.get("/sessions/{session_id}", response_model=SessionDetailOut)
async def get_session(
    session_id: uuid.UUID, auth: Onboarded, db: DbSession, response: Response
) -> SessionDetailOut:
    return _etag(response, await SessionService(db).detail(session_id, auth.user.id))


@router.patch("/sessions/{session_id}", response_model=SessionDetailOut)
async def patch_session(
    session_id: uuid.UUID,
    body: SessionPatch,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    response: Response,
    scope: Literal["this"] = "this",
    if_match: Annotated[str | None, Header(alias="If-Match")] = None,
) -> SessionDetailOut:
    svc = SessionService(db)
    s = await svc.update(
        session_id, auth.user.id, body, actor_of(auth, request), if_match=_if_match(if_match)
    )
    out = await svc.detail_of(s, auth.user.id)
    await db.commit()
    return _etag(response, out)


@router.post("/sessions/{session_id}/cancel", response_model=SessionDetailOut)
async def cancel_session(
    session_id: uuid.UUID, body: SessionCancelIn, auth: Onboarded, db: DbSession, request: Request
) -> SessionDetailOut:
    svc = SessionService(db)
    s = await svc.cancel(session_id, auth.user.id, body.reason, actor_of(auth, request))
    out = await svc.detail_of(s, auth.user.id)
    await db.commit()
    return out


@router.post("/sessions/{session_id}/finish", response_model=SessionDetailOut)
async def finish_session(session_id: uuid.UUID, auth: Onboarded, db: DbSession) -> SessionDetailOut:
    svc = SessionService(db)
    s = await svc.finish(session_id, auth.user.id)
    out = await svc.detail_of(s, auth.user.id)
    await db.commit()
    return out


# -------------------------------------------------------------- registrations
@router.get("/sessions/{session_id}/registrations", response_model=list[RegistrationOut])
async def list_registrations(
    session_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    status_: Annotated[RegistrationStatus | None, Query(alias="status")] = None,
) -> list[RegistrationOut]:
    return await RegistrationService(db).list(session_id, auth.user.id, status_)


@router.post(
    "/sessions/{session_id}/registrations",
    response_model=RegistrationOut,
    status_code=status.HTTP_201_CREATED,
)
async def register(
    session_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
    body: RegistrationCreate | None = None,
) -> RegistrationOut | Response:
    body = body or RegistrationCreate()
    idem = await Idempotency.begin(
        db, auth.user.id, idempotency_key, request, {"session_id": session_id, **body.model_dump()}
    )
    if idem.replay is not None:
        return idem.replay
    svc = RegistrationService(db)
    res = await svc.register(
        session_id,
        auth.user.id,
        actor_of(auth, request),
        user_id=body.user_id,
        guest_name=body.guest_name,
        override_reason=body.override_reason,
    )
    out = (await svc.outs([res.registration]))[0]
    await idem.store(201, out)
    await db.commit()
    return out


@router.delete("/sessions/{session_id}/registrations/me", response_model=RegistrationOut)
async def cancel_my_registration(
    session_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> RegistrationOut:
    svc = RegistrationService(db)
    r = await svc.cancel_mine(session_id, auth.user.id)
    out = (await svc.outs([r]))[0]
    await db.commit()
    return out


@router.post("/sessions/{session_id}/registrations/{rid}/approve", response_model=RegistrationOut)
async def approve_registration(
    session_id: uuid.UUID, rid: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> RegistrationOut:
    svc = RegistrationService(db)
    r = await svc.approve(session_id, rid, auth.user.id, actor_of(auth, request))
    out = (await svc.outs([r]))[0]
    await db.commit()
    return out


@router.post("/sessions/{session_id}/registrations/{rid}/reject", response_model=RegistrationOut)
async def reject_registration(
    session_id: uuid.UUID,
    rid: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    body: RegistrationRemoveIn | None = None,
) -> RegistrationOut:
    svc = RegistrationService(db)
    r = await svc.reject(
        session_id, rid, auth.user.id, actor_of(auth, request), body.reason if body else None
    )
    out = (await svc.outs([r]))[0]
    await db.commit()
    return out


@router.delete("/sessions/{session_id}/registrations/{rid}", response_model=RegistrationOut)
async def remove_registration(
    session_id: uuid.UUID,
    rid: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    body: RegistrationRemoveIn | None = None,
) -> RegistrationOut:
    svc = RegistrationService(db)
    r = await svc.remove(
        session_id, rid, auth.user.id, actor_of(auth, request), body.reason if body else None
    )
    out = (await svc.outs([r]))[0]
    await db.commit()
    return out


@router.patch("/sessions/{session_id}/registrations/{rid}", response_model=RegistrationOut)
async def patch_registration(
    session_id: uuid.UUID,
    rid: uuid.UUID,
    body: RegistrationPatch,
    auth: Onboarded,
    db: DbSession,
    request: Request,
) -> RegistrationOut:
    svc = RegistrationService(db)
    r = await svc.patch(
        session_id,
        rid,
        auth.user.id,
        actor_of(auth, request),
        status=body.status,
        cancel_fee_waived=body.cancel_fee_waived,
    )
    out = (await svc.outs([r]))[0]
    await db.commit()
    return out


# ------------------------------------------------------------------- check-in
@router.post("/sessions/{session_id}/check-in", response_model=CheckInOut)
async def check_in(
    session_id: uuid.UUID, body: CheckInIn, auth: Onboarded, db: DbSession
) -> CheckInOut:
    svc = RegistrationService(db)
    r, already, dist = await svc.check_in_self(
        session_id,
        auth.user.id,
        method=body.method,
        token=body.token,
        lat=body.lat,
        lng=body.lng,
        accuracy_m=body.accuracy_m,
    )
    out = CheckInOut(registration=(await svc.outs([r]))[0], already=already, distance_m=dist)
    await db.commit()
    return out


@router.get("/sessions/{session_id}/check-in-qr", response_model=CheckInQrOut)
async def check_in_qr(session_id: uuid.UUID, auth: Onboarded, db: DbSession) -> CheckInQrOut:
    return await RegistrationService(db).check_in_qr(session_id, auth.user.id)


@router.post("/sessions/{session_id}/registrations/{rid}/check-in", response_model=CheckInOut)
async def check_in_for(
    session_id: uuid.UUID, rid: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> CheckInOut:
    svc = RegistrationService(db)
    r, already = await svc.check_in_by_admin(session_id, rid, auth.user.id, actor_of(auth, request))
    out = CheckInOut(registration=(await svc.outs([r]))[0], already=already)
    await db.commit()
    return out


# ------------------------------------------------------------------- expenses
@router.put("/sessions/{session_id}/expenses", response_model=SettlementPreviewOut)
async def put_expenses(
    session_id: uuid.UUID, body: ExpensesPut, auth: Onboarded, db: DbSession, request: Request
) -> SettlementPreviewOut:
    out = await SessionService(db).put_expenses(
        session_id, auth.user.id, body, actor_of(auth, request)
    )
    await db.commit()
    return out


@router.get("/sessions/{session_id}/settlement/preview", response_model=SettlementPreviewOut)
async def settlement_preview(
    session_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> SettlementPreviewOut:
    return await SessionService(db).preview(session_id, auth.user.id)
