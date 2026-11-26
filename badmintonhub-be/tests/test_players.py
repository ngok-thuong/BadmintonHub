"""F02 UC-02-01/03/04: /me/stats, /me/rating-events, /me/matches and /players/{id}* (T-2)."""

import uuid
from datetime import timedelta

from sqlalchemy import update

from app.core.db import utcnow
from app.models import Match, UserBlock, UserSettings
from tests.match_helpers import API, finished_2_0, player, set_rating, world


async def _confirmed(client, w, **over) -> dict:
    """A (TK + MQ by default) beats B 21–18, 21–17 and both teams confirm."""
    m = await finished_2_0(client, w, **over)
    p = w["p"]
    a, b = over.get("a", ("TK", "MQ"))[0], over.get("b", ("VD", "HN"))[0]
    for k, team in ((a, "A"), (b, "B")):
        r = await client.post(
            f"{API}/matches/{m['id']}/confirmations", headers=p[k]["h"], json={"team": team}
        )
        assert r.status_code == 200, r.text
    return r.json()


async def _get(client, path, h, status=200):
    r = await client.get(f"{API}{path}", headers=h)
    assert r.status_code == status, r.text
    return r.json()


async def test_stats_empty_player(client, sessionmaker):
    """UC-02-01 A2: no match yet → zeros and nulls, never a division error."""
    w = await world(client, sessionmaker)
    j = await _get(client, "/me/stats", w["p"]["TK"]["h"])
    assert (j["matches"], j["wins"], j["losses"], j["win_pct"]) == (0, 0, 0, None)
    assert (j["elo_delta"], j["elo_delta_avg"], j["best_delta"], j["win_streak"]) == (
        0,
        None,
        None,
        0,
    )
    assert j["best_partner"] is None and j["period"] == "month"
    # The players are checked in to tonight's session at the club's venue.
    assert j["favourite_venue"]["sessions"] == 1
    r = await client.get(f"{API}/me/stats?period=week", headers=w["p"]["TK"]["h"])
    assert r.status_code == 422


async def test_stats_history_and_events_after_canon_match(client, sessionmaker):
    """CANON 18/11: TK + MQ beat VĐ + HN → +18 / −18 (BR-02-01), visible everywhere."""
    w = await world(client, sessionmaker)
    p = w["p"]
    m = await _confirmed(client, w)
    tk, hn = p["TK"]["h"], p["HN"]["h"]

    s = await _get(client, "/me/stats?period=month", tk)
    assert (s["matches"], s["wins"], s["losses"], s["win_pct"]) == (1, 1, 0, 100)
    assert (s["ranked_matches"], s["elo_delta"], s["elo_delta_avg"]) == (1, 18, 18.0)
    assert s["best_delta"]["delta"] == 18 and s["best_delta"]["match_id"] == m["id"]
    assert s["win_streak"] == 1 and s["best_partner"] is None  # needs 3 matches together
    lost = await _get(client, "/me/stats?period=season", hn)
    assert (lost["wins"], lost["losses"], lost["win_pct"], lost["elo_delta"]) == (0, 1, 0, -18)
    assert lost["best_delta"] is None and lost["win_streak"] == 0

    ev = await _get(client, "/me/rating-events", tk)
    first = ev["items"][0]
    assert (first["reason"], first["delta"], first["rating_after"]) == ("match", 18, 1438)
    assert first["match_id"] == m["id"] and ev["next_cursor"] is None
    future = (utcnow() + timedelta(days=1)).isoformat().replace("+", "%2B")
    assert (await _get(client, f"/me/rating-events?since={future}", tk))["items"] == []

    h = (await _get(client, "/me/matches", tk))["items"]
    assert len(h) == 1
    row = h[0]
    assert (row["team"], row["won"], row["games_won"], row["games_lost"]) == ("A", True, 2, 0)
    assert [(g["a"], g["b"]) for g in row["games"]] == [(21, 18), (21, 17)]
    assert [x["display_name"] for x in row["team_a"]] == ["Tuấn Kiệt", "Minh Quân"]
    assert [x["display_name"] for x in row["team_b"]] == ["Văn Đức", "Hải Nam"]
    assert row["delta"] == 18 and row["venue_name"] and row["court_label"] == "Sân 3"
    theirs = (await _get(client, "/me/matches", hn))["items"][0]
    assert (theirs["team"], theirs["won"], theirs["delta"]) == ("B", False, -18)


