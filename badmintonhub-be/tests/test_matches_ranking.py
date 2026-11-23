"""F06 UC-06-08 (club leaderboard) and UC-06-07 (manual Elo adjustment)."""

import uuid
from datetime import UTC, datetime

from sqlalchemy import select, update

from app.models import AuditLog, OutboxEvent, RatingEvent, UserSettings
from tests.match_helpers import API, finished_2_0, player, rating_of, set_rating, world
from tests.test_clubs_helpers import step_up


async def _board(client, w, h=None, **params):
    q = "&".join(f"{k}={v}" for k, v in params.items())
    r = await client.get(
        f"{API}/clubs/{w['club_id']}/leaderboard?{q}", headers=h or w["p"]["TK"]["h"]
    )
    assert r.status_code == 200, r.text
    return r.json()


async def _canon_club(client, sm):
    w = await world(client, sm, players=("TK", "MQ", "VD", "HN", "MH", "BP"))
    p = w["p"]
    await set_rating(sm, p["TK"]["id"], 1420, games=16, wins=11)
    newbie = await player(sm, w["club_id"], "Người Mới", 1700, "male", provisional_left=2)
    return w, newbie


async def test_canon_leaderboard_top3_my_position_and_provisional(client, sessionmaker):
    """AC: top 3 Minh Hoàng 1.612, Hải Nam 1.548, Bích Phương 1.486; Tuấn Kiệt #4
    "11T – 5B · 69%", "Vàng II → Vàng I còn 14 Elo"; provisional players are not listed."""
    w, newbie = await _canon_club(client, sessionmaker)
    j = await _board(client, w, period="season")
    top = [(x["display_name"], x["rating"], x["rank"]) for x in j["items"][:3]]
    assert top == [("Minh Hoàng", 1612, 1), ("Hải Nam", 1548, 2), ("Bích Phương", 1486, 3)]
    me = j["me"]
    assert me["rank"] == 4 and not me["provisional"]
    row = me["row"]
    assert (row["games"], row["wins"], row["losses"], row["win_pct"]) == (16, 11, 5, 69)
    assert (row["tier_name"], me["next_tier_name"], me["to_next_tier"]) == ("Vàng II", "Vàng I", 14)
    names = {x["display_name"] for x in j["items"]}
    assert "Người Mới" not in names and "Chủ Nhiệm" not in names  # provisional (BR-06-25)
    assert j["total"] == 6 and j["period_key"] == "Mùa 2026"
    mine = await _board(client, w, h=newbie["h"])
    assert mine["me"]["provisional"] and mine["me"]["rank"] is None
    assert mine["me"]["provisional_left"] == 2


async def test_month_columns_follow_confirmed_matches(client, sessionmaker):
    w, _ = await _canon_club(client, sessionmaker)
    p = w["p"]
    m = await finished_2_0(client, w)
    for k, team in (("TK", "A"), ("VD", "B")):
        r = await client.post(
            f"{API}/matches/{m['id']}/confirmations", headers=p[k]["h"], json={"team": team}
        )
        assert r.status_code == 200
    j = await _board(client, w, period="month")
    rows = {x["display_name"]: x for x in j["items"]}
    assert (rows["Tuấn Kiệt"]["games"], rows["Tuấn Kiệt"]["wins"], rows["Tuấn Kiệt"]["delta"]) == (
        1,
        1,
        18,
    )
    assert (rows["Hải Nam"]["games"], rows["Hải Nam"]["losses"], rows["Hải Nam"]["delta"]) == (
        1,
        1,
        -18,
    )
    assert rows["Minh Hoàng"]["games"] == 0
    allp = await _board(client, w, period="all")
    assert {x["display_name"]: x["games"] for x in allp["items"]}["Tuấn Kiệt"] == 1
    async with sessionmaker() as s:
        ev = await s.scalar(
            select(OutboxEvent).where(OutboxEvent.event_type == "leaderboard.updated")
        )
    assert ev is not None and ev.aggregate_id == uuid.UUID(w["club_id"])


