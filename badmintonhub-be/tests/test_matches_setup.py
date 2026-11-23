"""F06 UC-06-01 (bench, pairing, create, start) and UC-06-09 (enter a played result)."""

import itertools
import uuid
from datetime import timedelta

from sqlalchemy import func, select

from app.core.db import utcnow
from app.models import MatchGame, OutboxEvent
from tests.match_helpers import API, CANON, create_match, live_match, player, world
from tests.test_sessions_helpers import set_session


async def test_bench_lists_checked_in_free_players_with_waited_turns(client, sessionmaker):
    w = await world(client, sessionmaker, players=("TK", "MQ", "VD", "HN", "MH", "BP"))
    r = await client.get(
        f"{API}/sessions/{w['session']['id']}/bench?event_type=MD", headers=w["bcm"]["h"]
    )
    assert r.status_code == 200, r.text
    rows = {x["display_name"]: x for x in r.json()}
    assert len(rows) == 6
    assert rows["Bích Phương"]["fits"] is False and rows["Tuấn Kiệt"]["fits"] is True
    assert rows["Tuấn Kiệt"]["rating"] == 1420 and rows["Tuấn Kiệt"]["waited_turns"] == 0
    await live_match(client, w)  # TK MQ VD HN now play
    rows = {
        x["display_name"]: x
        for x in (
            await client.get(f"{API}/sessions/{w['session']['id']}/bench", headers=w["bcm"]["h"])
        ).json()
    }
    assert set(rows) == {"Minh Hoàng", "Bích Phương"}  # busy players left the bench
    assert rows["Minh Hoàng"]["waited_turns"] == 1
    # members without match.create cannot see the bench
    r = await client.get(f"{API}/sessions/{w['session']['id']}/bench", headers=w["p"]["TK"]["h"])
    assert r.status_code == 403


async def test_suggest_seven_checked_in_min_diff_and_canon_four(client, sessionmaker):
    """AC: 7 checked in (5 men for MD), same waited_turns → smallest average gap; with the
    CANON four the split is TK + MQ vs VĐ + HN, d = 47, 43 % / 57 %."""
    w = await world(client, sessionmaker, players=("TK", "MQ", "VD", "HN", "MH", "BP", "LA"))
    sid = w["session"]["id"]
    r = await client.post(
        f"{API}/sessions/{sid}/pairing/suggest", headers=w["bcm"]["h"], json={"event_type": "MD"}
    )
    assert r.status_code == 200, r.text
    j = r.json()
    men = [CANON[k][1] for k in ("TK", "MQ", "VD", "HN", "MH")]
    best = min(
        abs((f[0] + f[i]) - sum(x for k, x in enumerate(f) if k not in (0, i))) / 2
        for f in itertools.combinations(men, 4)
        for i in (1, 2, 3)
    )
    got = [p["rating"] for p in j["team_a"]], [p["rating"] for p in j["team_b"]]
    assert abs(sum(got[0]) - sum(got[1])) / 2 == best
    assert all(p["gender"] == "male" for p in j["team_a"] + j["team_b"])
    p = w["p"]
    r = await client.post(
        f"{API}/sessions/{sid}/pairing/suggest",
        headers=w["bcm"]["h"],
        json={"event_type": "MD", "locked": [p[k]["id"] for k in ("TK", "MQ", "VD", "HN")]},
    )
    j = r.json()
    assert {x["display_name"] for x in j["team_a"]} in (
        {"Tuấn Kiệt", "Minh Quân"},
        {"Văn Đức", "Hải Nam"},
    )
    pv = j["preview"]
    assert pv["diff"] == 47 and {pv["win_pct_a"], pv["win_pct_b"]} == {43, 57}
    # same seed → same answer (deterministic)
    again = await client.post(
        f"{API}/sessions/{sid}/pairing/suggest",
        headers=w["bcm"]["h"],
        json={"event_type": "MD", "seed": 5},
    )
    again2 = await client.post(
        f"{API}/sessions/{sid}/pairing/suggest",
        headers=w["bcm"]["h"],
        json={"event_type": "MD", "seed": 5},
    )
    assert again.json() == again2.json()


async def test_suggest_not_enough_women(client, sessionmaker):
    w = await world(client, sessionmaker, players=("TK", "MQ", "BP", "LA"))
    r = await client.post(
        f"{API}/sessions/{w['session']['id']}/pairing/suggest",
        headers=w["bcm"]["h"],
        json={"event_type": "WD"},
    )
    assert r.status_code == 422
    assert r.json()["code"] == "NOT_ENOUGH_PLAYERS"
    assert r.json()["message"] == "Mới có 2 nữ check-in, cần 4 người cho đôi nữ."


