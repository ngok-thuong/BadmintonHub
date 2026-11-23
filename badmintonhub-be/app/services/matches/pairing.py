"""Balanced pairing (F06 §3.1, BR-06-02/04). Pure and deterministic for a given ``seed``.

Doubles: for every combination ``c`` of ``4 − |locked|`` players from the pool, take the best of
the 3 ways to split ``locked ∪ c`` into two teams (smallest ``d = |TB_A − TB_B|``; for ``XD``
only splits with one man and one woman per team) and score it ``d − 8·Σ waited_turns(c)``.
Singles: the two players with the closest Elo, with the same waiting bonus. Ties are broken by
a seeded RNG over a canonical ordering, so the same input and seed always give the same answer.
All arithmetic is done in integers (twice the average difference) to avoid float ties.
"""

import itertools
import random
from collections.abc import Sequence
from dataclasses import dataclass
from typing import Literal

WAIT_WEIGHT = 8  # one extra waited turn is "worth" 8 Elo of imbalance

Mode = Literal["balanced", "random"]


@dataclass(frozen=True)
class Candidate:
    id: str
    rating: int
    gender: str | None = None
    waited: int = 0


Split = tuple[tuple[Candidate, ...], tuple[Candidate, ...]]


@dataclass(frozen=True)
class Pairing:
    team_a: tuple[Candidate, ...]
    team_b: tuple[Candidate, ...]
    score2: int  # 2 × (d − 8·Σwaited); only meaningful for ``balanced``

    @property
    def diff(self) -> float:
        return abs(avg(self.team_a) - avg(self.team_b))


class PairingError(ValueError):
    def __init__(self, code: str, message: str, details: dict[str, object] | None = None) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.details = details or {}


def avg(team: Sequence[Candidate]) -> float:
    return sum(c.rating for c in team) / len(team)


def team_size(event_type: str) -> int:
    return 1 if event_type in ("MS", "WS") else 2


def fits(event_type: str, gender: str | None) -> bool:
    """BR-06-02: MD/MS men only, WD/WS women only, XD men or women (balanced per team)."""
    if event_type in ("MD", "MS"):
        return gender == "male"
    if event_type in ("WD", "WS"):
        return gender == "female"
    return gender in ("male", "female")


def lineup_fits(
    event_type: str, team_a: Sequence[str | None], team_b: Sequence[str | None]
) -> bool:
    """Gender check of a full line-up (list of genders per team)."""
    n = team_size(event_type)
    if len(team_a) != n or len(team_b) != n:
        return False
    if event_type == "XD":
        return all(sorted(t, key=str) == ["female", "male"] for t in (team_a, team_b))
    return all(fits(event_type, g) for g in (*team_a, *team_b))


def _splits(four: Sequence[Candidate], event_type: str) -> list[Split]:
    p = four[0]
    out: list[Split] = []
    for q in four[1:]:
        a: tuple[Candidate, ...] = (p, q)
        b = tuple(x for x in four if x is not p and x is not q)
        if event_type == "XD" and not lineup_fits(
            "XD", [x.gender for x in a], [x.gender for x in b]
        ):
            continue
        out.append((a, b))
    return out


def _need_message(event_type: str, available: int, need: int) -> str:
    who = {"MD": "nam", "MS": "nam", "WD": "nữ", "WS": "nữ"}.get(event_type)
    label = {
        "MD": "đôi nam",
        "WD": "đôi nữ",
        "XD": "đôi nam nữ",
        "MS": "đơn nam",
        "WS": "đơn nữ",
    }[event_type]
    if who:
        return f"Mới có {available} {who} check-in, cần {need} người cho {label}."
    return f"Chưa đủ 2 nam và 2 nữ đang rảnh cho {label}."


def _orient(a: tuple[Candidate, ...], b: tuple[Candidate, ...], keep_on_a: str | None) -> Pairing:
    if keep_on_a is not None and any(c.id == keep_on_a for c in b):
        a, b = b, a
    return Pairing(a, b, 0)


