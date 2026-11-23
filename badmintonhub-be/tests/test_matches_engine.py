"""Pure F06 logic: ScoringEngine (every §3.2 rule), result validation, Elo maths, pairing."""

import itertools
import random

import pytest
from hypothesis import given, settings
from hypothesis import strategies as st

from app.services.matches.pairing import Candidate, PairingError, lineup_fits, suggest
from app.services.matches.scoring import (
    EventIn,
    InvalidMatchScore,
    Rules,
    ScoringEngine,
    ScoringError,
    State,
    default_cap,
    valid_game_score,
    validate_result,
)
from app.services.rating.elo import (
    balance_label,
    delta_for,
    expected_score,
    preview,
    round_half_away,
)


def play(eng: ScoringEngine, rallies: str) -> list:
    return [eng.point(c, i) for i, c in enumerate(rallies, start=1)]  # type: ignore[arg-type]


def at_score(a: int, b: int, eng: ScoringEngine | None = None) -> ScoringEngine:
    """Alternating rallies so nobody wins on the way (a, b ≤ deuce-safe)."""
    eng = eng or ScoringEngine()
    seq = []
    x = y = 0
    while x < a or y < b:
        if x < a and (x <= y or y >= b):
            seq.append("A")
            x += 1
        else:
            seq.append("B")
            y += 1
    play(eng, "".join(seq))
    return eng


def canon_game2() -> ScoringEngine:
    """CANON tonight: game 1 A 21–18, game 2 at 14–12 with A serving from the right."""
    eng = ScoringEngine()
    play(eng, "B" * 18 + "A" * 21)
    assert eng.state.games[0].a == 21 and eng.state.games[0].b == 18
    assert eng.state.game_no == 2 and eng.state.server == "A"  # rule 9
    at_score(14, 12, eng)
    assert (eng.state.score_a, eng.state.score_b) == (14, 12)
    if eng.state.server != "A":
        eng.serve_change()
    return eng


# ---------------------------------------------------------------- rules 1, 4-7 (CANON)
def test_canon_serving_team_wins_rally_server_swaps_box():
    eng = canon_game2()
    s = eng.state
    assert s.server == "A" and s.server_side == "right"
    pos_before, right_b = s.server_position, s.right_b
    o = eng.point("A")
    t = eng.state
    assert (t.score_a, t.score_b) == (15, 12)
    assert t.server == "A" and t.server_side == "left"  # 15 odd
    assert t.server_position == pos_before  # same server, now in the left box
    assert t.right_b == right_b  # receivers do not move
    assert (o.score_a, o.score_b, o.server_team, o.server_side) == (15, 12, "A", "left")


def test_canon_receivers_win_take_serve_nobody_moves():
    eng = canon_game2()
    before = eng.state
    eng.point("B")
    t = eng.state
    assert (t.score_a, t.score_b) == (14, 13)
    assert t.server == "B" and t.server_side == "left"  # 13 odd
    assert (t.right_a, t.right_b) == (before.right_a, before.right_b)


def test_doubles_rotation_from_love():
    eng = ScoringEngine()
    s = eng.state
    assert (s.server, s.server_side, s.server_position, s.receiver_position) == ("A", "right", 1, 1)
    eng.point("A")  # 1-0: A1 moves to the left box and serves again
    assert (eng.state.server_side, eng.state.server_position) == ("left", 1)
    assert eng.state.receiver_position == 2  # B2 stands in B's left box
    eng.point("A")  # 2-0
    assert (eng.state.server_side, eng.state.server_position) == ("right", 1)
    eng.point("B")  # 2-1: B serves from the left = B2 (B1 still in the right box)
    s = eng.state
    assert (s.server, s.server_side, s.server_position) == ("B", "left", 2)
    eng.point("B")  # 2-2: B2 swaps to the right box
    s = eng.state
    assert (s.server_side, s.server_position) == ("right", 2)
    eng.point("A")  # 3-2: A serves from the left; A1 is in the right box → A2 serves
    s = eng.state
    assert (s.server, s.server_side, s.server_position) == ("A", "left", 2)