async def test_void_match_leaves_the_numbers(client, sessionmaker):
    w = await world(client, sessionmaker)
    m = await _confirmed(client, w)
    async with sessionmaker() as s:
        await s.execute(update(Match).where(Match.id == uuid.UUID(m["id"])).values(status="void"))
        await s.commit()
    h = w["p"]["TK"]["h"]
    assert (await _get(client, "/me/stats", h))["matches"] == 0
    assert (await _get(client, "/me/matches", h))["items"] == []


async def test_best_partner_streak_and_paging(client, sessionmaker):
    """BR-02-07: the partner needs ≥ 3 matches together; streak = latest consecutive ranked wins."""
    w = await world(client, sessionmaker)
    p = w["p"]
    for _ in range(3):
        await _confirmed(client, w)  # TK + MQ win
    await _confirmed(client, w, a=("VD", "HN"), b=("TK", "MQ"))  # … then lose
    await _confirmed(client, w, a=("TK", "VD"), b=("MQ", "HN"))  # TK wins with VĐ
    s = await _get(client, "/me/stats", p["TK"]["h"])
    assert (s["matches"], s["wins"], s["win_pct"], s["win_streak"]) == (5, 4, 80, 1)
    bp = s["best_partner"]
    assert (bp["display_name"], bp["matches"], bp["wins"]) == ("Minh Quân", 4, 3)
    assert s["elo_delta_avg"] == round(s["elo_delta"] / 5, 1)

    page1 = await _get(client, "/me/matches?limit=2", p["TK"]["h"])
    assert len(page1["items"]) == 2 and page1["next_cursor"]
    seen = [x["id"] for x in page1["items"]]
    cur = page1["next_cursor"]
    while cur:
        page = await _get(client, f"/me/matches?limit=2&cursor={cur}", p["TK"]["h"])
        seen += [x["id"] for x in page["items"]]
        cur = page["next_cursor"]
    assert len(seen) == len(set(seen)) == 5
    ev = await _get(client, "/me/rating-events?limit=2", p["TK"]["h"])
    assert len(ev["items"]) == 2 and ev["next_cursor"]
    r = await client.get(f"{API}/me/matches?cursor=zzz", headers=p["TK"]["h"])
    assert r.status_code == 422 and r.json()["code"] == "CURSOR_INVALID"


async def test_player_profile_and_head_to_head_canon(client, sessionmaker):
    """AC UC-02-03: TK (1.420) looks at HN (1.548) → Bạch Kim III, 72%, #1 of the shared club,
    win probability 32% / 68%."""
    w = await world(client, sessionmaker)
    p = w["p"]
    tk, hn = p["TK"], p["HN"]
    j = await _get(client, f"/players/{hn['id']}", tk["h"])
    assert (j["display_name"], j["elo"], j["elo_hidden"], j["is_me"]) == (
        "Hải Nam",
        1548,
        False,
        False,
    )
    assert (j["tier_name"], j["tier_progress_pct"], j["next_tier_name"]) == (
        "Bạch Kim III",
        72,
        "Bạch Kim II",
    )
    assert j["clubs"] == [
        {
            "id": w["club_id"],
            "name": "CLB Smashers Q7",
            "role": "member",
            "role_label": "Thành viên",
            "shared": True,
        }
    ]
    assert j["club_rank"] == {"club_id": w["club_id"], "club_name": "CLB Smashers Q7", "rank": 1}
    assert j["stats_year"]["matches"] == 0 and j["stats_year"]["win_pct"] is None

    h2h = await _get(client, f"/players/{hn['id']}/head-to-head", tk["h"])
    assert (h2h["meetings"], h2h["my_win_pct"], h2h["their_win_pct"]) == (0, 32, 68)
    assert h2h["last_match"] is None  # A3: never met

    m = await _confirmed(client, w)
    h2h = await _get(client, f"/players/{hn['id']}/head-to-head", tk["h"])
    assert (h2h["meetings"], h2h["my_wins"], h2h["their_wins"]) == (1, 1, 0)
    assert h2h["last_match"]["id"] == m["id"] and h2h["last_match"]["won"] is True
    # Team mates are not opponents.
    mq = await _get(client, f"/players/{p['MQ']['id']}/head-to-head", tk["h"])
    assert mq["meetings"] == 0
    j = await _get(client, f"/players/{hn['id']}", tk["h"])
    assert (j["stats_year"]["matches"], j["stats_year"]["wins"], j["elo"]) == (1, 0, 1530)
    hist = await _get(client, f"/players/{hn['id']}/matches", tk["h"])
    assert hist["items"][0]["delta"] == -18 and hist["items"][0]["team"] == "B"
    ev = await _get(client, f"/players/{hn['id']}/rating-events", tk["h"])
    assert ev["items"][0]["delta"] == -18
    me = await _get(client, f"/players/{tk['id']}", tk["h"])
    assert me["is_me"] is True and me["elo"] == 1438


