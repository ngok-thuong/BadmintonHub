"""Matches, pairing, live scoring, confirmations, Elo adjustments and leaderboard (F06 §7)."""

import uuid
from typing import Annotated

from fastapi import APIRouter, Query, Request, Response, status

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.api.v1.endpoints.fund import IdemKey
from app.core.deps import DbSession, Onboarded, StepUpToken
from app.core.idempotency import Idempotency
from app.models.enums import EventType, LeaderboardPeriod
from app.schemas.match import (
    BenchPlayerOut,
    ConfirmIn,
    ConfirmQrOut,
    EloPreviewOut,
    EventsAckOut,
    EventsIn,
    LeaderboardOut,
    MatchCreate,
    MatchOut,
    MatchResultCreate,
    RatingAdjustIn,
    RatingAdjustOut,
    RatingPreviewIn,
    ResolveIn,
    ScoreEventOut,
    ScorerIn,
    SuggestIn,
    SuggestOut,
    VoidIn,
)
from app.services.matches import common
from app.services.matches.confirmations import ConfirmationService
from app.services.matches.leaderboard import LeaderboardService
from app.services.matches.live import LiveScoringService
from app.services.matches.service import MatchService
from app.services.rating.adjust import RatingAdjustService
from app.services.rbac.step_up import StepUpService

router = APIRouter(tags=["matches"])


# ------------------------------------------------------------------ setup (UC-06-01)
@router.get("/sessions/{session_id}/bench", response_model=list[BenchPlayerOut])
async def bench(
    session_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    event_type: Annotated[EventType | None, Query()] = None,
) -> list[BenchPlayerOut]:
    return await MatchService(db).bench(session_id, auth.user.id, event_type)


@router.post("/sessions/{session_id}/pairing/suggest", response_model=SuggestOut)
async def pairing_suggest(
    session_id: uuid.UUID, body: SuggestIn, auth: Onboarded, db: DbSession
) -> SuggestOut:
    return await MatchService(db).suggest(session_id, auth.user.id, body)


@router.post("/ratings/preview", response_model=EloPreviewOut)
async def rating_preview(body: RatingPreviewIn, _: Onboarded, db: DbSession) -> EloPreviewOut:
    return await MatchService(db).preview(body)


@router.post(
    "/sessions/{session_id}/matches", response_model=MatchOut, status_code=status.HTTP_201_CREATED
)
async def create_match(
    session_id: uuid.UUID,
    body: MatchCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> MatchOut | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"session_id": session_id, **body.model_dump()},
        required=False,
    )
    if idem.replay is not None:
        return idem.replay
    m = await MatchService(db).create(session_id, auth.user.id, body)
    out = await common.match_out(db, m)
    await idem.store(201, out)
    await db.commit()
    return out


@router.get("/sessions/{session_id}/matches", response_model=list[MatchOut])
async def session_matches(session_id: uuid.UUID, auth: Onboarded, db: DbSession) -> list[MatchOut]:
    return await MatchService(db).list_session(session_id, auth.user.id)