def test_singles_side_follows_parity():
    eng = ScoringEngine()
    for rally, side in zip("AABAB", ["left", "right", "left", "left", "right"], strict=True):
        eng.point(rally)  # type: ignore[arg-type]
        assert eng.state.server == rally
        assert eng.state.server_side == side


# ---------------------------------------------------------------- rules 2, 3
def test_deuce_21_20_is_not_a_game():
    eng = at_score(20, 20)
    assert eng.phase == "deuce"
    o = eng.point("A")
    assert (eng.state.score_a, eng.state.score_b, eng.state.game_no) == (21, 20, 1)
    assert o.derived == () and eng.phase == "game_point"
    eng.point("B")
    eng.point("A")
    eng.point("A")
    assert eng.state.games[-1].a == 23 and eng.state.games[-1].b == 21


def test_29_all_next_point_wins_30_29():
    eng = at_score(29, 29)
    assert eng.phase == "golden_point"
    o = eng.point("B")
    assert o.derived == ("game_end", "switch_ends")
    assert (o.score_a, o.score_b, o.game_no) == (29, 30, 1)
    g = eng.state.games[0]
    assert (g.a, g.b, g.winner) == (29, 30, "B")
    assert (eng.state.game_no, eng.state.score_a, eng.state.score_b) == (2, 0, 0)


def test_game_won_at_21_with_two_clear():
    eng = at_score(20, 18)
    o = eng.point("A")
    assert o.game is not None and (o.game.a, o.game.b) == (21, 18)


# ---------------------------------------------------------------- rules 8, 9, 12
def test_match_end_and_no_more_points():
    eng = ScoringEngine()
    play(eng, "A" * 21)
    assert eng.state.server == "A" and eng.state.game_no == 2
    outs = play(eng, "A" * 21)
    assert outs[-1].derived == ("game_end", "match_end")
    assert eng.state.winner == "A" and eng.phase == "finished"
    with pytest.raises(ScoringError) as e:
        eng.point("B")
    assert e.value.code == "MATCH_FINISHED"
    with pytest.raises(ScoringError):
        eng.serve_change()
    with pytest.raises(ScoringError):
        eng.pause()


def test_game_winner_serves_first_next_game():
    eng = ScoringEngine()
    play(eng, "A" * 5 + "B" * 21)
    assert eng.state.server == "B" and eng.state.server_side == "right"
    assert (eng.state.score_a, eng.state.score_b) == (0, 0)


def test_three_games_match_point_phase():
    eng = ScoringEngine()
    play(eng, "A" * 21 + "B" * 21)
    assert eng.is_deciding_game and eng.state.game_no == 3
    at_score(20, 10, eng)
    assert eng.phase == "match_point"


# ---------------------------------------------------------------- rules 10, 11
def test_interval_at_11_once_per_game_and_ends_only_in_deciding_game():
    eng = at_score(10, 9)
    o = eng.point("A")  # leader reaches 11 first time
    assert eng.state.break_seconds == 60 and eng.state.interval_taken
    assert o.derived == ()  # game 1: no change of ends at 11
    assert eng.state.a_on_left is True
    eng.point("B")
    eng.point("B")  # 11-11: no second interval
    assert eng.state.break_seconds == 0


def test_change_ends_after_each_game_and_at_11_in_game_3():
    eng = ScoringEngine()
    o1 = play(eng, "A" * 21)[-1]
    assert o1.derived == ("game_end", "switch_ends")
    assert eng.state.a_on_left is False and eng.state.break_seconds == 120
    play(eng, "B" * 21)
    assert eng.state.a_on_left is True
    outs = play(eng, "B" * 11)
    assert outs[-1].derived == ("switch_ends",)
    assert eng.state.a_on_left is False and eng.state.break_seconds == 60
    assert all(o.derived == () for o in outs[:-1])


def test_trailing_side_reaching_11_after_interval_does_nothing():
    eng = at_score(11, 3)
    assert eng.state.interval_taken
    at = eng.state.a_on_left
    play(eng, "B" * 8)  # 11-11
    assert eng.state.a_on_left == at and eng.state.break_seconds == 0


