"""Rating module (M3): seasons, tiers, initial Elo (onboarding) and the match Elo (F06)."""

import uuid
from dataclasses import dataclass
from datetime import date
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import new_id
from app.core.errors import AppError
from app.core.events import publish
from app.models import (
    Match,
    MatchParticipant,
    PlayerProfile,
    PlayerRating,
    RatingEvent,
    Season,
    TierDefinition,
)
from app.services.rating.elo import delta_for, expected_score, team_average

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


# ------------------------------------------------------------------ match Elo (UC-06-06)
@dataclass(frozen=True)
class RatingChange:
    user_id: uuid.UUID
    team: str
    before: int
    after: int
    delta: int
    tier_before: str
    tier_after: str


class EloService:
    """Applies / reverses the Elo of a confirmed ranked match (M3 owns ``player_ratings`` and
    ``rating_events``). Both are idempotent: a match moves each player once (``reason =
    'match'``) and is reversed once (``match_void``); ``uq_rating_events_match_user`` is the
    database backstop."""

    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.ratings = RatingService(db)

    async def ensure_rating(
        self, user_id: uuid.UUID, season: Season, *, lock: bool = False
    ) -> PlayerRating:
        """UC-06-06 E2: a player without a rating this season starts from last season's rating
        (keeping its ``provisional_left``), else from ``self_assessed_rating`` with 5
        provisional games."""
        q = select(PlayerRating).where(
            PlayerRating.user_id == user_id, PlayerRating.season_id == season.id
        )
        if lock:
            q = q.with_for_update().execution_options(populate_existing=True)
        pr = await self.db.scalar(q)
        if pr is not None:
            return pr
        prev = await self.db.scalar(
            select(PlayerRating)
            .join(Season, Season.id == PlayerRating.season_id)
            .where(PlayerRating.user_id == user_id, Season.id != season.id)
            .order_by(Season.starts_on.desc())
            .limit(1)
        )
        if prev is not None:
            rating, left = prev.rating, prev.provisional_left
        else:
            p = await self.db.get(PlayerProfile, user_id)
            rating = (p.self_assessed_rating if p else None) or 1200
            left = PROVISIONAL_GAMES
        await self.db.execute(
            pg_insert(PlayerRating)
            .values(
                id=new_id(),
                user_id=user_id,
                season_id=season.id,
                rating=rating,
                peak_rating=rating,
                games_played=0,
                wins=0,
                provisional_left=left,
            )
            .on_conflict_do_nothing(index_elements=["user_id", "season_id"])
        )
        pr = await self.db.scalar(
            select(PlayerRating)
            .where(PlayerRating.user_id == user_id, PlayerRating.season_id == season.id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
        assert pr is not None
        return pr

    async def applied(self, match_id: uuid.UUID, reason: str = "match") -> bool:
        return (
            await self.db.scalar(
                select(RatingEvent.id)
                .where(RatingEvent.match_id == match_id, RatingEvent.reason == reason)
                .limit(1)
            )
        ) is not None

    async def apply_match(self, match: Match) -> list[RatingChange]:
        """BR-06-22/23/24: only ``confirmed`` + ``is_ranked``; the Elo used is the current one
        (at confirmation), locked in ``user_id`` order to avoid deadlocks between matches
        confirmed at the same time. Returns [] when there is nothing (more) to do."""
        if not match.is_ranked or match.status != "confirmed" or match.winner_team is None:
            return []
        if await self.applied(match.id):
            return []  # UC-06-06 E1
        season = await self.ratings.current_season()
        parts = list(
            (
                await self.db.scalars(
                    select(MatchParticipant)
                    .where(MatchParticipant.match_id == match.id)
                    .order_by(MatchParticipant.user_id)
                )
            ).all()
        )
        prs = {p.user_id: await self.ensure_rating(p.user_id, season, lock=True) for p in parts}
        avg = {
            t: team_average([prs[p.user_id].rating for p in parts if p.team == t])
            for t in ("A", "B")
        }
        e_a = expected_score(avg["A"], avg["B"])
        d_a = delta_for(e_a, match.winner_team == "A", match.k_factor)
        changes: list[RatingChange] = []
        for p in parts:
            pr = prs[p.user_id]
            d = d_a if p.team == "A" else -d_a
            won = p.team == match.winner_team
            before = pr.rating
            pr.rating = before + d
            pr.peak_rating = max(pr.peak_rating, pr.rating)
            pr.games_played += 1
            pr.wins += int(won)
            used = pr.provisional_left > 0
            pr.provisional_left = max(0, pr.provisional_left - 1)
            p.rating_before, p.rating_after, p.delta = before, pr.rating, d
            self.db.add(
                RatingEvent(
                    user_id=p.user_id,
                    match_id=match.id,
                    season_id=season.id,
                    rating_before=before,
                    rating_after=pr.rating,
                    delta=d,
                    reason="match",
                    provisional_used=used,
                )
            )
            changes.append(
                RatingChange(
                    p.user_id,
                    p.team,
                    before,
                    pr.rating,
                    d,
                    tier_for(before).code,
                    tier_for(pr.rating).code,
                )
            )
        match.expected_a = Decimal(str(round(e_a, 4)))
        await self.db.flush()
        self._publish(match, changes, "match")
        return changes

    async def reverse_match(
        self, match: Match, actor_id: uuid.UUID | None, note: str | None
    ) -> list[RatingChange]:
        """BR-06-26 / UC-06-05 A1: compensating ``match_void`` rows (Δ = −Δ old); the old rows
        are never touched. games_played, wins and provisional_left are rolled back too."""
        if await self.applied(match.id, "match_void"):
            return []
        events = list(
            (
                await self.db.scalars(
                    select(RatingEvent)
                    .where(RatingEvent.match_id == match.id, RatingEvent.reason == "match")
                    .order_by(RatingEvent.user_id)
                )
            ).all()
        )
        if not events:
            return []
        teams: dict[uuid.UUID, str] = {
            u: t
            for u, t in (
                await self.db.execute(
                    select(MatchParticipant.user_id, MatchParticipant.team).where(
                        MatchParticipant.match_id == match.id
                    )
                )
            ).all()
        }
        changes: list[RatingChange] = []
        for ev in events:
            pr = await self.db.scalar(
                select(PlayerRating)
                .where(PlayerRating.user_id == ev.user_id, PlayerRating.season_id == ev.season_id)
                .with_for_update()
                .execution_options(populate_existing=True)
            )
            if pr is None:
                continue
            won = teams.get(ev.user_id) == match.winner_team
            before = pr.rating
            pr.rating = before - ev.delta
            if ev.provisional_used:
                pr.provisional_left = min(PROVISIONAL_GAMES, pr.provisional_left + 1)
            pr.games_played = max(0, pr.games_played - 1)
            pr.wins = max(0, pr.wins - int(won))
            self.db.add(
                RatingEvent(
                    user_id=ev.user_id,
                    match_id=match.id,
                    season_id=ev.season_id,
                    rating_before=before,
                    rating_after=pr.rating,
                    delta=-ev.delta,
                    reason="match_void",
                    adjusted_by=actor_id,
                    note=note,
                )
            )
            changes.append(
                RatingChange(
                    ev.user_id,
                    teams.get(ev.user_id, "A"),
                    before,
                    pr.rating,
                    -ev.delta,
                    tier_for(before).code,
                    tier_for(pr.rating).code,
                )
            )
        await self.db.flush()
        self._publish(match, changes, "match_void")
        return changes

    def _publish(self, match: Match, changes: list[RatingChange], reason: str) -> None:
        for c in changes:
            publish(
                self.db,
                "rating.updated",
                "user",
                c.user_id,
                {
                    "match_id": str(match.id),
                    "club_id": str(match.club_id),
                    "reason": reason,
                    "before": c.before,
                    "after": c.after,
                    "delta": c.delta,
                    "tier_before": c.tier_before,
                    "tier_after": c.tier_after,
                },
            )
            if c.tier_before != c.tier_after:
                publish(
                    self.db,
                    "rating.tier_changed",
                    "user",
                    c.user_id,
                    {"from": c.tier_before, "to": c.tier_after, "match_id": str(match.id)},
                )
        if changes:
            # F06 §7.2 club:{id}:leaderboard (realtime is out of scope: outbox event).
            publish(self.db, "leaderboard.updated", "club", match.club_id, {"reason": reason})