@router.post(
    "/sessions/{session_id}/matches/results",
    response_model=MatchOut,
    status_code=status.HTTP_201_CREATED,
)
async def enter_result(
    session_id: uuid.UUID,
    body: MatchResultCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> MatchOut | Response:
    idem = await Idempotency.begin(
        db,
        auth.user.id,
        idempotency_key,
        request,
        {"session_id": session_id, **body.model_dump()},
        required=False,
    )
    if idem.replay is not None:
        return idem.replay
    m = await MatchService(db).enter_result(session_id, auth.user.id, body)
    out = await common.match_out(db, m)
    await idem.store(201, out)
    await db.commit()
    return out


# ------------------------------------------------------------------ match / live (UC-06-02)
@router.get("/matches/{match_id}", response_model=MatchOut)
async def get_match(match_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MatchOut:
    return await MatchService(db).detail(match_id, auth.user.id)


@router.post("/matches/{match_id}/start", response_model=MatchOut)
async def start_match(match_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MatchOut:
    device = await common.device_of(db, auth.session_id)
    m = await MatchService(db).start(match_id, auth.user.id, device)
    out = await common.match_out(db, m)
    await db.commit()
    return out


@router.post("/matches/{match_id}/events", response_model=EventsAckOut)
async def post_events(
    match_id: uuid.UUID, body: EventsIn, auth: Onboarded, db: DbSession
) -> EventsAckOut:
    device = await common.device_of(db, auth.session_id)
    out = await LiveScoringService(db).ingest(match_id, auth.user.id, device, body.events)
    await db.commit()
    return out


@router.get("/matches/{match_id}/events", response_model=list[ScoreEventOut])
async def list_events(
    match_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    after_seq: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=1000)] = 500,
) -> list[ScoreEventOut]:
    return await MatchService(db).events(match_id, auth.user.id, after_seq, limit)


@router.post("/matches/{match_id}/scorer", response_model=MatchOut)
async def transfer_scorer(
    match_id: uuid.UUID, auth: Onboarded, db: DbSession, body: ScorerIn | None = None
) -> MatchOut:
    device = await common.device_of(db, auth.session_id)
    m = await MatchService(db).transfer_scorer(
        match_id, auth.user.id, device, body.user_id if body else None
    )
    out = await common.match_out(db, m)
    await db.commit()
    return out


# ------------------------------------------------------------------ confirmation (UC-06-04/05)
@router.get("/matches/{match_id}/confirm-qr", response_model=ConfirmQrOut)
async def confirm_qr(match_id: uuid.UUID, auth: Onboarded, db: DbSession) -> ConfirmQrOut:
    token, exp = await MatchService(db).confirm_qr(match_id, auth.user.id)
    return ConfirmQrOut(token=token, expires_at=exp)


@router.post("/matches/{match_id}/confirmations", response_model=MatchOut)
async def confirm(match_id: uuid.UUID, body: ConfirmIn, auth: Onboarded, db: DbSession) -> MatchOut:
    m = await ConfirmationService(db).submit(match_id, auth.user, body)
    out = await common.match_out(db, m)
    await db.commit()
    return out


@router.post("/matches/{match_id}/resolve", response_model=MatchOut)
async def resolve(
    match_id: uuid.UUID, body: ResolveIn, auth: Onboarded, db: DbSession, request: Request
) -> MatchOut:
    m = await ConfirmationService(db).resolve(match_id, auth.user, body, actor_of(request, auth))
    out = await common.match_out(db, m)
    await db.commit()
    return out


@router.post("/matches/{match_id}/void", response_model=MatchOut)
async def void_match(
    match_id: uuid.UUID,
    body: VoidIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> MatchOut:
    m = await MatchService(db).void(
        match_id,
        auth.user,
        body.reason,
        StepUpService(db, otp),
        step_up_token,
        actor_of(request, auth),
    )
    out = await common.match_out(db, m)
    await db.commit()
    return out


# ------------------------------------------------------------------ Elo / leaderboard
@router.post(
    "/clubs/{club_id}/members/{user_id}/rating-adjustments",
    response_model=RatingAdjustOut,
    status_code=status.HTTP_201_CREATED,
)
async def adjust_rating(
    club_id: uuid.UUID,
    user_id: uuid.UUID,
    body: RatingAdjustIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> RatingAdjustOut:
    out = await RatingAdjustService(db).adjust(
        club_id,
        user_id,
        auth.user,
        body,
        StepUpService(db, otp),
        step_up_token,
        actor_of(request, auth),
    )
    await db.commit()
    return out


@router.get("/clubs/{club_id}/leaderboard", response_model=LeaderboardOut)
async def leaderboard(
    club_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    period: LeaderboardPeriod = "month",
    cursor: Annotated[str | None, Query(max_length=512)] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
) -> LeaderboardOut:
    return await LeaderboardService(db).get(
        club_id, auth.user.id, period, cursor=cursor, limit=limit
    )