async def test_rating_preview_canon(client, sessionmaker):
    w = await world(client, sessionmaker)
    p = w["p"]
    r = await client.post(
        f"{API}/ratings/preview",
        headers=p["TK"]["h"],
        json={"team_a": [p["TK"]["id"], p["MQ"]["id"]], "team_b": [p["VD"]["id"], p["HN"]["id"]]},
    )
    j = r.json()
    assert (j["sum_a"], j["sum_b"], j["avg_a"], j["avg_b"]) == (2792, 2886, 1396, 1443)
    assert (j["win_pct_a"], j["win_pct_b"], j["delta_if_a_wins"], j["delta_if_b_wins"]) == (
        43,
        57,
        18,
        14,
    )
    assert j["label"] == "Chênh 47 Elo TB · khá cân, B nhỉnh hơn"


async def test_create_match_snapshot(client, sessionmaker):
    w = await world(client, sessionmaker)
    r = await create_match(client, w)
    assert r.status_code == 201, r.text
    m = r.json()
    assert m["status"] == "scheduled" and m["k_factor"] == 32 and m["is_ranked"]
    assert (m["best_of"], m["points_to_win"], m["point_cap"]) == (3, 21, 30)
    assert m["scorer_id"] == w["bcm"]["id"] and m["expected_a"] == 0.4328
    tk = next(x for x in m["participants"] if x["display_name"] == "Tuấn Kiệt")
    assert (tk["team"], tk["position"], tk["rating_before"]) == ("A", 1, 1420)
    assert m["preview"]["delta_if_a_wins"] == 18
    async with sessionmaker() as s:
        n = await s.scalar(select(func.count()).where(OutboxEvent.event_type == "match.created"))
    assert n == 1
    lst = await client.get(
        f"{API}/sessions/{w['session']['id']}/matches", headers=w["p"]["TK"]["h"]
    )
    assert [x["id"] for x in lst.json()] == [m["id"]]


async def test_create_rejections(client, sessionmaker):
    w = await world(client, sessionmaker, players=("TK", "MQ", "VD", "HN", "BP"))
    p = w["p"]
    # AC: Bích Phương in a men's doubles → EVENT_TYPE_MISMATCH
    r = await create_match(client, w, b=("VD", "BP"))
    assert r.status_code == 422 and r.json()["code"] == "EVENT_TYPE_MISMATCH"
    assert r.json()["details"]["user_ids"] == [p["BP"]["id"]]
    # XD needs one man and one woman per team
    r = await create_match(client, w, event_type="XD", a=("TK", "MQ"), b=("VD", "BP"))
    assert r.json()["code"] == "EVENT_TYPE_MISMATCH"
    # E1: not checked in
    outsider = await player(sessionmaker, w["club_id"], "Khách Lạ", 1300, "male")
    r = await client.post(
        f"{API}/sessions/{w['session']['id']}/matches",
        headers=w["bcm"]["h"],
        json={
            "event_type": "MS",
            "team_a": [p["TK"]["id"]],
            "team_b": [outsider["id"]],
        },
    )
    assert r.status_code == 409 and r.json()["code"] == "PLAYER_NOT_CHECKED_IN"
    # wrong team size → validation
    r = await create_match(client, w, a=("TK",))
    assert r.status_code == 422 and r.json()["code"] == "VALIDATION_ERROR"
    # members cannot create matches
    r = await create_match(client, w, h=p["TK"]["h"])
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"


async def test_court_busy_and_player_busy(client, sessionmaker):
    """AC: Sân 3 has a live match → creating another one on Sân 3 is 409 COURT_BUSY."""
    w = await world(client, sessionmaker, players=("TK", "MQ", "VD", "HN", "MH", "BP"))
    await live_match(client, w, a=("TK",), b=("MQ",), event_type="MS")
    r = await create_match(client, w, a=("VD",), b=("HN",), event_type="MS")
    assert r.status_code == 409 and r.json()["code"] == "COURT_BUSY"
    # E2: a player in a live match is busy
    r = await create_match(client, w, a=("TK",), b=("HN",), event_type="MS", court_label="Sân 4")
    assert r.status_code == 409 and r.json()["code"] == "PLAYER_BUSY"
    # A3: a queued line-up for the busy court is fine, it cannot start while the court is busy
    q = await create_match(client, w, a=("VD",), b=("HN",), event_type="MS", queue=True)
    assert q.status_code == 201, q.text
    s = await client.post(f"{API}/matches/{q.json()['id']}/start", headers=w["bcm"]["h"])
    assert s.status_code == 409 and s.json()["code"] == "COURT_BUSY"


async def test_create_needs_ongoing_session(client, sessionmaker):
    w = await world(client, sessionmaker, ongoing=False)
    r = await create_match(client, w)
    assert r.status_code == 409 and r.json()["code"] == "SESSION_NOT_ONGOING"
    # 30 minutes before the start it is allowed
    now = utcnow()
    await set_session(
        sessionmaker,
        w["session"]["id"],
        start_at=now + timedelta(minutes=20),
        end_at=now + timedelta(hours=2),
        registration_closes_at=now - timedelta(minutes=5),
        status="closed",
    )
    r = await create_match(client, w)
    assert r.status_code == 201, r.text


