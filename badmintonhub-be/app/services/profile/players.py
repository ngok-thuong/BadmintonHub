"""Player statistics, Elo / match history and public profiles (F02 UC-02-01/03/04).

Read-only. Everything counts ``confirmed`` matches only (BR-02-07); a ``void`` match leaves the
numbers the moment it is voided. Periods are cut on ``matches.confirmed_at`` in Asia/Ho_Chi_Minh,
like the club leaderboard (F06 UC-06-08), so the two screens agree.
"""

import uuid
from collections import defaultdict
from collections.abc import Sequence
from datetime import UTC, date, datetime, time

from sqlalchemy import and_, exists, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.pagination import Page, decode_cursor, encode_cursor
from app.core.permissions import ROLE_LABELS
from app.models import (
    Club,
    ClubMember,
    ClubMemberRole,
    Match,
    MatchGame,
    MatchParticipant,
    PlayerProfile,
    PlayerRating,
    RatingEvent,
    Session,
    SessionRegistration,
    User,
    UserBlock,
    UserSettings,
    Venue,
)
from app.schemas.match import GameOut
from app.schemas.player import (
    BestDeltaOut,
    ClubRankOut,
    FavouriteVenueOut,
    HeadToHeadOut,
    MatchHistoryOut,
    PartnerOut,
    PlayerClubOut,
    PlayerOut,
    PlayerRefOut,
    RatingEventOut,
    StatsOut,
    YearStatsOut,
)
from app.services.matches.leaderboard import month_start
from app.services.rating.elo import expected_score, round_half_away
from app.services.rating.service import RatingService, tier_for
from app.services.sessions.rules import VN_TZ, local_date

PARTNER_MIN_MATCHES = 3  # BR-02-07
STREAK_SCAN = 200


def player_not_found() -> AppError:
    return AppError(404, "PLAYER_NOT_FOUND", "Không tìm thấy người chơi.")


def _name(p: PlayerProfile | None) -> str | None:
    return (p.display_name or p.full_name) if p else None


def _pct(wins: int, total: int) -> int | None:
    return round_half_away(wins * 100 / total) if total else None


