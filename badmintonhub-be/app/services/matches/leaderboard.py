"""Club leaderboard (F06 UC-06-08, BR-06-25/28/29).

Active members of the club with a current-season rating and no provisional games left, sorted
by Elo, then season wins, then who reached that Elo first (oldest latest ``rating_events``).
Players tied on all three share a rank (competition ranking: 1, 2, 2, 4). The period only
changes the side columns: Δ = Σ ``rating_events.delta`` in the period, games / wins = confirmed
ranked matches in the period (month, season; "all" counts since the member joined the club).
Computed live (clubs are a few hundred members); the 15-minute cache and the ▲▼ arrows need
``leaderboard_snapshots`` (D-06-07, P1).
"""

import uuid
from dataclasses import dataclass
from datetime import UTC, date, datetime, time

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.pagination import decode_cursor, encode_cursor
from app.models import (
    ClubMember,
    Match,
    MatchParticipant,
    PlayerProfile,
    PlayerRating,
    RatingEvent,
    UserSettings,
)
from app.schemas.match import LeaderboardMeOut, LeaderboardOut, LeaderboardRowOut
from app.services.rating.service import RatingService, tier_for
from app.services.rbac.permissions import PermissionService
from app.services.sessions.rules import VN_TZ, local_date

_EPOCH = datetime(1970, 1, 1, tzinfo=UTC)


def month_start(today: date) -> datetime:
    return datetime.combine(today.replace(day=1), time(0), VN_TZ).astimezone(UTC)


@dataclass
class _Row:
    user_id: uuid.UUID
    rating: int
    season_wins: int
    reached_at: datetime
    provisional_left: int
    games: int = 0
    wins: int = 0
    delta: int = 0


class LeaderboardService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def get(
        self,
        club_id: uuid.UUID,
        user_id: uuid.UUID,
        period: str,
        *,
        cursor: str | None,
        limit: int,
        now: datetime | None = None,
    ) -> LeaderboardOut:
        (await PermissionService(self.db).context(club_id, user_id)).require("leaderboard.view")
        now = now or utcnow()
        season = await RatingService(self.db).current_season()
        joined: dict[uuid.UUID, datetime] = {
            u: j
            for u, j in (
                await self.db.execute(
                    select(ClubMember.user_id, ClubMember.joined_at).where(
                        ClubMember.club_id == club_id, ClubMember.status == "active"
                    )
                )
            ).all()
        }
        uids = list(joined)
        ratings = {
            r.user_id: r
            for r in (
                await self.db.scalars(
                    select(PlayerRating).where(
                        PlayerRating.season_id == season.id, PlayerRating.user_id.in_(uids)
                    )
                )
            ).all()
        }
        reached = dict(
            (
                await self.db.execute(
                    select(RatingEvent.user_id, func.max(RatingEvent.created_at))
                    .where(RatingEvent.season_id == season.id, RatingEvent.user_id.in_(uids))
                    .group_by(RatingEvent.user_id)
                )
            ).all()
        )
        if period == "month":
            start = month_start(local_date(now))
            key = start.astimezone(VN_TZ).strftime("%Y-%m")
        elif period == "season":
            start = datetime.combine(season.starts_on, time(0), VN_TZ).astimezone(UTC)
            key = season.name
        else:
            start, key = _EPOCH, "all"
        rows = {
            u: _Row(u, r.rating, r.wins, reached.get(u) or _EPOCH, r.provisional_left)
            for u, r in ratings.items()
        }
        # Δ in the period (all reasons but the onboarding self-assessment).
        dq = select(RatingEvent.user_id, RatingEvent.created_at, RatingEvent.delta).where(
            RatingEvent.user_id.in_(uids),
            RatingEvent.reason != "self_assessed",
            RatingEvent.created_at >= start,
        )
        if period != "all":
            dq = dq.where(RatingEvent.season_id == season.id)
        for u, at, d in (await self.db.execute(dq)).all():
            row = rows.get(u)
            if row is None or (period == "all" and at < joined[u]):
                continue
            row.delta += d
        # Games / wins in the period: confirmed ranked matches (void ones are excluded).
        mq = (
            select(
                MatchParticipant.user_id,
                Match.confirmed_at,
                MatchParticipant.team,
                Match.winner_team,
            )
            .join(Match, Match.id == MatchParticipant.match_id)
            .where(
                MatchParticipant.user_id.in_(uids),
                Match.status == "confirmed",
                Match.is_ranked.is_(True),
                Match.confirmed_at >= start,
            )
        )
        for u, confirmed_at, team, winner in (await self.db.execute(mq)).all():
            r = rows.get(u)
            if r is None or confirmed_at is None or (period == "all" and confirmed_at < joined[u]):
                continue
            r.games += 1
            r.wins += int(team == winner)
        if period == "season":  # the season columns are the rating row itself
            for u, r in rows.items():
                r.games, r.wins = ratings[u].games_played, ratings[u].wins

        ranked = sorted(
            (r for r in rows.values() if r.provisional_left == 0),  # BR-06-25
            key=lambda r: (-r.rating, -r.season_wins, r.reached_at, str(r.user_id)),
        )
        ranks: dict[uuid.UUID, int] = {}
        prev: tuple[int, int, datetime] | None = None
        for i, r in enumerate(ranked, start=1):
            k = (r.rating, r.season_wins, r.reached_at)
            ranks[r.user_id] = ranks[ranked[i - 2].user_id] if prev == k else i
            prev = k

        offset = 0
        if cursor:
            raw, _ = decode_cursor(cursor)
            offset = int(raw) if raw.isdigit() else 0
        page = ranked[offset : offset + limit]
        need = {r.user_id for r in page} | ({user_id} if user_id in rows else set())
        profiles = {
            p.user_id: p
            for p in (
                await self.db.scalars(select(PlayerProfile).where(PlayerProfile.user_id.in_(need)))
            ).all()
        }
        private = set(
            (
                await self.db.scalars(
                    select(UserSettings.user_id).where(
                        UserSettings.user_id.in_(need), UserSettings.elo_visibility == "private"
                    )
                )
            ).all()
        )

        def row_out(r: _Row) -> LeaderboardRowOut:
            p = profiles.get(r.user_id)
            t = tier_for(r.rating)
            hidden = r.user_id in private and r.user_id != user_id  # A3
            return LeaderboardRowOut(
                rank=ranks[r.user_id],
                user_id=r.user_id,
                display_name=(p.display_name or p.full_name) if p else None,
                avatar_key=p.avatar_key if p else None,
                rating=None if hidden else r.rating,
                rating_hidden=hidden,
                tier_code=t.code,
                tier_name=t.name,
                games=r.games,
                wins=r.wins,
                losses=r.games - r.wins,
                win_pct=round(r.wins * 100 / r.games) if r.games else 0,
                delta=r.delta,
            )

        me = None
        mine = rows.get(user_id)
        if mine is not None:
            t = tier_for(mine.rating)
            me = LeaderboardMeOut(
                rank=ranks.get(user_id),
                provisional=mine.provisional_left > 0,
                provisional_left=mine.provisional_left,
                row=row_out(mine) if user_id in ranks else None,
                rating=mine.rating,
                tier_name=t.name,
                next_tier_name=t.next_name,
                to_next_tier=t.to_next,
            )
        nxt = offset + limit
        return LeaderboardOut(
            club_id=club_id,
            period=period,
            period_key=key,
            season_id=season.id,
            items=[row_out(r) for r in page],
            next_cursor=encode_cursor(nxt, "") if nxt < len(ranked) else None,
            total=len(ranked),
            me=me,
            generated_at=now,
        )