async def test_ranked_default_from_session_and_friendly(client, sessionmaker):
    w = await world(client, sessionmaker)
    await set_session(sessionmaker, w["session"]["id"], ranked_default=False)
    r = await create_match(client, w, is_ranked=None)
    assert r.json()["is_ranked"] is False and r.json()["preview"] is None


async def test_start_only_by_scorer_and_once(client, sessionmaker):
    w = await world(client, sessionmaker)
    m = (await create_match(client, w, scorer_id=w["p"]["TK"]["id"])).json()
    r = await client.post(f"{API}/matches/{m['id']}/start", headers=w["bcm"]["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_SCORER"
    r = await client.post(f"{API}/matches/{m['id']}/start", headers=w["p"]["TK"]["h"])
    assert r.status_code == 200 and r.json()["status"] == "live"
    assert r.json()["state"]["server_team"] == "A"
    r = await client.post(f"{API}/matches/{m['id']}/start", headers=w["p"]["TK"]["h"])
    assert r.status_code == 409 and r.json()["code"] == "MATCH_NOT_SCHEDULED"


async def test_match_visible_to_members_only(client, sessionmaker):
    w = await world(client, sessionmaker)
    m = (await create_match(client, w)).json()
    assert (
        await client.get(f"{API}/matches/{m['id']}", headers=w["p"]["HN"]["h"])
    ).status_code == 200
    from tests.test_sessions_helpers import fast_user

    stranger = await fast_user(sessionmaker, "Người Lạ")
    r = await client.get(f"{API}/matches/{m['id']}", headers=stranger["h"])
    assert r.status_code == 404
    r = await client.get(f"{API}/matches/{uuid.uuid4()}", headers=w["bcm"]["h"])
    assert r.status_code == 404 and r.json()["code"] == "MATCH_NOT_FOUND"


# ------------------------------------------------------------------ UC-06-09
async def _result(client, w, games, h=None, **over):
    p = w["p"]
    body = {
        "event_type": "MD",
        "team_a": [p["TK"]["id"], p["MQ"]["id"]],
        "team_b": [p["VD"]["id"], p["HN"]["id"]],
        "games": [{"a": a, "b": b} for a, b in games],
        **over,
    }
    return await client.post(
        f"{API}/sessions/{w['session']['id']}/matches/results",
        headers=h or w["bcm"]["h"],
        json=body,
    )


async def test_enter_result_three_games(client, sessionmaker):
    """AC: 21–18, 19–21, 21–15 → finished, 3 match_games, winner A, confirmation requested."""
    w = await world(client, sessionmaker)
    r = await _result(client, w, [(21, 18), (19, 21), (21, 15)])
    assert r.status_code == 201, r.text
    m = r.json()
    assert m["status"] == "finished" and m["winner_team"] == "A"
    assert [(g["a"], g["b"], g["w"]) for g in m["games"]] == [
        (21, 18, "A"),
        (19, 21, "B"),
        (21, 15, "A"),
    ]
    assert m["scorer_id"] == w["bcm"]["id"] and m["last_seq"] == 0 and m["state"] is None
    assert m["confirm_deadline_at"] is not None
    async with sessionmaker() as s:
        assert (
            await s.scalar(select(func.count()).where(MatchGame.match_id == uuid.UUID(m["id"])))
        ) == 3
        ev = await s.scalar(select(OutboxEvent).where(OutboxEvent.event_type == "match.finished"))
        assert ev is not None and ev.payload["winner_team"] == "A"


async def test_enter_result_invalid_scores(client, sessionmaker):
    w = await world(client, sessionmaker)
    r = await _result(client, w, [(21, 20)])
    assert r.status_code == 422 and r.json()["code"] == "INVALID_GAME_SCORE"
    assert r.json()["details"]["game_no"] == 1
    r = await _result(client, w, [(21, 10), (21, 12), (21, 5)])
    assert r.status_code == 422 and r.json()["code"] == "INVALID_MATCH_SCORE"
    r = await _result(client, w, [(21, 10), (31, 29)])
    assert r.json()["code"] == "INVALID_GAME_SCORE" and r.json()["details"]["game_no"] == 2
    r = await _result(client, w, [(21, 10)])
    assert r.json()["code"] == "INVALID_MATCH_SCORE"


async def test_enter_result_permission_and_window(client, sessionmaker):
    w = await world(client, sessionmaker)
    r = await _result(client, w, [(21, 18), (21, 17)], h=w["p"]["TK"]["h"])
    assert r.status_code == 403
    now = utcnow()
    await set_session(
        sessionmaker,
        w["session"]["id"],
        start_at=now - timedelta(days=9),
        end_at=now - timedelta(days=8),
        status="finished",
    )
    r = await _result(client, w, [(21, 18), (21, 17)])
    assert r.status_code == 409 and r.json()["code"] == "RESULT_WINDOW_CLOSED"