# ---------------------------------------------------------------- undo (BR-06-08/09)
def test_undo_across_game_boundary_reopens_game():
    eng = ScoringEngine()
    play(eng, "A" * 21)  # game 1
    at_score(20, 19, eng)
    o = eng.point("A", 99)  # mis-tap: A wins game 2 21-19 → match over
    assert o.derived == ("game_end", "match_end") and eng.state.finished
    u = eng.undo(100)
    assert u.reverts_seq == 99
    s = eng.state
    assert (s.game_no, s.score_a, s.score_b) == (2, 20, 19)
    assert len(s.games) == 1 and s.winner is None
    eng.point("B")
    assert (eng.state.score_a, eng.state.score_b) == (20, 20)


def test_undo_reopens_game_one_and_restores_ends():
    eng = at_score(20, 15)
    eng.point("A", 36)
    assert eng.state.game_no == 2 and eng.state.a_on_left is False
    eng.undo()
    assert eng.state.game_no == 1 and eng.state.a_on_left is True and eng.state.games == ()


def test_undo_stack_walks_back_points_and_serve_changes():
    eng = ScoringEngine()
    eng.point("A", 1)
    eng.point("B", 2)
    eng.serve_change(3)
    assert eng.state.server == "A"
    assert eng.undo(4).reverts_seq == 3
    assert eng.state.server == "B"
    assert eng.undo(5).reverts_seq == 2
    assert eng.undo(6).reverts_seq == 1
    assert eng.state == State()
    with pytest.raises(ScoringError) as e:
        eng.undo(7)
    assert e.value.code == "NOTHING_TO_UNDO"


def test_undo_with_wrong_target_is_a_state_mismatch():
    eng = ScoringEngine()
    eng.point("A", 1)
    eng.point("A", 2)
    with pytest.raises(ScoringError) as e:
        eng.undo(3, reverts_seq=1)
    assert e.value.code == "SCORE_STATE_MISMATCH"
    assert eng.undo(3, reverts_seq=2).reverts_seq == 2


def test_serve_change_keeps_score_and_rejects_same_team():
    eng = ScoringEngine()
    eng.point("A")
    eng.serve_change(team="B")
    assert (eng.state.server, eng.state.score_a) == ("B", 1)
    assert eng.state.server_side == "right"  # B has 0 → right
    with pytest.raises(ScoringError) as e:
        eng.serve_change(team="B")
    assert e.value.code == "INVALID_EVENT"


# ---------------------------------------------------------------- pause (BR-06-10)
def test_pause_blocks_points_until_resume():
    eng = ScoringEngine()
    eng.pause()
    assert eng.state.paused
    for fn in (lambda: eng.point("A"), lambda: eng.undo(), lambda: eng.serve_change()):
        with pytest.raises(ScoringError) as e:
            fn()
        assert e.value.code == "MATCH_PAUSED"
    with pytest.raises(ScoringError):
        eng.pause()
    eng.resume()
    eng.point("A")
    with pytest.raises(ScoringError) as e:
        eng.resume()
    assert e.value.code == "INVALID_EVENT"


# ---------------------------------------------------------------- formats (BR-06-05)
def test_best_of_one_to_11():
    rules = Rules(best_of=1, points_to_win=11, point_cap=default_cap(11))
    assert rules.point_cap == 20 and rules.interval_at == 6
    eng = ScoringEngine(rules)
    at_score(10, 10, eng)
    play(eng, "AB")
    assert not eng.state.finished
    play(eng, "AA")
    assert eng.state.winner == "A" and eng.state.games[0].a == 13
    assert default_cap(21) == 30 and default_cap(25) == 30


def test_rules_validation():
    with pytest.raises(ValueError):
        Rules(best_of=2)
    with pytest.raises(ValueError):
        Rules(points_to_win=21, point_cap=20)


# ---------------------------------------------------------------- replay
def test_replay_is_deterministic_and_matches_live():
    rng = random.Random(7)
    live = ScoringEngine()
    log: list[EventIn] = []
    seq = 0
    while not live.state.finished and seq < 400:
        seq += 1
        r = rng.random()
        if r < 0.08 and live.can_undo:
            e = EventIn(seq, "undo")
        elif r < 0.1:
            e = EventIn(seq, "serve_change")
        else:
            e = EventIn(seq, "point", rng.choice("AB"))  # type: ignore[arg-type]
        live.apply(e)
        log.append(e)
    a = ScoringEngine.replay(Rules(), log)
    b = ScoringEngine.replay(Rules(), log)
    assert a.state == b.state == live.state


