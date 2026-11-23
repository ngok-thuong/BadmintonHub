"""BWF rally-point scoring engine (F06 §3.2, BR-06-05…12). Pure: no DB, no clock, no I/O.

The server replays the client event log (``point`` / ``undo`` / ``serve_change`` / ``pause`` /
``resume``, ordered by ``seq``) through this engine to validate each batch and to derive the
score, the serving side, the finished games and the ``game_end`` / ``match_end`` /
``switch_ends`` rows. The Flutter app runs a copy
(``badmintonhub-fe/mobile/lib/features/matches/domain/scoring_engine.dart``) for instant
feedback; both follow the table in F06 §3.2:

1. rally point; 2. a game is won at ``points_to_win`` with a 2-point lead or at ``point_cap``;
3. deuce from 20–20, at 29–29 the 30th point wins; 4. the rally winner serves next;
5. serving side's score even → right box, odd → left box; 6. the serving side wins → its server
swaps boxes, receivers stay; receivers win → they take the serve, nobody moves; 7. the server is
the player standing in the box matching the score parity; 8. ``⌈best_of/2⌉`` games win the
match; 9. the game winner serves first in the next game, from 0–0; 10. 60 s interval when the
leader first reaches 11 (half of ``points_to_win``, rounded up), 120 s between games;
11. change ends after each game and at that interval in the deciding game; 12. nothing scores
once the match is decided.

Undo (BR-06-08/09) is one stack for the whole match over ``point`` and ``serve_change``; undoing
a game-ending point re-opens that game, undoing the match point re-opens the match.
"""

from collections.abc import Iterable
from dataclasses import dataclass, field, replace
from typing import Literal

Team = Literal["A", "B"]
Side = Literal["left", "right"]
Phase = Literal["normal", "deuce", "golden_point", "game_point", "match_point", "finished"]

INTERVAL_SECONDS = 60
BETWEEN_GAMES_SECONDS = 120


def other(t: Team) -> Team:
    return "B" if t == "A" else "A"


@dataclass(frozen=True)
class Rules:
    best_of: int = 3
    points_to_win: int = 21
    point_cap: int = 30

    def __post_init__(self) -> None:
        if self.best_of < 1 or self.best_of % 2 == 0:
            raise ValueError("best_of must be odd")
        if not 1 <= self.points_to_win <= self.point_cap:
            raise ValueError("need 1 <= points_to_win <= point_cap")

    @property
    def games_to_win(self) -> int:
        return (self.best_of + 1) // 2

    @property
    def interval_at(self) -> int:
        return (self.points_to_win + 1) // 2  # 11 for 21-point games

    def game_over(self, w: int, loser: int) -> bool:
        """Rule 2/3: ``w`` points against ``loser`` ends the game for the side with ``w``."""
        return (w >= self.points_to_win and w - loser >= 2) or w >= self.point_cap


def default_cap(points_to_win: int) -> int:
    """BR-06-05: ``point_cap`` defaults to ``points_to_win + 9``, at most 30."""
    return min(points_to_win + 9, 30)


def valid_game_score(a: int, b: int, rules: Rules) -> bool:
    """F06 §3.2 "valid final scores": the game ends exactly at this score and not one rally
    earlier (21–18, 22–20, 30–29 are valid; 21–20, 23–20, 31–29 are not)."""
    if a < 0 or b < 0 or a == b:
        return False
    w, loser = max(a, b), min(a, b)
    return rules.game_over(w, loser) and not rules.game_over(w - 1, loser)


@dataclass(frozen=True)
class GameScore:
    no: int
    a: int
    b: int
    winner: Team


class InvalidMatchScore(ValueError):
    def __init__(self, code: str, game_no: int | None = None) -> None:
        super().__init__(code)
        self.code = code
        self.game_no = game_no


def validate_result(games: Iterable[tuple[int, int]], rules: Rules) -> list[GameScore]:
    """UC-06-09: every game valid (``INVALID_GAME_SCORE`` with its number) and the match stops
    as soon as a side has ``⌈best_of/2⌉`` games (``INVALID_MATCH_SCORE``: extra or missing
    games)."""
    out: list[GameScore] = []
    won = {"A": 0, "B": 0}
    for i, (a, b) in enumerate(games, start=1):
        if max(won.values()) >= rules.games_to_win or i > rules.best_of:
            raise InvalidMatchScore("INVALID_MATCH_SCORE", i)
        if not valid_game_score(a, b, rules):
            raise InvalidMatchScore("INVALID_GAME_SCORE", i)
        w: Team = "A" if a > b else "B"
        won[w] += 1
        out.append(GameScore(i, a, b, w))
    if max(won.values()) < rules.games_to_win:
        raise InvalidMatchScore("INVALID_MATCH_SCORE", None)
    return out


