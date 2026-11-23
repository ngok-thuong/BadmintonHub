"""Matches, live scoring, confirmations, Elo and leaderboard API schemas (F06 §7)."""

import uuid
from datetime import datetime
from typing import Literal

from pydantic import AwareDatetime, BaseModel, Field, model_validator

from app.models.enums import (
    ClientEventKind,
    ConfirmDecision,
    ConfirmMethod,
    EventType,
    LeaderboardPeriod,
    MatchLifecycle,
    ServeSide,
    Team,
)

TeamIds = list[uuid.UUID]


# ------------------------------------------------------------------ shared pieces
class GameIn(BaseModel):
    a: int = Field(ge=0, le=99)
    b: int = Field(ge=0, le=99)


class GameOut(BaseModel):
    no: int
    a: int
    b: int
    w: Team


class EloPreviewOut(BaseModel):
    """UC-06-01 step 5 / UC-06-04 step 1: team sums / averages, E_A and the Δ either way."""

    sum_a: int
    sum_b: int
    avg_a: float
    avg_b: float
    diff: int
    expected_a: float
    win_pct_a: int
    win_pct_b: int
    delta_if_a_wins: int
    delta_if_b_wins: int
    label: str


class PlayerBrief(BaseModel):
    user_id: uuid.UUID
    display_name: str | None = None
    avatar_key: str | None = None
    gender: str | None = None
    rating: int | None = None
    provisional: bool = False


class BenchPlayerOut(PlayerBrief):
    waited_turns: int = 0
    fits: bool | None = None  # against ?event_type


class ParticipantOut(PlayerBrief):
    team: Team
    position: int
    rating_before: int
    rating_after: int | None = None
    delta: int | None = None


class LiveStateOut(BaseModel):
    game_no: int
    score_a: int
    score_b: int
    server_team: Team
    server_side: ServeSide
    server_position: int
    receiver_position: int
    games: list[GameOut]
    games_won_a: int
    games_won_b: int
    phase: str
    paused: bool
    a_on_left: bool
    break_seconds: int
    can_undo: bool
    undo_target_seq: int | None


class ConfirmationOut(BaseModel):
    team: Team
    user_id: uuid.UUID
    display_name: str | None = None
    method: ConfirmMethod
    decision: ConfirmDecision
    note: str | None = None
    created_at: datetime


class MatchOut(BaseModel):
    id: uuid.UUID
    session_id: uuid.UUID | None
    club_id: uuid.UUID
    event_type: EventType
    is_ranked: bool
    best_of: int
    points_to_win: int
    point_cap: int
    court_label: str | None
    scorer_id: uuid.UUID
    scorer_locked: bool  # a device holds the scoring lock (BR-06-14)
    status: MatchLifecycle
    winner_team: Team | None
    started_at: datetime | None
    ended_at: datetime | None
    k_factor: int
    expected_a: float | None
    end_reason: str | None
    confirm_deadline_at: datetime | None
    confirmed_at: datetime | None
    void_reason: str | None
    last_seq: int
    created_by: uuid.UUID
    created_at: datetime
    participants: list[ParticipantOut]
    games: list[GameOut]
    state: LiveStateOut | None = None
    confirmations: list[ConfirmationOut] = Field(default_factory=list)
    preview: EloPreviewOut | None = None  # expected Elo while not yet rated


# ------------------------------------------------------------------ create / results
class _Lineup(BaseModel):
    event_type: EventType
    team_a: TeamIds = Field(min_length=1, max_length=2)
    team_b: TeamIds = Field(min_length=1, max_length=2)
    court_label: str | None = Field(default=None, min_length=1, max_length=40)
    is_ranked: bool | None = None  # BR-06-21: default = sessions.ranked_default
    best_of: Literal[1, 3] = 3
    points_to_win: Literal[11, 15, 21] = 21
    point_cap: int | None = Field(default=None, ge=11, le=30)  # default points_to_win + 9

    @model_validator(mode="after")
    def _check(self) -> "_Lineup":
        n = 1 if self.event_type in ("MS", "WS") else 2
        if len(self.team_a) != n or len(self.team_b) != n:
            raise ValueError(f"Nội dung {self.event_type} cần {n} người mỗi đội.")
        if len({*self.team_a, *self.team_b}) != 2 * n:
            raise ValueError("Một người không thể xuất hiện hai lần trong trận.")
        if self.point_cap is not None and self.point_cap < self.points_to_win:
            raise ValueError("point_cap phải lớn hơn hoặc bằng points_to_win.")
        return self


class MatchCreate(_Lineup):
    scorer_id: uuid.UUID | None = None  # A1: default = the creator
    # A3: line-up bookmark for the next turn of a busy court (COURT_BUSY is checked at start).
    queue: bool = False


class MatchResultCreate(_Lineup):
    games: list[GameIn] = Field(min_length=1, max_length=5)
    started_at: AwareDatetime | None = None
    ended_at: AwareDatetime | None = None