@settings(max_examples=150, deadline=None)
@given(st.lists(st.sampled_from(["A", "B", "U", "S"]), max_size=160))
def test_property_invariants(actions):
    eng = ScoringEngine()
    history = [eng.state]
    for i, act in enumerate(actions, start=1):
        try:
            if act == "U":
                eng.undo(i)
                history.pop()
                assert eng.state == history[-1]
                continue
            if act == "S":
                eng.serve_change(i)
            else:
                eng.point(act, i)  # type: ignore[arg-type]
        except ScoringError:
            continue
        history.append(eng.state)
        s = eng.state
        for g in s.games:
            assert valid_game_score(g.a, g.b, Rules())
        assert s.games_won("A") <= 2 and s.games_won("B") <= 2
        assert s.server_side == ("right" if s.score(s.server) % 2 == 0 else "left")
        if not s.finished:
            assert not Rules().game_over(max(s.score_a, s.score_b), min(s.score_a, s.score_b))


# ---------------------------------------------------------------- final scores (§3.2)
@pytest.mark.parametrize(
    ("a", "b", "ok"),
    [
        (21, 18, True),
        (21, 0, True),
        (22, 20, True),
        (30, 28, True),
        (30, 29, True),
        (19, 21, True),
        (21, 20, False),
        (23, 20, False),
        (31, 29, False),
        (20, 18, False),
        (30, 27, False),
        (21, 21, False),
    ],
)
def test_valid_game_score(a, b, ok):
    assert valid_game_score(a, b, Rules()) is ok


def test_validate_result():
    games = validate_result([(21, 18), (19, 21), (21, 15)], Rules())
    assert [g.winner for g in games] == ["A", "B", "A"]
    with pytest.raises(InvalidMatchScore) as e:
        validate_result([(21, 20)], Rules())
    assert (e.value.code, e.value.game_no) == ("INVALID_GAME_SCORE", 1)
    with pytest.raises(InvalidMatchScore) as e:
        validate_result([(21, 10), (21, 12), (21, 5)], Rules())
    assert (e.value.code, e.value.game_no) == ("INVALID_MATCH_SCORE", 3)
    with pytest.raises(InvalidMatchScore) as e:
        validate_result([(21, 10)], Rules())
    assert e.value.code == "INVALID_MATCH_SCORE"
    with pytest.raises(InvalidMatchScore) as e:
        validate_result([(21, 10), (31, 29)], Rules())
    assert (e.value.code, e.value.game_no) == ("INVALID_GAME_SCORE", 2)


# ---------------------------------------------------------------- Elo (UC-06-06, CANON)
def test_elo_canon_numbers():
    avg_a, avg_b = (1420 + 1372) / 2, (1338 + 1548) / 2
    assert (avg_a, avg_b) == (1396, 1443)
    e = expected_score(avg_a, avg_b)
    assert e == pytest.approx(0.4328, abs=5e-5)
    assert delta_for(e, True) == 18
    assert delta_for(e, False) == -14
    p = preview([1420, 1372], [1338, 1548])
    assert (p.sum_a, p.sum_b, p.delta_if_a_wins, p.delta_if_b_wins) == (2792, 2886, 18, 14)
    assert round(p.expected_a * 100) == 43
    assert p.label == "Chênh 47 Elo TB · khá cân, B nhỉnh hơn"


def test_round_half_away_and_labels():
    assert [round_half_away(x) for x in (0.5, 1.5, 2.5, -0.5, -2.5, 18.15, -13.85)] == [
        1,
        2,
        3,
        -1,
        -3,
        18,
        -14,
    ]
    assert balance_label(1400, 1420).endswith("rất cân tài cân sức")
    assert balance_label(1500, 1400) == "Chênh 100 Elo TB · lệch, A mạnh hơn rõ"
    assert delta_for(0.5, True) == 16 and delta_for(0.5, False) == -16


