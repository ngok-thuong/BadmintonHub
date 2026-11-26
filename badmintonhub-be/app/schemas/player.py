"""Player statistics, Elo history, match history and public profiles (F02 UC-02-01/03/04)."""

import uuid
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel

from app.models.enums import EventType
from app.schemas.match import GameOut

StatsPeriod = Literal["month", "season", "year"]


class PlayerRefOut(BaseModel):
    user_id: uuid.UUID
    display_name: str | None = None
    avatar_key: str | None = None


class BestDeltaOut(BaseModel):
    delta: int
    match_id: uuid.UUID
    at: datetime


class PartnerOut(PlayerRefOut):
    matches: int
    wins: int


class FavouriteVenueOut(BaseModel):
    venue_id: uuid.UUID
    name: str
    district_code: str | None
    sessions: int


class StatsOut(BaseModel):
    """BR-02-07. ``matches`` / ``wins`` count every confirmed match of the period; the Elo
    columns only the ranked ones."""

    period: StatsPeriod
    period_start: date
    matches: int
    wins: int
    losses: int
    win_pct: int | None  # None when no match was played
    ranked_matches: int
    elo_delta: int
    elo_delta_avg: float | None
    best_delta: BestDeltaOut | None
    win_streak: int  # consecutive ranked wins up to now, not bound to the period
    best_partner: PartnerOut | None
    favourite_venue: FavouriteVenueOut | None


class RatingEventOut(BaseModel):
    id: uuid.UUID
    created_at: datetime
    reason: str
    delta: int
    rating_before: int
    rating_after: int
    match_id: uuid.UUID | None
    note: str | None
    adjusted_by_name: str | None = None


class MatchHistoryOut(BaseModel):
    """One confirmed match seen from ``user_id``'s side (UC-02-04 "Trận")."""

    id: uuid.UUID
    club_id: uuid.UUID
    session_id: uuid.UUID | None
    event_type: EventType
    is_ranked: bool
    played_at: datetime
    venue_name: str | None
    court_label: str | None
    team: Literal["A", "B"]
    won: bool
    games_won: int
    games_lost: int
    games: list[GameOut]
    team_a: list[PlayerRefOut]
    team_b: list[PlayerRefOut]
    delta: int | None  # None for friendly matches and when the Elo is hidden (BR-02-15)


class PlayerClubOut(BaseModel):
    id: uuid.UUID
    name: str
    role: str
    role_label: str
    shared: bool  # the viewer is an active member too


class ClubRankOut(BaseModel):
    club_id: uuid.UUID
    club_name: str
    rank: int


class YearStatsOut(BaseModel):
    year: int
    matches: int
    wins: int
    losses: int
    win_pct: int | None


class PlayerOut(BaseModel):
    """UC-02-03: public profile after the privacy filter (BR-02-15)."""

    id: uuid.UUID
    is_me: bool
    display_name: str | None
    avatar_key: str | None
    bio: str | None
    handedness: str | None
    events: list[str]
    areas: list[str]
    joined_at: datetime
    elo_hidden: bool
    elo: int | None
    peak_elo: int | None
    provisional: bool
    tier_code: str | None
    tier_name: str | None
    tier_progress_pct: int | None
    next_tier_name: str | None
    to_next_tier: int | None
    clubs: list[PlayerClubOut]
    club_rank: ClubRankOut | None
    stats_year: YearStatsOut


class HeadToHeadOut(BaseModel):
    """Matches where the viewer and the player were on opposite sides."""

    player_id: uuid.UUID
    meetings: int
    my_wins: int
    their_wins: int
    my_win_pct: int | None  # singles win probability by Elo; None when either Elo is hidden
    their_win_pct: int | None
    last_match: MatchHistoryOut | None  # seen from the viewer's side
