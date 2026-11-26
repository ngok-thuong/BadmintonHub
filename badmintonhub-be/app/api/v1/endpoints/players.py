"""F02 UC-02-01/03/04: my statistics, Elo history and match history, and the same for another
player after the privacy filter (BR-02-15, BR-02-20)."""

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Query
from pydantic import AwareDatetime

from app.core.deps import DbSession, Onboarded
from app.core.pagination import Page, PageParams, page_params
from app.schemas.player import (
    HeadToHeadOut,
    MatchHistoryOut,
    PlayerOut,
    RatingEventOut,
    StatsOut,
    StatsPeriod,
)
from app.services.profile.players import PlayerService

router = APIRouter(tags=["players"])

Paging = Annotated[PageParams, Depends(page_params)]
SeasonId = Annotated[uuid.UUID | None, Query()]
Since = Annotated[AwareDatetime | None, Query()]


# ------------------------------------------------------------------------ me
@router.get("/me/stats", response_model=StatsOut)
async def my_stats(auth: Onboarded, db: DbSession, period: StatsPeriod = "month") -> StatsOut:
    out = await PlayerService(db).stats(auth.user.id, period)
    await db.commit()  # current_season() self-heals an empty table
    return out


@router.get("/me/rating-events", response_model=Page[RatingEventOut])
async def my_rating_events(
    auth: Onboarded, db: DbSession, page: Paging, season_id: SeasonId = None, since: Since = None
) -> Page[RatingEventOut]:
    return await PlayerService(db).rating_events(
        auth.user.id, cursor=page.cursor, limit=page.limit, season_id=season_id, since=since
    )


@router.get("/me/matches", response_model=Page[MatchHistoryOut])
async def my_matches(auth: Onboarded, db: DbSession, page: Paging) -> Page[MatchHistoryOut]:
    return await PlayerService(db).matches(auth.user.id, cursor=page.cursor, limit=page.limit)


# ------------------------------------------------------------------- players
@router.get("/players/{user_id}", response_model=PlayerOut)
async def get_player(user_id: uuid.UUID, auth: Onboarded, db: DbSession) -> PlayerOut:
    out = await PlayerService(db).player(auth.user.id, user_id)
    await db.commit()
    return out


@router.get("/players/{user_id}/head-to-head", response_model=HeadToHeadOut)
async def head_to_head(user_id: uuid.UUID, auth: Onboarded, db: DbSession) -> HeadToHeadOut:
    out = await PlayerService(db).head_to_head(auth.user.id, user_id)
    await db.commit()
    return out


@router.get("/players/{user_id}/rating-events", response_model=Page[RatingEventOut])
async def player_rating_events(
    user_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Paging,
    season_id: SeasonId = None,
    since: Since = None,
) -> Page[RatingEventOut]:
    svc = PlayerService(db)
    await svc.visible_user(auth.user.id, user_id)
    await svc.require_elo(auth.user.id, user_id)
    return await svc.rating_events(
        user_id, cursor=page.cursor, limit=page.limit, season_id=season_id, since=since
    )


@router.get("/players/{user_id}/matches", response_model=Page[MatchHistoryOut])
async def player_matches(
    user_id: uuid.UUID, auth: Onboarded, db: DbSession, page: Paging
) -> Page[MatchHistoryOut]:
    svc = PlayerService(db)
    await svc.visible_user(auth.user.id, user_id)
    return await svc.matches(
        user_id,
        cursor=page.cursor,
        limit=page.limit,
        show_delta=await svc.elo_visible(auth.user.id, user_id),
    )