class PlayerService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    # ------------------------------------------------------------------ access
    async def visible_user(self, viewer_id: uuid.UUID, user_id: uuid.UUID) -> User:
        """UC-02-03 E1/E2: unknown, deleted or blocked (either way) → the same 404."""
        u = await self.db.get(User, user_id)
        if u is None or u.status != "active" or u.deleted_at is not None:
            raise player_not_found()
        if viewer_id != user_id and await self.db.scalar(
            select(
                exists().where(
                    or_(
                        and_(UserBlock.blocker_id == viewer_id, UserBlock.blocked_id == user_id),
                        and_(UserBlock.blocker_id == user_id, UserBlock.blocked_id == viewer_id),
                    )
                )
            )
        ):
            raise player_not_found()
        return u

    async def _club_ids(self, user_id: uuid.UUID) -> set[uuid.UUID]:
        return set(
            (
                await self.db.scalars(
                    select(ClubMember.club_id).where(
                        ClubMember.user_id == user_id, ClubMember.status == "active"
                    )
                )
            ).all()
        )

    async def elo_visible(self, viewer_id: uuid.UUID, user_id: uuid.UUID) -> bool:
        """BR-02-15 on profile, history and head-to-head."""
        if viewer_id == user_id:
            return True
        s = await self.db.get(UserSettings, user_id)
        visibility = s.elo_visibility if s else "club_members"
        if visibility == "public":
            return True
        if visibility == "private":
            return False
        return bool(await self._club_ids(viewer_id) & await self._club_ids(user_id))

    async def require_elo(self, viewer_id: uuid.UUID, user_id: uuid.UUID) -> None:
        if not await self.elo_visible(viewer_id, user_id):
            raise AppError(403, "ELO_HIDDEN", "Người chơi này đã ẩn Elo.")

    # ------------------------------------------------------------------- stats
    async def _played(
        self, user_id: uuid.UUID, since: datetime | None = None
    ) -> list[tuple[Match, MatchParticipant]]:
        q = (
            select(Match, MatchParticipant)
            .join(MatchParticipant, MatchParticipant.match_id == Match.id)
            .where(MatchParticipant.user_id == user_id, Match.status == "confirmed")
            .order_by(Match.confirmed_at.desc(), Match.id.desc())
        )
        if since is not None:
            q = q.where(Match.confirmed_at >= since)
        return [(m, p) for m, p in (await self.db.execute(q)).all()]

    async def stats(
        self, user_id: uuid.UUID, period: str, *, now: datetime | None = None
    ) -> StatsOut:
        now = now or utcnow()
        today = local_date(now)
        if period == "month":
            start = month_start(today)
        elif period == "year":
            start = datetime.combine(today.replace(month=1, day=1), time(0), VN_TZ).astimezone(UTC)
        else:
            season = await RatingService(self.db).current_season()
            start = datetime.combine(season.starts_on, time(0), VN_TZ).astimezone(UTC)
        played = await self._played(user_id, start)
        wins = sum(1 for m, p in played if m.winner_team == p.team)
        ranked = [(m, p) for m, p in played if m.is_ranked and p.delta is not None]
        delta = sum(p.delta or 0 for _, p in ranked)
        best = max(ranked, key=lambda mp: (mp[1].delta or 0, mp[0].confirmed_at), default=None)
        return StatsOut(
            period=period,
            period_start=local_date(start),
            matches=len(played),
            wins=wins,
            losses=len(played) - wins,
            win_pct=_pct(wins, len(played)),
            ranked_matches=len(ranked),
            elo_delta=delta,
            elo_delta_avg=round(delta / len(ranked), 1) if ranked else None,
            best_delta=BestDeltaOut(
                delta=best[1].delta or 0,
                match_id=best[0].id,
                at=best[0].confirmed_at or best[0].created_at,
            )
            if best is not None and (best[1].delta or 0) > 0
            else None,
            win_streak=await self._win_streak(user_id),
            best_partner=await self._best_partner(user_id, played),
            favourite_venue=await self._favourite_venue(user_id, start),
        )

    async def _win_streak(self, user_id: uuid.UUID) -> int:
        rows = (
            await self.db.execute(
                select(MatchParticipant.team, Match.winner_team)
                .join(Match, Match.id == MatchParticipant.match_id)
                .where(
                    MatchParticipant.user_id == user_id,
                    Match.status == "confirmed",
                    Match.is_ranked.is_(True),
                )
                .order_by(Match.confirmed_at.desc(), Match.id.desc())
                .limit(STREAK_SCAN)
            )
        ).all()
        n = 0
        for team, winner in rows:
            if team != winner:
                break
            n += 1
        return n

    async def _best_partner(
        self, user_id: uuid.UUID, played: Sequence[tuple[Match, MatchParticipant]]
    ) -> PartnerOut | None:
        mine = {m.id: (p.team, m.winner_team == p.team) for m, p in played}
        if not mine:
            return None
        rows = (
            await self.db.execute(
                select(MatchParticipant.match_id, MatchParticipant.user_id, MatchParticipant.team)
                .where(
                    MatchParticipant.match_id.in_(list(mine)), MatchParticipant.user_id != user_id
                )
                .order_by(MatchParticipant.match_id, MatchParticipant.user_id)
            )
        ).all()
        together: dict[uuid.UUID, list[int]] = defaultdict(lambda: [0, 0])
        for match_id, other, team in rows:
            my_team, won = mine[match_id]
            if team == my_team:
                together[other][0] += 1
                together[other][1] += int(won)
        ok = [(u, n, w) for u, (n, w) in together.items() if n >= PARTNER_MIN_MATCHES]
        if not ok:
            return None
        # Highest win rate, then most matches together, then a stable id order.
        u, n, w = min(ok, key=lambda x: (-x[2] / x[1], -x[1], str(x[0])))
        p = await self.db.get(PlayerProfile, u)
        return PartnerOut(
            user_id=u,
            display_name=_name(p),
            avatar_key=p.avatar_key if p else None,
            matches=n,
            wins=w,
        )

    async def _favourite_venue(
        self, user_id: uuid.UUID, since: datetime
    ) -> FavouriteVenueOut | None:
        n = func.count(SessionRegistration.id)
        row = (
            await self.db.execute(
                select(Venue, n)
                .join(Session, Session.venue_id == Venue.id)
                .join(SessionRegistration, SessionRegistration.session_id == Session.id)
                .where(
                    SessionRegistration.user_id == user_id,
                    SessionRegistration.status == "checked_in",
                    Session.start_at >= since,
                )
                .group_by(Venue.id)
                .order_by(n.desc(), Venue.name)
                .limit(1)
            )
        ).first()
        if row is None:
            return None
        v, count = row
        return FavouriteVenueOut(
            venue_id=v.id, name=v.name, district_code=v.district_code, sessions=count
        )

    # ------------------------------------------------------------ Elo history
    async def rating_events(
        self,
        user_id: uuid.UUID,
        *,
        cursor: str | None,
        limit: int,
        season_id: uuid.UUID | None = None,
        since: datetime | None = None,
    ) -> Page[RatingEventOut]:
        q = select(RatingEvent).where(RatingEvent.user_id == user_id)
        if season_id is not None:
            q = q.where(RatingEvent.season_id == season_id)
        if since is not None:
            q = q.where(RatingEvent.created_at >= since)
        if cursor:
            at, id_ = decode_cursor(cursor)
            try:
                key = (datetime.fromisoformat(at), uuid.UUID(id_))
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            q = q.where(
                or_(
                    RatingEvent.created_at < key[0],
                    and_(RatingEvent.created_at == key[0], RatingEvent.id < key[1]),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(RatingEvent.created_at.desc(), RatingEvent.id.desc()).limit(
                        limit + 1
                    )
                )
            ).all()
        )
        page = rows[:limit]
        adjusters = await self._profiles([e.adjusted_by for e in page if e.adjusted_by])
        return Page[RatingEventOut](
            items=[
                RatingEventOut(
                    id=e.id,
                    created_at=e.created_at,
                    reason=e.reason,
                    delta=e.delta,
                    rating_before=e.rating_before,
                    rating_after=e.rating_after,
                    match_id=e.match_id,
                    note=e.note,
                    adjusted_by_name=_name(adjusters.get(e.adjusted_by)) if e.adjusted_by else None,
                )
                for e in page
            ],
            next_cursor=encode_cursor(page[-1].created_at.isoformat(), page[-1].id)
            if len(rows) > limit
            else None,
        )

    # ---------------------------------------------------------- match history
    async def _profiles(self, user_ids: Sequence[uuid.UUID]) -> dict[uuid.UUID, PlayerProfile]:
        if not user_ids:
            return {}
        return {
            p.user_id: p
            for p in (
                await self.db.scalars(
                    select(PlayerProfile).where(PlayerProfile.user_id.in_(list(set(user_ids))))
                )
            ).all()
        }

    async def _history(
        self, matches: Sequence[Match], user_id: uuid.UUID, *, show_delta: bool
    ) -> list[MatchHistoryOut]:
        """``matches`` seen from ``user_id``'s side (who must have played in all of them)."""
        if not matches:
            return []
        ids = [m.id for m in matches]
        parts: dict[uuid.UUID, list[MatchParticipant]] = defaultdict(list)
        for p in (
            await self.db.scalars(
                select(MatchParticipant)
                .where(MatchParticipant.match_id.in_(ids))
                .order_by(MatchParticipant.team, MatchParticipant.position)
            )
        ).all():
            parts[p.match_id].append(p)
        games: dict[uuid.UUID, list[MatchGame]] = defaultdict(list)
        for g in (
            await self.db.scalars(
                select(MatchGame).where(MatchGame.match_id.in_(ids)).order_by(MatchGame.game_no)
            )
        ).all():
            games[g.match_id].append(g)
        profiles = await self._profiles([p.user_id for ps in parts.values() for p in ps])
        session_ids = [m.session_id for m in matches if m.session_id]
        venues: dict[uuid.UUID, str] = {}
        if session_ids:
            venues = {
                sid: name
                for sid, name in (
                    await self.db.execute(
                        select(Session.id, Venue.name)
                        .join(Venue, Venue.id == Session.venue_id)
                        .where(Session.id.in_(session_ids))
                    )
                ).all()
            }

        def person(p: MatchParticipant) -> PlayerRefOut:
            pr = profiles.get(p.user_id)
            return PlayerRefOut(
                user_id=p.user_id, display_name=_name(pr), avatar_key=pr.avatar_key if pr else None
            )

        out = []
        for m in matches:
            mine = next(p for p in parts[m.id] if p.user_id == user_id)
            gs = games[m.id]
            won_games = sum(1 for g in gs if g.winner_team == mine.team)
            out.append(
                MatchHistoryOut(
                    id=m.id,
                    club_id=m.club_id,
                    session_id=m.session_id,
                    event_type=m.event_type,
                    is_ranked=m.is_ranked,
                    played_at=m.ended_at or m.confirmed_at or m.created_at,
                    venue_name=venues.get(m.session_id) if m.session_id else None,
                    court_label=m.court_label,
                    team=mine.team,
                    won=m.winner_team == mine.team,
                    games_won=won_games,
                    games_lost=len(gs) - won_games,
                    games=[
                        GameOut(no=g.game_no, a=g.score_a, b=g.score_b, w=g.winner_team) for g in gs
                    ],
                    team_a=[person(p) for p in parts[m.id] if p.team == "A"],
                    team_b=[person(p) for p in parts[m.id] if p.team == "B"],
                    delta=mine.delta if show_delta and m.is_ranked else None,
                )
            )
        return out

    async def matches(
        self, user_id: uuid.UUID, *, cursor: str | None, limit: int, show_delta: bool = True
    ) -> Page[MatchHistoryOut]:
        q = (
            select(Match)
            .join(MatchParticipant, MatchParticipant.match_id == Match.id)
            .where(MatchParticipant.user_id == user_id, Match.status == "confirmed")
        )
        if cursor:
            at, id_ = decode_cursor(cursor)
            try:
                key = (datetime.fromisoformat(at), uuid.UUID(id_))
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            q = q.where(
                or_(
                    Match.confirmed_at < key[0],
                    and_(Match.confirmed_at == key[0], Match.id < key[1]),
                )
            )
        rows = list(
            (
                await self.db.scalars(
                    q.order_by(Match.confirmed_at.desc(), Match.id.desc()).limit(limit + 1)
                )
            ).all()
        )
        page = rows[:limit]
        last = page[-1] if page else None
        return Page[MatchHistoryOut](
            items=await self._history(page, user_id, show_delta=show_delta),
            next_cursor=encode_cursor((last.confirmed_at or last.created_at).isoformat(), last.id)
            if last is not None and len(rows) > limit
            else None,
        )

    # ---------------------------------------------------------- public profile
    async def _clubs(
        self, viewer_id: uuid.UUID, user_id: uuid.UUID
    ) -> tuple[list[PlayerClubOut], set[uuid.UUID]]:
        mine = await self._club_ids(viewer_id)
        rows = (
            await self.db.execute(
                select(Club.id, Club.name, ClubMemberRole.role, ClubMember.is_primary)
                .join(ClubMember, ClubMember.club_id == Club.id)
                .outerjoin(
                    ClubMemberRole,
                    and_(
                        ClubMemberRole.club_member_id == ClubMember.id,
                        ClubMemberRole.revoked_at.is_(None),
                    ),
                )
                .where(ClubMember.user_id == user_id, ClubMember.status == "active")
                .order_by(ClubMember.is_primary.desc(), ClubMember.joined_at)
            )
        ).all()
        clubs = [
            PlayerClubOut(
                id=cid,
                name=name,
                role=role or "member",
                role_label=ROLE_LABELS.get(role or "member", "Thành viên"),
                shared=cid in mine,
            )
            for cid, name, role, _ in rows
        ]
        return clubs, {c.id for c in clubs if c.shared}

    async def _club_rank(
        self, clubs: Sequence[PlayerClubOut], pr: PlayerRating
    ) -> ClubRankOut | None:
        """ "#2 CLB": the best rank among the clubs shared with the viewer. Rank = 1 + members
        with a higher Elo (provisional ones are off the board, BR-06-25); the leaderboard's
        tie-breakers (season wins, who got there first) are not applied here."""
        shared = [c for c in clubs if c.shared]
        if not shared or pr.provisional_left > 0:
            return None
        other = aliased(PlayerRating)
        rows = dict(
            (
                await self.db.execute(
                    select(ClubMember.club_id, func.count(other.id))
                    .join(other, other.user_id == ClubMember.user_id)
                    .where(
                        ClubMember.club_id.in_([c.id for c in shared]),
                        ClubMember.status == "active",
                        other.season_id == pr.season_id,
                        other.provisional_left == 0,
                        other.rating > pr.rating,
                    )
                    .group_by(ClubMember.club_id)
                )
            ).all()
        )
        best = min(shared, key=lambda c: rows.get(c.id, 0))
        return ClubRankOut(club_id=best.id, club_name=best.name, rank=rows.get(best.id, 0) + 1)

    async def player(
        self, viewer_id: uuid.UUID, user_id: uuid.UUID, *, now: datetime | None = None
    ) -> PlayerOut:
        u = await self.visible_user(viewer_id, user_id)
        p = await self.db.get(PlayerProfile, user_id)
        clubs, _ = await self._clubs(viewer_id, user_id)
        visible = await self.elo_visible(viewer_id, user_id)
        pr = await RatingService(self.db).current_rating(user_id) if visible else None
        t = tier_for(pr.rating) if pr else None
        year = local_date(now or utcnow()).year
        played = await self._played(
            user_id, datetime.combine(date(year, 1, 1), time(0), VN_TZ).astimezone(UTC)
        )
        wins = sum(1 for m, mp in played if m.winner_team == mp.team)
        return PlayerOut(
            id=u.id,
            is_me=viewer_id == user_id,
            display_name=_name(p),
            avatar_key=p.avatar_key if p else None,
            bio=p.bio if p else None,
            handedness=p.handedness if p else None,
            events=list(p.events or []) if p else [],
            areas=list(p.areas or []) if p else [],
            joined_at=u.created_at,
            elo_hidden=not visible,
            elo=pr.rating if pr else None,
            peak_elo=pr.peak_rating if pr else None,
            provisional=bool(pr and pr.provisional_left > 0),
            tier_code=t.code if t else None,
            tier_name=t.name if t else None,
            tier_progress_pct=t.progress_pct if t else None,
            next_tier_name=t.next_name if t else None,
            to_next_tier=t.to_next if t else None,
            clubs=clubs,
            club_rank=await self._club_rank(clubs, pr) if pr else None,
            stats_year=YearStatsOut(
                year=year,
                matches=len(played),
                wins=wins,
                losses=len(played) - wins,
                win_pct=_pct(wins, len(played)),
            ),
        )

    async def head_to_head(self, viewer_id: uuid.UUID, user_id: uuid.UUID) -> HeadToHeadOut:
        await self.visible_user(viewer_id, user_id)
        me, them = aliased(MatchParticipant), aliased(MatchParticipant)
        rows = list(
            (
                await self.db.execute(
                    select(Match, me.team)
                    .join(me, me.match_id == Match.id)
                    .join(them, them.match_id == Match.id)
                    .where(
                        me.user_id == viewer_id,
                        them.user_id == user_id,
                        me.team != them.team,
                        Match.status == "confirmed",
                    )
                    .order_by(Match.confirmed_at.desc(), Match.id.desc())
                )
            ).all()
        )
        my_wins = sum(1 for m, team in rows if m.winner_team == team)
        my_pct = their_pct = None
        if viewer_id != user_id and await self.elo_visible(viewer_id, user_id):
            ratings = RatingService(self.db)
            mine, theirs = (
                await ratings.current_rating(viewer_id),
                await ratings.current_rating(user_id),
            )
            if mine is not None and theirs is not None:
                my_pct = round_half_away(expected_score(mine.rating, theirs.rating) * 100)
                their_pct = 100 - my_pct
        last = await self._history([rows[0][0]], viewer_id, show_delta=True) if rows else []
        return HeadToHeadOut(
            player_id=user_id,
            meetings=len(rows),
            my_wins=my_wins,
            their_wins=len(rows) - my_wins,
            my_win_pct=my_pct,
            their_win_pct=their_pct,
            last_match=last[0] if last else None,
        )
