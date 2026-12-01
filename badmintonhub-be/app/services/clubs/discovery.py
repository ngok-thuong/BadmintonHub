"""Club discovery: "Tìm CLB" (UC-03-03, ``GET /clubs/search``) and the onboarding step 3 suggestions
(UC-01-05, ``GET /clubs/suggestions``).

Only clubs with ``listed = true``, ``join_mode <> 'invite_only'`` and ``deleted_at IS NULL`` are
visible (BR-03-07). Results are ranked by the BR-03-06 match score (0–100):

    50 × max(0, 1 − |club avg Elo − my Elo| / 400)
  + 30 × (one club schedule falls in one of my time slots)
  + 20 × distance (≤ 6 km = full score, linear to 0 at 20 km); without ``near`` the club's
         ``area_code`` in my ``player_profiles.areas`` counts as near.

The candidate set is small today (listed clubs only), so filtering on name / slot and scoring run
in Python after one bounded query. Full-text search with pg_trgm is ``GET /search`` (PLAN P1-3).
"""

import unicodedata
import uuid
from dataclasses import dataclass
from datetime import time
from typing import Any

from geoalchemy2 import Geography
from sqlalchemy import Float, cast, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.models import Club, ClubMember, ClubSchedule, PlayerProfile, PlayerRating, Venue
from app.schemas.club import ClubDiscoverItem, ClubSuggestionsOut
from app.services.clubs.queries import ClubQueries
from app.services.rating.service import RatingService

NEAR_FULL_M = 6_000  # "Gần tôi (≤ 6 km)" chip and full distance score
NEAR_ZERO_M = 20_000  # distance score reaches 0 here
SAME_LEVEL_ELO = 150  # "Cùng trình độ" chip: club average within ±150 of my Elo
DEFAULT_ELO = 1200  # BR-01-18: no rating yet → 1.200
MAX_CANDIDATES = 2000
SUGGESTIONS_LIMIT = 5


def fold(text: str) -> str:
    """Lowercase, accent-free (``đ`` → ``d``) so "cau long q7" finds "Cầu Lông Q7"."""
    t = unicodedata.normalize("NFD", text.lower().replace("đ", "d"))
    return "".join(c for c in t if unicodedata.category(c) != "Mn")


def slot_of(weekday: int, start: time) -> set[str]:
    """Time slots (enums.TimeSlot) a club schedule belongs to."""
    out: set[str] = set()
    if weekday >= 6:
        out.add("weekend")
    if start < time(9, 0):
        out.add("early")
    elif time(11, 0) <= start < time(14, 0):
        out.add("noon")
    elif start >= time(17, 0):
        out.add("evening")
    return out


def match_score(
    *,
    avg_elo: int | None,
    my_elo: int,
    club_slots: set[str],
    my_slots: set[str],
    distance_m: float | None,
    area_match: bool,
) -> tuple[int, list[str]]:
    """BR-03-06. Returns (score 0–100, reasons that earned points)."""
    reasons: list[str] = []
    elo_part = 0.0
    if avg_elo is not None:
        elo_part = max(0.0, 1 - abs(avg_elo - my_elo) / 400)
        if abs(avg_elo - my_elo) <= SAME_LEVEL_ELO:
            reasons.append("elo")
    slot_part = 1.0 if club_slots & my_slots else 0.0
    if slot_part:
        reasons.append("slot")
    if distance_m is not None:
        if distance_m <= NEAR_FULL_M:
            dist_part = 1.0
        else:
            dist_part = max(0.0, (NEAR_ZERO_M - distance_m) / (NEAR_ZERO_M - NEAR_FULL_M))
        if dist_part >= 1.0:
            reasons.append("near")
    else:
        dist_part = 1.0 if area_match else 0.0
        if area_match:
            reasons.append("area")
    return round(50 * elo_part + 30 * slot_part + 20 * dist_part), reasons


@dataclass
class _Me:
    elo: int
    slots: set[str]
    areas: set[str]
    clubs: set[uuid.UUID]