async def test_ties_pagination_and_private_elo(client, sessionmaker):
    w, _ = await _canon_club(client, sessionmaker)
    p = w["p"]
    # MQ and VD: same Elo, same wins → the one who reached it first is above
    await set_rating(sessionmaker, p["MQ"]["id"], 1350, wins=2)
    await set_rating(sessionmaker, p["VD"]["id"], 1350, wins=2)
    t = datetime(2026, 11, 1, tzinfo=UTC)
    async with sessionmaker() as s:
        await s.execute(
            update(RatingEvent)
            .where(RatingEvent.user_id.in_([uuid.UUID(p["MQ"]["id"]), uuid.UUID(p["VD"]["id"])]))
            .values(created_at=t)
        )
        await s.commit()
    j = await _board(client, w)
    ranks = {x["display_name"]: x["rank"] for x in j["items"]}
    assert ranks["Minh Quân"] == ranks["Văn Đức"] == 5  # full tie shares the rank
    async with sessionmaker() as s:
        await s.execute(
            update(RatingEvent)
            .where(RatingEvent.user_id == uuid.UUID(p["VD"]["id"]))
            .values(created_at=datetime(2026, 10, 1, tzinfo=UTC))
        )
        await s.commit()
    j = await _board(client, w)
    order = [x["display_name"] for x in j["items"]]
    assert order.index("Văn Đức") < order.index("Minh Quân")
    # cursor pagination
    page1 = await _board(client, w, limit=4)
    assert len(page1["items"]) == 4 and page1["next_cursor"]
    page2 = await _board(client, w, limit=4, cursor=page1["next_cursor"])
    assert [x["rank"] for x in page2["items"]] == [5, 6]
    assert page2["next_cursor"] is None
    # A3: private Elo stays ranked but hidden for others
    async with sessionmaker() as s:
        st = await s.get(UserSettings, uuid.UUID(p["HN"]["id"]))
        assert st is not None
        st.elo_visibility = "private"
        await s.commit()
    j = await _board(client, w)
    hn = next(x for x in j["items"] if x["display_name"] == "Hải Nam")
    assert hn["rating"] is None and hn["rating_hidden"] and hn["rank"] == 2
    own = await _board(client, w, h=p["HN"]["h"])
    assert next(x for x in own["items"] if x["display_name"] == "Hải Nam")["rating"] == 1548


async def test_leaderboard_members_only(client, sessionmaker):
    from tests.test_sessions_helpers import fast_user

    w, _ = await _canon_club(client, sessionmaker)
    stranger = await fast_user(sessionmaker, "Người Lạ")
    r = await client.get(f"{API}/clubs/{w['club_id']}/leaderboard", headers=stranger["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    r = await client.get(f"{API}/seasons/current", headers=stranger["h"])
    assert r.status_code == 200 and r.json()["name"] == "Mùa 2026"


# ------------------------------------------------------------------ UC-06-07
NOTE = "Biên bản: phát hiện khai sai trình độ ở trận 18/11"


async def _adjust(client, w, actor, target, delta, note=NOTE, token=None):
    h = {**actor["h"], **({"X-Step-Up-Token": token} if token else {})}
    return await client.post(
        f"{API}/clubs/{w['club_id']}/members/{target['id']}/rating-adjustments",
        headers=h,
        json={"delta": delta, "note": note},
    )


async def test_manual_adjust(client, sessionmaker, sms):
    w = await world(client, sessionmaker)
    cn, tk = w["cn"], w["p"]["TK"]
    r = await _adjust(client, w, cn, tk, -30)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await _adjust(client, w, cn, tk, -30, note="ngắn quá")
    assert r.status_code == 422 and r.json()["code"] == "NOTE_REQUIRED"
    r = await _adjust(client, w, cn, cn, -30)
    assert r.status_code == 403 and r.json()["code"] == "SELF_ADJUST_FORBIDDEN"
    r = await _adjust(client, w, cn, tk, -250)
    assert r.status_code == 422 and r.json()["code"] == "RATING_ADJUST_LIMIT"
    tok = await step_up(client, sms, cn["h"], "elo.adjust")
    r = await _adjust(client, w, cn, tk, -30, token=tok)
    assert r.status_code == 201, r.text
    j = r.json()
    assert (j["rating_before"], j["rating_after"], j["tier_after"]) == (1420, 1390, "gold_2")
    assert (await rating_of(sessionmaker, tk["id"])).rating == 1390
    async with sessionmaker() as s:
        ev = await s.scalar(
            select(RatingEvent).where(
                RatingEvent.user_id == uuid.UUID(tk["id"]), RatingEvent.reason == "manual_adjust"
            )
        )
        assert ev is not None and ev.adjusted_by == uuid.UUID(cn["id"]) and ev.note == NOTE
        assert ev.match_id is None
        log = await s.scalar(select(AuditLog).where(AuditLog.action == "rating.adjust"))
        assert log is not None and log.auth_method == "otp" and log.step_up_id is not None
    # 30-day budget: 30 used, +200 ok, then +100 exceeds 300
    tok = await step_up(client, sms, cn["h"], "elo.adjust")
    assert (await _adjust(client, w, cn, tk, 200, token=tok)).status_code == 201
    r = await _adjust(client, w, cn, tk, 100)
    assert r.status_code == 422 and r.json()["details"]["used"] == 230


async def test_manual_adjust_permissions(client, sessionmaker):
    w = await world(client, sessionmaker)
    r = await _adjust(client, w, w["bcm"], w["p"]["TK"], 10)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"  # no scope
    r = await _adjust(client, w, w["p"]["MQ"], w["p"]["TK"], 10)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    from app.models import ClubMember, ClubMemberRole

    async with sessionmaker() as s:
        role = await s.scalar(
            select(ClubMemberRole)
            .join(ClubMember, ClubMember.id == ClubMemberRole.club_member_id)
            .where(ClubMember.user_id == uuid.UUID(w["bcm"]["id"]))
        )
        assert role is not None
        role.scope = {**(role.scope or {}), "can_adjust_elo": True}
        await s.commit()
    r = await _adjust(client, w, w["bcm"], w["p"]["TK"], 10)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"  # now allowed