class SuggestIn(BaseModel):
    event_type: EventType
    locked: TeamIds = Field(default_factory=list, max_length=4)
    seed: int | None = None
    mode: Literal["balanced", "random"] = "balanced"


class SuggestOut(BaseModel):
    event_type: EventType
    mode: str
    seed: int
    team_a: list[BenchPlayerOut]
    team_b: list[BenchPlayerOut]
    preview: EloPreviewOut


class RatingPreviewIn(BaseModel):
    team_a: TeamIds = Field(min_length=1, max_length=2)
    team_b: TeamIds = Field(min_length=1, max_length=2)
    k_factor: int = Field(default=32, ge=1, le=64)


# ------------------------------------------------------------------ live scoring
class ScoreEventIn(BaseModel):
    client_event_id: uuid.UUID
    seq: int = Field(ge=1)
    kind: ClientEventKind
    team: Team | None = None  # point: rally winner; serve_change: team that should serve
    reverts_seq: int | None = Field(default=None, ge=1)  # undo (D-06-01)
    # Optional client view of the state after the event (BR-06-13): checked against the
    # server replay, a difference is SCORE_STATE_MISMATCH.
    score_a_after: int | None = Field(default=None, ge=0)
    score_b_after: int | None = Field(default=None, ge=0)
    server_team: Team | None = None
    server_side: ServeSide | None = None
    occurred_at: AwareDatetime | None = None

    @model_validator(mode="after")
    def _team(self) -> "ScoreEventIn":
        if self.kind == "point" and self.team is None:
            raise ValueError("Sự kiện point cần team.")
        return self


class EventsIn(BaseModel):
    events: list[ScoreEventIn] = Field(min_length=1, max_length=200)


class RejectedEventOut(BaseModel):
    seq: int
    code: str
    message: str


class EventsAckOut(BaseModel):
    accepted: list[int]
    duplicates: list[int]
    rejected: list[RejectedEventOut]
    last_seq: int
    status: MatchLifecycle
    state: LiveStateOut


class ScoreEventOut(BaseModel):
    seq: int
    game_no: int
    kind: str
    team: Team | None
    score_a_after: int
    score_b_after: int
    server_team: Team | None
    server_side: ServeSide | None
    client_event_id: uuid.UUID | None
    reverts_seq: int | None
    occurred_at: datetime
    received_at: datetime


class ScorerIn(BaseModel):
    user_id: uuid.UUID | None = None  # default: the caller takes the lock on this device


class ConfirmQrOut(BaseModel):
    token: str
    expires_at: datetime


# ------------------------------------------------------------------ confirmation / disputes
class ConfirmIn(BaseModel):
    team: Team
    decision: ConfirmDecision = "confirm"
    method: ConfirmMethod = "tap"
    qr_token: str | None = Field(default=None, max_length=200)
    note: str | None = Field(default=None, max_length=500)


class ResolveIn(BaseModel):
    action: Literal["keep", "edit", "void"]
    games: list[GameIn] | None = Field(default=None, min_length=1, max_length=5)
    note: str = Field(min_length=3, max_length=500)

    @model_validator(mode="after")
    def _games(self) -> "ResolveIn":
        if self.action == "edit" and not self.games:
            raise ValueError("Cần nhập lại điểm từng game khi sửa kết quả.")
        return self


class VoidIn(BaseModel):
    reason: str = Field(min_length=3, max_length=300)


# ------------------------------------------------------------------ Elo / leaderboard
class RatingAdjustIn(BaseModel):
    delta: int = Field(ge=-1000, le=1000)
    note: str = Field(default="", max_length=1000)


class RatingAdjustOut(BaseModel):
    user_id: uuid.UUID
    rating_before: int
    rating_after: int
    delta: int
    note: str
    tier_before: str
    tier_after: str
    created_at: datetime


class LeaderboardRowOut(BaseModel):
    rank: int
    user_id: uuid.UUID
    display_name: str | None
    avatar_key: str | None
    rating: int | None  # None when elo_visibility = private (still ranked, A3)
    rating_hidden: bool
    tier_code: str
    tier_name: str
    games: int
    wins: int
    losses: int
    win_pct: int
    delta: int  # Σ rating_events.delta in the period
    rank_change: int | None = None  # needs leaderboard_snapshots (D-06-07, P1)


class LeaderboardMeOut(BaseModel):
    rank: int | None  # None while provisional
    provisional: bool
    provisional_left: int
    row: LeaderboardRowOut | None
    rating: int
    tier_name: str
    next_tier_name: str | None
    to_next_tier: int | None


class LeaderboardOut(BaseModel):
    club_id: uuid.UUID
    period: LeaderboardPeriod
    period_key: str
    season_id: uuid.UUID
    items: list[LeaderboardRowOut]
    next_cursor: str | None
    total: int
    me: LeaderboardMeOut | None
    generated_at: datetime
