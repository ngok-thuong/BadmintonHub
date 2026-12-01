"""F03 UC-03-03 ``GET /clubs/search``, F01 UC-01-05 ``GET /clubs/suggestions`` (BR-03-06/07)."""

import uuid
from datetime import time

from sqlalchemy import update

from app.models import Club, ClubSchedule, PlayerProfile, PlayerRating
from app.services.clubs.discovery import fold, match_score, slot_of
from tests.conftest import add_to_club, make_club, phone_login
from tests.test_sessions_helpers import KY_HOA, TAN_PHONG, fast_user, seed_venues

API = "/api/v1"
Q7 = "10.7380,106.7192"  # Tân Phong; Kỳ Hòa is ~7 km away


# ------------------------------------------------------------------ pure rules
def test_match_score_br_03_06():
    full, why = match_score(
        avg_elo=1420,
        my_elo=1420,
        club_slots={"evening"},
        my_slots={"evening"},
        distance_m=500,
        area_match=False,
    )
    assert full == 100 and why == ["elo", "slot", "near"]
    # Elo 200 apart → 25/50; no slot; 13 km → half the distance score; area ignored with `near`
    s, why = match_score(
        avg_elo=1620,
        my_elo=1420,
        club_slots={"early"},
        my_slots={"evening"},
        distance_m=13_000,
        area_match=True,
    )
    assert s == 35 and why == []
    # no location: the club's district in my areas counts as near; no average Elo yet → 0 for Elo
    s, why = match_score(
        avg_elo=None,
        my_elo=1420,
        club_slots=set(),
        my_slots=set(),
        distance_m=None,
        area_match=True,
    )
    assert s == 20 and why == ["area"]
    assert match_score(
        avg_elo=2000,
        my_elo=1200,
        club_slots=set(),
        my_slots=set(),
        distance_m=30_000,
        area_match=False,
    ) == (0, [])


def test_fold_and_slots():
    assert fold("Cầu Lông Nữ Q3") == "cau long nu q3"
    assert fold("Đức Thịnh") == "duc thinh"
    assert slot_of(2, time(6, 0)) == {"early"}
    assert slot_of(3, time(12, 0)) == {"noon"}
    assert slot_of(6, time(19, 30)) == {"weekend", "evening"}
    assert slot_of(7, time(9, 30)) == {"weekend"}


# ------------------------------------------------------------------ fixtures
async def _club(sm, chair, name, *, venue, area, sched, mode="approval", listed=True, elos=()):
    cid = await make_club(sm, chair["id"], name=name, join_mode=mode, listed=listed)
    async with sm() as s:
        await s.execute(
            update(Club)
            .where(Club.id == cid)
            .values(home_venue_id=uuid.UUID(venue) if venue else None, area_code=area)
        )
        for wd, hh, mm in sched:
            s.add(
                ClubSchedule(
                    club_id=cid, weekday=wd, start_time=time(hh, mm), end_time=time(hh + 2, mm)
                )
            )
        await s.commit()
    for rating in elos:
        u = await fast_user(sm, "Thành Viên", rating)
        await add_to_club(sm, cid, u["id"])
        await _settle_rating(sm, u["id"], rating)
    await _settle_rating(sm, chair["id"], None)
    return str(cid)


async def _settle_rating(sm, user_id, rating):
    """Ratings stay provisional for 5 games (excluded from the club average): mark them settled."""
    async with sm() as s:
        values: dict = {"provisional_left": 0}
        if rating is not None:
            values["rating"] = rating
        await s.execute(
            update(PlayerRating).where(PlayerRating.user_id == uuid.UUID(user_id)).values(**values)
        )
        await s.commit()


async def _world(sm):
    """Tuấn Kiệt (1.420, tối, Q7) + Thủ Đức (match), Nữ Q3 (far, early, 1.700), invite-only,
    unlisted, and a club he already belongs to."""
    await seed_venues(sm)
    me = await fast_user(sm, "Tuấn Kiệt", 1350)
    await _settle_rating(sm, me["id"], 1420)
    async with sm() as s:
        await s.execute(
            update(PlayerProfile)
            .where(PlayerProfile.user_id == uuid.UUID(me["id"]))
            .values(time_slots=["evening"], areas=["hcm_q7"])
        )
        await s.commit()
    chair = await fast_user(sm, "Đức Thịnh", 1420)
    ids = {
        "thu_duc": await _club(
            sm,
            chair,
            "Badminton Thủ Đức Club",
            venue=TAN_PHONG,
            area="hcm_q7",
            sched=[(6, 19, 30)],
            mode="open",
            elos=(1400, 1440),
        ),
        "nu_q3": await _club(
            sm,
            chair,
            "Cầu Lông Nữ Q3",
            venue=KY_HOA,
            area="hcm_q3",
            sched=[(2, 6, 0)],
            elos=(1700, 1700),
        ),
        "private": await _club(
            sm,
            chair,
            "Hội Kín",
            venue=TAN_PHONG,
            area="hcm_q7",
            sched=[(6, 19, 30)],
            mode="invite_only",
        ),
        "unlisted": await _club(
            sm, chair, "CLB Ẩn", venue=TAN_PHONG, area="hcm_q7", sched=[], listed=False
        ),
        "mine": await _club(sm, chair, "Hội Cầu Lông IT SG", venue=None, area=None, sched=[]),
    }
    await add_to_club(sm, ids["mine"], me["id"])
    return me, ids


