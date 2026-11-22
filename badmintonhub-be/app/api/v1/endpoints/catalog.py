"""Read-only catalogs (F02 §7): /tiers, /seasons."""

from fastapi import APIRouter

from app.core.deps import Current, DbSession
from app.schemas.me import SeasonOut, TierOut
from app.services.rating.service import RatingService

router = APIRouter(tags=["catalog"])


@router.get("/tiers", response_model=list[TierOut])
async def tiers(_: Current, db: DbSession) -> list[TierOut]:
    return [TierOut.model_validate(t) for t in await RatingService(db).tiers()]


@router.get("/seasons", response_model=list[SeasonOut])
async def seasons(_: Current, db: DbSession) -> list[SeasonOut]:
    return [SeasonOut.model_validate(s) for s in await RatingService(db).seasons()]
