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


@router.get("/seasons/current", response_model=SeasonOut)
async def current_season(_: Current, db: DbSession) -> SeasonOut:
    """F06 UC-06-08: the one ``is_current`` season (I-18)."""
    out = SeasonOut.model_validate(await RatingService(db).current_season())
    await db.commit()  # current_season() self-heals an empty table
    return out