# ---------------------------------------------------------------- pairing (§3.1)
TK = Candidate("TK", 1420, "male")
MQ = Candidate("MQ", 1372, "male")
VD = Candidate("VD", 1338, "male")
HN = Candidate("HN", 1548, "male")
MH = Candidate("MH", 1612, "male")
BP = Candidate("BP", 1486, "female")
LA = Candidate("LA", 1250, "female")


def test_canon_four_split():
    p = suggest("MD", [TK, MQ, VD, HN], keep_on_a="TK")
    assert {c.id for c in p.team_a} == {"TK", "MQ"}
    assert {c.id for c in p.team_b} == {"VD", "HN"}
    assert p.diff == 47


def test_seven_checked_in_five_men_same_wait_picks_min_diff():
    pool = [TK, MQ, VD, HN, MH, BP, LA]
    p = suggest("MD", pool)
    men = [TK, MQ, VD, HN, MH]
    best = min(
        abs((a1.rating + a2.rating) - (b1.rating + b2.rating)) / 2
        for four in itertools.combinations(men, 4)
        for (a1, a2), (b1, b2) in [
            ((four[0], four[i]), tuple(x for j, x in enumerate(four) if j not in (0, i)))
            for i in (1, 2, 3)
        ]
    )
    assert p.diff == best
    assert all(c.gender == "male" for c in (*p.team_a, *p.team_b))


def test_waited_turns_bonus_prefers_people_who_waited():
    pool = [TK, MQ, VD, HN, Candidate("MH", 1612, "male", waited=3)]
    p = suggest("MD", pool)
    assert "MH" in {c.id for c in (*p.team_a, *p.team_b)}


def test_locked_players_are_kept():
    p = suggest("MD", [TK, MQ, VD, HN, MH], locked=["MH", "VD"])
    ids = {c.id for c in (*p.team_a, *p.team_b)}
    assert {"MH", "VD"} <= ids


def test_xd_only_mixed_splits():
    pool = [TK, MQ, BP, LA, Candidate("HA", 1300, "female")]
    p = suggest("XD", pool)
    for team in (p.team_a, p.team_b):
        assert sorted(c.gender or "" for c in team) == ["female", "male"]
    assert lineup_fits("XD", ["male", "female"], ["female", "male"])
    assert not lineup_fits("XD", ["male", "male"], ["female", "female"])
    assert not lineup_fits("MD", ["male", "female"], ["male", "male"])


def test_singles_closest_elo():
    p = suggest("MS", [TK, MQ, VD, HN, MH])
    assert {p.team_a[0].id, p.team_b[0].id} == {"MQ", "VD"}  # 34 apart


def test_not_enough_players_message():
    with pytest.raises(PairingError) as e:
        suggest("WD", [BP, LA, TK, MQ])
    assert e.value.code == "NOT_ENOUGH_PLAYERS"
    assert e.value.message == "Mới có 2 nữ check-in, cần 4 người cho đôi nữ."


def test_locked_wrong_gender_is_event_type_mismatch():
    with pytest.raises(PairingError) as e:
        suggest("MD", [TK, MQ, VD, HN, BP], locked=["BP"])
    assert e.value.code == "EVENT_TYPE_MISMATCH"


def test_seeded_ties_are_reproducible():
    same = [Candidate(f"P{i}", 1400, "male") for i in range(6)]
    picks = {tuple(sorted(c.id for c in (*suggest("MD", same, seed=s).team_a,))) for s in range(10)}
    assert len(picks) > 1  # ties really are broken by the seed
    for s in range(5):
        assert suggest("MD", same, seed=s) == suggest("MD", same, seed=s)


def test_random_draw_is_seeded_and_valid():
    pool = [TK, MQ, BP, LA, Candidate("HA", 1300, "female"), MH]
    a = suggest("XD", pool, seed=3, mode="random")
    assert a == suggest("XD", pool, seed=3, mode="random")
    for team in (a.team_a, a.team_b):
        assert sorted(c.gender or "" for c in team) == ["female", "male"]