def suggest(
    event_type: str,
    pool: Sequence[Candidate],
    *,
    locked: Sequence[str] = (),
    seed: int = 0,
    keep_on_a: str | None = None,
    mode: Mode = "balanced",
) -> Pairing:
    """``pool`` = every eligible free player (locked ones included). Raises ``PairingError``
    (``NOT_ENOUGH_PLAYERS`` / ``EVENT_TYPE_MISMATCH``)."""
    by_id = {c.id: c for c in pool}
    locked_c = []
    for pid in dict.fromkeys(locked):
        c = by_id.get(pid)
        if c is None:
            raise PairingError("PLAYER_NOT_AVAILABLE", "Người đã chọn không có trên băng ghế chờ.")
        if not fits(event_type, c.gender):
            raise PairingError(
                "EVENT_TYPE_MISMATCH", "Người chơi không phù hợp nội dung.", {"user_id": pid}
            )
        locked_c.append(c)
    n = team_size(event_type) * 2
    if len(locked_c) > n:
        raise PairingError("VALIDATION_ERROR", f"Chọn sẵn tối đa {n} người.")
    free = sorted(
        (c for c in pool if c.id not in {x.id for x in locked_c} and fits(event_type, c.gender)),
        key=lambda c: (-c.waited, c.rating, c.id),  # §3.1 step 1 (id: canonical order)
    )
    eligible = len(free) + len(locked_c)
    if event_type == "XD":
        everyone = [*locked_c, *free]
        men = sum(1 for c in everyone if c.gender == "male")
        women = len(everyone) - men
        lm = sum(1 for c in locked_c if c.gender == "male")
        if lm > 2 or len(locked_c) - lm > 2:
            raise PairingError(
                "EVENT_TYPE_MISMATCH", "Đôi nam nữ cần mỗi đội 1 nam và 1 nữ.", {"locked": locked}
            )
        if men < 2 or women < 2:
            raise PairingError("NOT_ENOUGH_PLAYERS", _need_message(event_type, eligible, n))
    elif eligible < n:
        raise PairingError(
            "NOT_ENOUGH_PLAYERS",
            _need_message(event_type, eligible, n),
            {"available": eligible, "needed": n},
        )
    rng = random.Random(seed)
    if mode == "random":
        return _random(event_type, locked_c, free, rng, keep_on_a)

    best: list[Split] = []
    best_score: int | None = None
    options: list[Split]
    for combo in itertools.combinations(free, n - len(locked_c)):
        group = [*locked_c, *combo]
        waited = sum(c.waited for c in combo)
        if n == 2:
            options = [((group[0],), (group[1],))]
        else:
            options = _splits(group, event_type)
        for a, b in options:
            # 2·d with equal team sizes: |ΣA − ΣB| × (2 / size)
            d2 = abs(sum(c.rating for c in a) - sum(c.rating for c in b)) * 2 // len(a)
            score2 = d2 - 2 * WAIT_WEIGHT * waited
            if best_score is None or score2 < best_score:
                best_score, best = score2, [(a, b)]
            elif score2 == best_score:
                best.append((a, b))
    if not best or best_score is None:
        raise PairingError("NOT_ENOUGH_PLAYERS", _need_message(event_type, eligible, n))
    a, b = best[rng.randrange(len(best))] if len(best) > 1 else best[0]
    p = _orient(a, b, keep_on_a)
    return Pairing(p.team_a, p.team_b, best_score)


def _random(
    event_type: str,
    locked: list[Candidate],
    free: list[Candidate],
    rng: random.Random,
    keep_on_a: str | None,
) -> Pairing:
    """Draw ("Bốc thăm ngẫu nhiên"): random fill, random split (still gender-valid for XD)."""
    n = team_size(event_type) * 2
    canonical = sorted(free, key=lambda c: c.id)
    options: list[Split]
    for _ in range(200):
        group = [*locked, *rng.sample(canonical, n - len(locked))]
        if n == 2:
            options = [((group[0],), (group[1],))]
        else:
            options = _splits(group, event_type)
        if options:
            a, b = options[rng.randrange(len(options))]
            if rng.random() < 0.5:
                a, b = b, a
            p = _orient(a, b, keep_on_a)
            return p
    raise PairingError("NOT_ENOUGH_PLAYERS", _need_message(event_type, len(free), n))
