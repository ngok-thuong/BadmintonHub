"""Elo maths (ERD §12, F06 UC-06-06, BR-06-23). Pure functions, shared by the preview, the
pairing labels and the rating update."""

import math
from collections.abc import Sequence
from dataclasses import dataclass

K_FACTOR = 32  # CANON: fixed for every ranked match


def round_half_away(x: float) -> int:
    """Python's ``round`` is banker's rounding; BR-06-23 wants half away from zero (the Dart
    ``double.round`` behaviour)."""
    return int(math.copysign(math.floor(abs(x) + 0.5), x))


def team_average(ratings: Sequence[int]) -> float:
    return sum(ratings) / len(ratings)


def expected_score(avg_a: float, avg_b: float) -> float:
    """E_A = 1 / (1 + 10^((R̄_B − R̄_A)/400))."""
    return 1 / (1 + 10 ** ((avg_b - avg_a) / 400))


def delta_for(expected_a: float, a_won: bool, k: int = K_FACTOR) -> int:
    """Δ_A = round_half_away(K·(S_A − E_A)); Δ_B = −Δ_A (sum is zero)."""
    return round_half_away(k * ((1 if a_won else 0) - expected_a))


def balance_label(avg_a: float, avg_b: float) -> str:
    """F06 §3.1: d ≤ 25 "rất cân tài cân sức"; 26–60 "khá cân, X nhỉnh hơn"; > 60 "lệch"."""
    d = round_half_away(abs(avg_a - avg_b))
    strong = "A" if avg_a > avg_b else "B"
    if d <= 25:
        txt = "rất cân tài cân sức"
    elif d <= 60:
        txt = f"khá cân, {strong} nhỉnh hơn"
    else:
        txt = f"lệch, {strong} mạnh hơn rõ"
    return f"Chênh {d} Elo TB · {txt}"


@dataclass(frozen=True)
class Preview:
    avg_a: float
    avg_b: float
    sum_a: int
    sum_b: int
    expected_a: float
    delta_if_a_wins: int  # for team A (team B gets the opposite)
    delta_if_b_wins: int  # for team B
    label: str


def preview(team_a: Sequence[int], team_b: Sequence[int], k: int = K_FACTOR) -> Preview:
    avg_a, avg_b = team_average(team_a), team_average(team_b)
    e = expected_score(avg_a, avg_b)
    return Preview(
        avg_a=avg_a,
        avg_b=avg_b,
        sum_a=sum(team_a),
        sum_b=sum(team_b),
        expected_a=e,
        delta_if_a_wins=delta_for(e, True, k),
        delta_if_b_wins=-delta_for(e, False, k),
        label=balance_label(avg_a, avg_b),
    )