# ------------------------------------------------------------------ API
async def test_search_ranks_and_hides_invite_only_and_unlisted(client, sessionmaker):
    me, ids = await _world(sessionmaker)
    r = await client.get(f"{API}/clubs/search", headers=me["h"])
    assert r.status_code == 200, r.text
    items = r.json()["items"]
    got = [i["id"] for i in items]
    assert ids["private"] not in got and ids["unlisted"] not in got  # BR-03-07
    assert got[0] == ids["thu_duc"] and set(got) == {ids["thu_duc"], ids["nu_q3"], ids["mine"]}
    top = items[0]
    assert top["match_score"] == 100 and top["match_reasons"] == ["elo", "slot", "area"]
    assert top["avg_elo"] == 1420 and top["member_count"] == 3 and top["join_mode"] == "open"
    assert top["home_venue"]["name"] == "Sân Cầu Lông Tân Phong" and top["distance_m"] is None
    assert [s["weekday"] for s in top["schedules"]] == [6]
    assert next(i for i in items if i["id"] == ids["mine"])["is_member"] is True
    scores = [i["match_score"] for i in items]
    assert scores == sorted(scores, reverse=True)


async def test_search_filters(client, sessionmaker):
    me, ids = await _world(sessionmaker)

    async def ids_for(**params) -> list[str]:
        r = await client.get(f"{API}/clubs/search", headers=me["h"], params=params)
        assert r.status_code == 200, r.text
        return [i["id"] for i in r.json()["items"]]

    assert await ids_for(q="cau long nu") == [ids["nu_q3"]]  # accent-free name match
    assert await ids_for(q="THỦ ĐỨC") == [ids["thu_duc"]]
    assert await ids_for(q="hội kín") == []
    assert await ids_for(mode="open") == [ids["thu_duc"]]
    assert await ids_for(slot="early") == [ids["nu_q3"]]
    assert await ids_for(slot="weekend") == [ids["thu_duc"]]
    # Nữ Q3 averages 1.700; "mine" averages 1.420 (chairman + Tuấn Kiệt)
    assert set(await ids_for(elo=1420)) == {ids["thu_duc"], ids["mine"]}
    near = await client.get(
        f"{API}/clubs/search", headers=me["h"], params={"near": Q7, "near_only": True}
    )
    assert [i["id"] for i in near.json()["items"]] == [ids["thu_duc"]]
    assert near.json()["items"][0]["distance_m"] < 50
    # with `near`, distance replaces the area match and is reported
    far = await client.get(f"{API}/clubs/search", headers=me["h"], params={"near": Q7})
    q3 = next(i for i in far.json()["items"] if i["id"] == ids["nu_q3"])
    assert 6000 < q3["distance_m"] < 8000
    bad = await client.get(f"{API}/clubs/search", headers=me["h"], params={"near_only": True})
    assert bad.status_code == 422
    assert (
        await client.get(f"{API}/clubs/search", headers=me["h"], params={"slot": "midnight"})
    ).status_code == 422


async def test_search_cursor_pages_without_duplicates(client, sessionmaker):
    me, ids = await _world(sessionmaker)
    seen: list[str] = []
    cursor = None
    for _ in range(5):
        params: dict = {"limit": 1}
        if cursor:
            params["cursor"] = cursor
        j = (await client.get(f"{API}/clubs/search", headers=me["h"], params=params)).json()
        seen += [i["id"] for i in j["items"]]
        cursor = j["next_cursor"]
        if cursor is None:
            break
    assert len(seen) == 3 and len(set(seen)) == 3 and seen[0] == ids["thu_duc"]
    r = await client.get(f"{API}/clubs/search", headers=me["h"], params={"cursor": "bm9wZQ"})
    assert r.status_code == 422


async def test_suggestions_skip_my_clubs_and_cap_at_five(client, sessionmaker):
    me, ids = await _world(sessionmaker)
    r = await client.get(f"{API}/clubs/suggestions?context=onboarding", headers=me["h"])
    assert r.status_code == 200, r.text
    got = [i["id"] for i in r.json()["items"]]
    assert got == [ids["thu_duc"], ids["nu_q3"]]  # not "mine", not invite-only / unlisted
    chair = await fast_user(sessionmaker, "Chủ Nhiệm")
    for n in range(5):
        await _club(sessionmaker, chair, f"CLB Thêm {n}", venue=None, area=None, sched=[])
    r = await client.get(f"{API}/clubs/suggestions", headers=me["h"], params={"near": Q7})
    items = r.json()["items"]
    assert len(items) == 5 and items[0]["id"] == ids["thu_duc"]
    assert items[0]["distance_m"] is not None
    assert (
        await client.get(f"{API}/clubs/suggestions?context=feed", headers=me["h"])
    ).status_code == 422


async def test_discovery_requires_onboarding(client, sms):
    j = await phone_login(client, sms, "+84909999998")
    for path in ("/clubs/search", "/clubs/suggestions"):
        r = await client.get(f"{API}{path}", headers=j["h"])
        assert r.status_code == 403 and r.json()["code"] == "ONBOARDING_REQUIRED"
    assert (await client.get(f"{API}/clubs/search")).status_code == 401
