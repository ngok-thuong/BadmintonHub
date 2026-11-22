"""Rating module (M3) — the parts needed by onboarding/profile: seasons, tiers, initial Elo."""

import uuid
from dataclasses import dataclass
from datetime import date

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.events import publish
from app.models import PlayerRating, RatingEvent, Season, TierDefinition

PROVISIONAL_GAMES = 5

# BR-02-06 (CANON). Seeded by migration 0004; kept here for pure lookups/tests.
TIERS: tuple[tuple[str, str, int, int | None], ...] = (
    ("bronze", "Đồng", 0, 1099),
    ("silver_3", "Bạc III", 1100, 1166),
    ("silver_2", "Bạc II", 1167, 1233),
    ("silver_1", "Bạc I", 1234, 1299),
    ("gold_3", "Vàng III", 1300, 1366),
    ("gold_2", "Vàng II", 1367, 1433),
    ("gold_1", "Vàng I", 1434, 1499),
    ("platinum_3", "Bạch Kim III", 1500, 1566),
    ("platinum_2", "Bạch Kim II", 1567, 1633),
    ("platinum_1", "Bạch Kim I", 1634, 1699),
    ("diamond", "Kim Cương", 1700, None),
)


@dataclass(frozen=True)
class Tier:
    code: str
    name: str
    min_rating: int
    max_rating: int | None
    progress_pct: int | None  # BR-02-08; None for bronze/diamond
    next_name: str | None
    to_next: int | None


def tier_for(rating: int) -> Tier:
    for i, (code, name, lo, hi) in enumerate(TIERS):
        if rating >= lo and (hi is None or rating <= hi):
            nxt = TIERS[i + 1] if i + 1 < len(TIERS) else None
            progress = None
            if hi is not None and code != "bronze":
                progress = round((rating - lo) * 100 / (hi + 1 - lo))
            return Tier(
                code,
                name,
                lo,
                hi,
                progress,
                nxt[1] if nxt else None,
                (nxt[2] - rating) if nxt else None,
            )
    return tier_for(0)


class RatingService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def current_season(self) -> Season:
        s = await self.db.scalar(select(Season).where(Season.is_current.is_(True)))
        if s is None:
            # Self-heal for fresh databases: calendar-year season (BR-02-04).
            y = date.today().year
            s = Season(
                name=f"Mùa {y}", starts_on=date(y, 1, 1), ends_on=date(y, 12, 31), is_current=True
            )
            self.db.add(s)
            await self.db.flush()
        return s

    async def tiers(self) -> list[TierDefinition]:
        return list(
            (
                await self.db.scalars(select(TierDefinition).order_by(TierDefinition.sort_order))
            ).all()
        )

    async def seasons(self) -> list[Season]:
        return list((await self.db.scalars(select(Season).order_by(Season.starts_on.desc()))).all())

    async def current_rating(self, user_id: uuid.UUID) -> PlayerRating | None:
        season = await self.current_season()
        return await self.db.scalar(
            select(PlayerRating).where(
                PlayerRating.user_id == user_id, PlayerRating.season_id == season.id
            )
        )

    async def init_rating(self, user_id: uuid.UUID, rating: int) -> PlayerRating:
        """BR-01-17: Elo khởi điểm = self_assessed_rating, provisional 5 games. Re-calling while
        games_played == 0 re-bases the rating (BR-02-05)."""
        season = await self.current_season()
        pr = await self.db.scalar(
            select(PlayerRating)
            .where(PlayerRating.user_id == user_id, PlayerRating.season_id == season.id)
            .with_for_update()
        )
        if pr is None:
            pr = PlayerRating(
                user_id=user_id,
                season_id=season.id,
                rating=rating,
                peak_rating=rating,
                games_played=0,
                wins=0,
                provisional_left=PROVISIONAL_GAMES,
            )
            self.db.add(pr)
            before = rating
        else:
            if pr.games_played > 0:
                raise AppError(
                    409,
                    "SELF_RATING_LOCKED",
                    "Không thể đổi trình độ sau khi đã chơi trận xếp hạng trong mùa.",
                )
            before = pr.rating
            pr.rating = rating
            pr.peak_rating = rating
        self.db.add(
            RatingEvent(
                user_id=user_id,
                season_id=season.id,
                rating_before=before,
                rating_after=rating,
                delta=rating - before,
                reason="self_assessed",
            )
        )
        await self.db.flush()
        publish(self.db, "rating.initialized", "user", user_id, {"rating": rating})
        return pr