class ClubDiscoveryService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.q = ClubQueries(db)

    async def _me(self, user_id: uuid.UUID) -> _Me:
        season = await RatingService(self.db).current_season()
        rating = await self.db.scalar(
            select(PlayerRating.rating).where(
                PlayerRating.user_id == user_id, PlayerRating.season_id == season.id
            )
        )
        profile = await self.db.get(PlayerProfile, user_id)
        clubs = set(
            (
                await self.db.scalars(
                    select(ClubMember.club_id).where(
                        ClubMember.user_id == user_id, ClubMember.status == "active"
                    )
                )
            ).all()
        )
        elo = rating or (profile.self_assessed_rating if profile else None) or DEFAULT_ELO
        return _Me(
            elo=int(elo),
            slots=set(profile.time_slots or []) if profile else set(),
            areas=set(profile.areas or []) if profile else set(),
            clubs=clubs,
        )

    async def _avg_elos(self, club_ids: list[uuid.UUID]) -> dict[uuid.UUID, int]:
        """F03 §6.2 average (active members, current season, not provisional), batched."""
        if not club_ids:
            return {}
        season = await RatingService(self.db).current_season()
        rows = await self.db.execute(
            select(ClubMember.club_id, func.avg(PlayerRating.rating))
            .join(PlayerRating, PlayerRating.user_id == ClubMember.user_id)
            .where(
                ClubMember.club_id.in_(club_ids),
                ClubMember.status == "active",
                PlayerRating.season_id == season.id,
                PlayerRating.provisional_left == 0,
            )
            .group_by(ClubMember.club_id)
        )
        return {cid: round(float(v)) for cid, v in rows.all() if v is not None}

    async def _ranked(
        self,
        me: _Me,
        *,
        q: str | None = None,
        near: tuple[float, float] | None = None,
        same_level: int | None = None,
        slot: str | None = None,
        mode: str | None = None,
        near_only: bool = False,
        exclude_member: bool = False,
    ) -> list[ClubDiscoverItem]:
        dist_col: Any
        if near is not None:
            lat, lng = near
            pt = cast(func.ST_SetSRID(func.ST_MakePoint(lng, lat), 4326), Geography(srid=4326))
            dist_col = cast(func.ST_Distance(Venue.location, pt), Float)
        else:
            dist_col = cast(None, Float)
        stmt = (
            select(Club, dist_col.label("dist"))
            .outerjoin(Venue, Venue.id == Club.home_venue_id)
            .where(
                Club.listed.is_(True), Club.join_mode != "invite_only", Club.deleted_at.is_(None)
            )
            .order_by(Club.created_at, Club.id)
            .limit(MAX_CANDIDATES)
        )
        if mode is not None:
            stmt = stmt.where(Club.join_mode == mode)
        rows = (await self.db.execute(stmt)).all()
        if q:
            needle = fold(q.strip())
            rows = [r for r in rows if needle in fold(r[0].name)]
        if exclude_member:
            rows = [r for r in rows if r[0].id not in me.clubs]
        if near_only:
            rows = [r for r in rows if r[1] is not None and r[1] <= NEAR_FULL_M]
        ids = [r[0].id for r in rows]
        schedules = await self.q.schedules(ids)
        sched_rows = (
            await self.db.execute(
                select(ClubSchedule.club_id, ClubSchedule.weekday, ClubSchedule.start_time).where(
                    ClubSchedule.club_id.in_(ids)
                )
            )
            if ids
            else None
        )
        club_slots: dict[uuid.UUID, set[str]] = {cid: set() for cid in ids}
        for cid, wd, st in sched_rows.all() if sched_rows is not None else []:
            club_slots[cid] |= slot_of(wd, st)
        if slot is not None:
            rows = [r for r in rows if slot in club_slots[r[0].id]]
            ids = [r[0].id for r in rows]
        avg = await self._avg_elos(ids)
        if same_level is not None:
            rows = [
                r
                for r in rows
                if r[0].id in avg and abs(avg[r[0].id] - same_level) <= SAME_LEVEL_ELO
            ]
            ids = [r[0].id for r in rows]
        counts = await self.q.member_counts(ids)
        venues = await self.q.venues(r[0].home_venue_id for r in rows)
        items: list[ClubDiscoverItem] = []
        for club, dist in rows:
            score, reasons = match_score(
                avg_elo=avg.get(club.id),
                my_elo=same_level or me.elo,
                club_slots=club_slots[club.id],
                my_slots=me.slots,
                distance_m=dist,
                area_match=club.area_code is not None and club.area_code in me.areas,
            )
            items.append(
                ClubDiscoverItem(
                    id=club.id,
                    name=club.name,
                    slug=club.slug,
                    monogram=club.monogram,
                    color=club.color,
                    area_code=club.area_code,
                    member_count=counts[club.id],
                    avg_elo=avg.get(club.id),
                    join_mode=club.join_mode,
                    schedules=schedules[club.id],
                    home_venue=venues.get(club.home_venue_id) if club.home_venue_id else None,
                    elo_min=club.elo_min,
                    elo_max=club.elo_max,
                    distance_m=round(dist) if dist is not None else None,
                    match_score=score,
                    match_reasons=reasons,
                    is_member=club.id in me.clubs,
                )
            )
        items.sort(key=lambda i: (-i.match_score, str(i.id)))
        return items

    async def search(
        self,
        user_id: uuid.UUID,
        page: PageParams,
        *,
        q: str | None = None,
        near: tuple[float, float] | None = None,
        near_only: bool = False,
        elo: int | None = None,
        slot: str | None = None,
        mode: str | None = None,
    ) -> Page[ClubDiscoverItem]:
        """UC-03-03. Cursor = (match_score, id) of the last item, descending score then id."""
        if near_only and near is None:
            raise AppError(
                422, "VALIDATION_ERROR", "Cần vị trí để lọc CLB gần bạn.", {"field": "near"}
            )
        me = await self._me(user_id)
        items = await self._ranked(
            me, q=q, near=near, near_only=near_only, same_level=elo, slot=slot, mode=mode
        )
        if page.cursor:
            k, id_ = decode_cursor(page.cursor)
            try:
                ks, kid = int(k), str(uuid.UUID(id_))
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            items = [i for i in items if (-i.match_score, str(i.id)) > (-ks, kid)]
        nxt = None
        if len(items) > page.limit:
            items = items[: page.limit]
            nxt = encode_cursor(items[-1].match_score, items[-1].id)
        return Page[ClubDiscoverItem](items=items, next_cursor=nxt)

    async def suggestions(
        self, user_id: uuid.UUID, *, near: tuple[float, float] | None = None
    ) -> ClubSuggestionsOut:
        """UC-01-05 step 2: up to 5 clubs I am not in, best match first (empty → block hidden)."""
        me = await self._me(user_id)
        items = await self._ranked(me, near=near, exclude_member=True)
        return ClubSuggestionsOut(items=items[:SUGGESTIONS_LIMIT])