@dataclass(frozen=True)
class State:
    """Snapshot after an event. ``right_a`` / ``right_b``: index (0 = position 1) of the player
    standing in the right service court of each team (doubles; singles ignore it)."""

    game_no: int = 1
    score_a: int = 0
    score_b: int = 0
    server: Team = "A"
    right_a: int = 0
    right_b: int = 0
    games: tuple[GameScore, ...] = ()
    interval_taken: bool = False
    a_on_left: bool = True
    paused: bool = False
    winner: Team | None = None
    break_seconds: int = 0  # suggested break right after the last event (rule 10)

    def score(self, t: Team) -> int:
        return self.score_a if t == "A" else self.score_b

    def right(self, t: Team) -> int:
        return self.right_a if t == "A" else self.right_b

    def games_won(self, t: Team) -> int:
        return sum(1 for g in self.games if g.winner == t)

    @property
    def finished(self) -> bool:
        return self.winner is not None

    @property
    def server_side(self) -> Side:
        """Rule 5: even → right, odd → left."""
        return "right" if self.score(self.server) % 2 == 0 else "left"

    @property
    def server_position(self) -> int:
        """Rule 7: 1/2 = ``match_participants.position`` of the serving player (doubles)."""
        r = self.right(self.server)
        return (r if self.server_side == "right" else 1 - r) + 1

    @property
    def receiver_position(self) -> int:
        """The receiver stands diagonally, in the box of the same parity."""
        r = self.right(other(self.server))
        return (r if self.server_side == "right" else 1 - r) + 1


@dataclass(frozen=True)
class Outcome:
    """Result of one event. ``score_a`` / ``score_b`` are the score right after the rally (the
    final game score for a game-ending point, before the reset to 0–0) — what the event row
    stores and what the client sends as ``score_*_after``. ``derived`` lists the server rows
    to add after it, in order."""

    state: State
    score_a: int
    score_b: int
    game_no: int
    server_team: Team
    server_side: Side
    derived: tuple[str, ...] = ()
    game: GameScore | None = None
    reverts_seq: int | None = None


class ScoringError(Exception):
    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


@dataclass(frozen=True)
class EventIn:
    seq: int
    kind: str
    team: Team | None = None
    reverts_seq: int | None = None