async def test_elo_hidden_for_outsiders_and_private(client, sessionmaker):
    """BR-02-15: ``club_members`` (default) hides the Elo from people sharing no club; ``private``
    from everyone but the owner. Head-to-head keeps the win/loss count."""
    w = await world(client, sessionmaker)
    p = w["p"]
    await _confirmed(client, w)
    other = await world(client, sessionmaker, players=("LA",))
    outsider = other["p"]["LA"]
    hn = p["HN"]["id"]

    j = await _get(client, f"/players/{hn}", outsider["h"])
    assert (j["elo"], j["elo_hidden"], j["tier_name"], j["club_rank"]) == (None, True, None, None)
    assert j["clubs"][0]["shared"] is False and j["stats_year"]["matches"] == 1
    h2h = await _get(client, f"/players/{hn}/head-to-head", outsider["h"])
    assert h2h["my_win_pct"] is None and h2h["their_win_pct"] is None
    r = await _get(client, f"/players/{hn}/rating-events", outsider["h"], status=403)
    assert r["code"] == "ELO_HIDDEN"
    hist = await _get(client, f"/players/{hn}/matches", outsider["h"])
    assert hist["items"][0]["delta"] is None

    async with sessionmaker() as s:
        await s.execute(
            update(UserSettings)
            .where(UserSettings.user_id == uuid.UUID(hn))
            .values(elo_visibility="public")
        )
        await s.commit()
    assert (await _get(client, f"/players/{hn}", outsider["h"]))["elo"] == 1530

    async with sessionmaker() as s:
        await s.execute(
            update(UserSettings)
            .where(UserSettings.user_id == uuid.UUID(hn))
            .values(elo_visibility="private")
        )
        await s.commit()
    mate = await _get(client, f"/players/{hn}", p["TK"]["h"])
    assert mate["elo_hidden"] is True and mate["elo"] is None
    h2h = await _get(client, f"/players/{hn}/head-to-head", p["TK"]["h"])
    assert (h2h["meetings"], h2h["my_wins"], h2h["my_win_pct"]) == (1, 1, None)
    assert (await _get(client, f"/players/{hn}", p["HN"]["h"]))["elo"] == 1530


async def test_blocked_or_unknown_player_is_404(client, sessionmaker):
    """UC-02-03 E1: a block in either direction answers exactly like an unknown id."""
    w = await world(client, sessionmaker)
    tk, hn = w["p"]["TK"], w["p"]["HN"]
    async with sessionmaker() as s:
        s.add(UserBlock(blocker_id=uuid.UUID(hn["id"]), blocked_id=uuid.UUID(tk["id"])))
        await s.commit()
    for path in ("", "/head-to-head", "/rating-events", "/matches"):
        for viewer, target in ((tk, hn), (hn, tk)):
            r = await _get(client, f"/players/{target['id']}{path}", viewer["h"], status=404)
            assert r["code"] == "PLAYER_NOT_FOUND"
        r = await _get(client, f"/players/{uuid.uuid4()}{path}", tk["h"], status=404)
        assert r["code"] == "PLAYER_NOT_FOUND"


async def test_club_rank_skips_provisional_players(client, sessionmaker):
    w = await world(client, sessionmaker)
    p = w["p"]
    await player(sessionmaker, w["club_id"], "Người Mới", 1700, "male", provisional_left=2)
    j = await _get(client, f"/players/{p['TK']['id']}", p["HN"]["h"])
    assert j["club_rank"]["rank"] == 2  # behind Hải Nam only
    await set_rating(sessionmaker, p["TK"]["id"], 1420, provisional_left=3)
    j = await _get(client, f"/players/{p['TK']['id']}", p["HN"]["h"])
    assert j["club_rank"] is None and j["provisional"] is True