@dataclass
class ScoringEngine:
    rules: Rules = field(default_factory=Rules)
    state: State = field(default_factory=State)
    # BR-06-08: (seq, state before) of every live point / serve_change, newest last.
    _stack: list[tuple[int, State]] = field(default_factory=list)

    @classmethod
    def replay(cls, rules: Rules, events: Iterable[EventIn]) -> "ScoringEngine":
        """Deterministic: the same event list always yields the same state."""
        eng = cls(rules)
        for e in events:
            eng.apply(e)
        return eng

    def snapshot(self) -> tuple[State, tuple[tuple[int, State], ...]]:
        return self.state, tuple(self._stack)

    def restore(self, snap: tuple[State, tuple[tuple[int, State], ...]]) -> None:
        self.state, self._stack = snap[0], list(snap[1])

    # ------------------------------------------------------------------ queries
    @property
    def can_undo(self) -> bool:
        return bool(self._stack)

    @property
    def undo_target(self) -> int | None:
        return self._stack[-1][0] if self._stack else None

    @property
    def is_deciding_game(self) -> bool:
        return self.state.game_no == self.rules.best_of

    def has_game_point(self, t: Team) -> bool:
        s = self.state
        return not s.finished and self.rules.game_over(s.score(t) + 1, s.score(other(t)))

    @property
    def phase(self) -> Phase:
        s = self.state
        if s.finished:
            return "finished"
        cap = self.rules.point_cap
        if s.score_a == s.score_b == cap - 1:
            return "golden_point"
        for t in ("A", "B"):
            if self.has_game_point(t):
                last = s.games_won(t) == self.rules.games_to_win - 1
                return "match_point" if last else "game_point"
        if s.score_a == s.score_b >= self.rules.points_to_win - 1:
            return "deuce"
        return "normal"

    # ------------------------------------------------------------------ events
    def apply(self, e: EventIn) -> Outcome:
        if e.kind == "point":
            if e.team not in ("A", "B"):
                raise ScoringError("INVALID_EVENT", "Sự kiện point cần team A hoặc B.")
            return self.point(e.team, e.seq)
        if e.kind == "undo":
            return self.undo(e.seq, e.reverts_seq)
        if e.kind == "serve_change":
            return self.serve_change(e.seq, e.team)
        if e.kind == "pause":
            return self.pause()
        if e.kind == "resume":
            return self.resume()
        raise ScoringError("INVALID_EVENT", f"Loại sự kiện không hợp lệ: {e.kind}.")

    def _outcome(self, **kw: object) -> Outcome:
        s = self.state
        base: dict[str, object] = {
            "state": s,
            "score_a": s.score_a,
            "score_b": s.score_b,
            "game_no": s.game_no,
            "server_team": s.server,
            "server_side": s.server_side,
        }
        base.update(kw)
        return Outcome(**base)  # type: ignore[arg-type]

    def _check_playable(self) -> None:
        if self.state.finished:
            raise ScoringError("MATCH_FINISHED", "Trận đã có kết quả, không ghi thêm điểm.")
        if self.state.paused:
            raise ScoringError("MATCH_PAUSED", "Trận đang nghỉ, bấm tiếp tục trước khi ghi điểm.")

    def point(self, w: Team, seq: int = 0) -> Outcome:
        self._check_playable()
        s = self.state
        self._stack.append((seq, s))
        right_a, right_b = s.right_a, s.right_b
        if s.server == w:  # rule 6: the serving side won, its server swaps boxes
            if w == "A":
                right_a = 1 - right_a
            else:
                right_b = 1 - right_b
        a = s.score_a + (w == "A")
        b = s.score_b + (w == "B")
        ws, ls = (a, b) if w == "A" else (b, a)
        nxt = replace(
            s, score_a=a, score_b=b, server=w, right_a=right_a, right_b=right_b, break_seconds=0
        )
        side: Side = "right" if ws % 2 == 0 else "left"
        if self.rules.game_over(ws, ls):
            game = GameScore(s.game_no, a, b, w)
            games = (*s.games, game)
            if sum(1 for g in games if g.winner == w) >= self.rules.games_to_win:
                self.state = replace(nxt, games=games, winner=w)  # rule 8 / 12
                return self._outcome(
                    score_a=a,
                    score_b=b,
                    game_no=s.game_no,
                    server_team=w,
                    server_side=side,
                    derived=("game_end", "match_end"),
                    game=game,
                )
            # rule 9 + 11: winner serves from 0–0, change ends, 120 s break.
            self.state = State(
                game_no=s.game_no + 1,
                server=w,
                right_a=right_a,
                right_b=right_b,
                games=games,
                a_on_left=not s.a_on_left,
                break_seconds=BETWEEN_GAMES_SECONDS,
            )
            return self._outcome(
                score_a=a,
                score_b=b,
                game_no=s.game_no,
                server_team=w,
                server_side=side,
                derived=("game_end", "switch_ends"),
                game=game,
            )
        derived: tuple[str, ...] = ()
        if not s.interval_taken and ws == self.rules.interval_at and ls < ws:
            # rule 10/11: first time the leader reaches 11; change ends in the deciding game.
            deciding = self.is_deciding_game
            nxt = replace(
                nxt,
                interval_taken=True,
                break_seconds=INTERVAL_SECONDS,
                a_on_left=(not s.a_on_left) if deciding else s.a_on_left,
            )
            if deciding:
                derived = ("switch_ends",)
        self.state = nxt
        return self._outcome(derived=derived)

    def serve_change(self, seq: int = 0, team: Team | None = None) -> Outcome:
        """Fixes the serving team after a mis-tap (score unchanged). ``team`` = the team that
        should serve; omitted = the other one. Undoable."""
        self._check_playable()
        s = self.state
        target = team or other(s.server)
        if target == s.server:
            raise ScoringError("INVALID_EVENT", "Đội này đang giao cầu.")
        self._stack.append((seq, s))
        self.state = replace(s, server=target, break_seconds=0)
        return self._outcome()

    def undo(self, seq: int = 0, reverts_seq: int | None = None) -> Outcome:
        if self.state.paused:
            raise ScoringError("MATCH_PAUSED", "Trận đang nghỉ, bấm tiếp tục trước khi hoàn tác.")
        if not self._stack:
            raise ScoringError("NOTHING_TO_UNDO", "Không còn gì để hoàn tác.")
        target, before = self._stack[-1]
        if reverts_seq is not None and reverts_seq != target:
            raise ScoringError(
                "SCORE_STATE_MISMATCH",
                f"Hoàn tác phải trỏ tới sự kiện gần nhất chưa bị huỷ (seq {target}).",
            )
        self._stack.pop()
        self.state = replace(before, paused=False, break_seconds=0)
        return self._outcome(reverts_seq=target)

    def pause(self) -> Outcome:
        if self.state.finished:
            raise ScoringError("MATCH_FINISHED", "Trận đã có kết quả.")
        if self.state.paused:
            raise ScoringError("INVALID_EVENT", "Trận đang nghỉ.")
        self.state = replace(self.state, paused=True)
        return self._outcome()

    def resume(self) -> Outcome:
        if not self.state.paused:
            raise ScoringError("INVALID_EVENT", "Trận không ở trạng thái nghỉ.")
        self.state = replace(self.state, paused=False, break_seconds=0)
        return self._outcome()
