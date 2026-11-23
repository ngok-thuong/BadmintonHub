"""Onboarding (F01 UC-01-04/05, BR-01-15…19), /me, settings, tiers (F02 core)."""

import pytest
from sqlalchemy import select

from app.models import PlayerRating, RatingEvent, UserConsent, UserSettings
from app.services.rating.service import tier_for
from tests.conftest import phone_login

ME = "/api/v1/me"


async def test_new_phone_user_must_onboard(client, sms, sessionmaker):
    j = await phone_login(client, sms)
    assert j["is_new_user"] is True and j["onboarding_step"] == "profile"
    me = (await client.get(ME, headers=j["h"])).json()
    assert me["onboarding_step"] == "profile" and me["rating"] is None
    assert me["user"]["phone_masked"] == "+84 901 ••• 567"
    assert me["settings"]["elo_visibility"] == "club_members"
    assert me["settings"]["notify"]["remind_before_min"] == 120
    async with sessionmaker() as s:
        uid = j["user"]["id"]
        assert (await s.get(UserSettings, uid)) is not None
        docs = {c.document for c in (await s.scalars(select(UserConsent))).all()}
        assert docs == {"terms", "privacy"}  # BR-01-30


async def test_onboarding_needs_full_name_for_phone_users(client, sms):
    j = await phone_login(client, sms)
    r = await client.put(
        f"{ME}/onboarding/profile", headers=j["h"], json={"self_assessed_rating": 1350}
    )
    assert r.status_code == 422 and r.json()["details"]["field"] == "full_name"
    me = (await client.get(ME, headers=j["h"])).json()
    assert me["profile"]["onboarded_at"] is None


async def test_onboarding_kha_gives_1350_gold_3(client, sms, sessionmaker):
    j = await phone_login(client, sms)
    body = {
        "full_name": "  Trần   Tuấn Kiệt ",
        "self_assessed_rating": 1350,
        "events": ["MD", "XD", "MD"],
        "handedness": "right",
        "areas": ["q7", "q4"],
        "time_slots": ["evening", "weekend"],
    }
    r = await client.put(f"{ME}/onboarding/profile", headers=j["h"], json=body)
    assert r.status_code == 200, r.text
    me = r.json()
    assert me["onboarding_step"] == "done"
    assert me["profile"]["full_name"] == "Trần Tuấn Kiệt"
    assert me["profile"]["display_name"] == "Kiệt"
    assert me["profile"]["events"] == ["MD", "XD"]
    assert me["rating"]["rating"] == 1350 and me["rating"]["tier_name"] == "Vàng III"
    assert me["rating"]["provisional"] is True and me["rating"]["provisional_left"] == 5
    async with sessionmaker() as s:
        pr = (await s.scalars(select(PlayerRating))).one()
        assert pr.peak_rating == 1350 and pr.games_played == 0
        assert (await s.scalars(select(RatingEvent))).one().reason == "self_assessed"
    again = await client.put(f"{ME}/onboarding/profile", headers=j["h"], json=body)
    assert again.status_code == 409 and again.json()["code"] == "ALREADY_ONBOARDED"
    # Next login reports done.
    j2 = await phone_login(client, sms)
    assert j2["is_new_user"] is False and j2["onboarding_step"] == "done"


async def test_skip_level_uses_1200_and_flags_review(client, sms):
    j = await phone_login(client, sms)
    r = await client.put(f"{ME}/onboarding/profile", headers=j["h"], json={"full_name": "Hải Nam"})
    assert r.status_code == 200
    me = r.json()
    assert me["rating"]["rating"] == 1200 and me["rating"]["tier_name"] == "Bạc II"
    assert me["profile"]["needs_rating_review"] is True


@pytest.mark.parametrize("bad", [1100, 0, 2000])
async def test_rating_must_be_one_of_four_levels(client, sms, bad):
    j = await phone_login(client, sms)
    r = await client.put(
        f"{ME}/onboarding/profile",
        headers=j["h"],
        json={"full_name": "Hải Nam", "self_assessed_rating": bad},
    )
    assert r.status_code == 422 and r.json()["details"]["field"] == "self_assessed_rating"


async def test_reserved_name_rejected(client, sms):
    j = await phone_login(client, sms)
    r = await client.put(f"{ME}/onboarding/profile", headers=j["h"], json={"full_name": "Admin"})
    assert r.status_code == 422 and r.json()["code"] == "DISPLAY_NAME_NOT_ALLOWED"


async def test_complete_requires_profile_then_records_choice(client, sms):
    j = await phone_login(client, sms)
    r = await client.post(f"{ME}/onboarding:complete", headers=j["h"], json={"club_choice": "skip"})
    assert r.status_code == 403 and r.json()["code"] == "ONBOARDING_REQUIRED"
    await client.put(f"{ME}/onboarding/profile", headers=j["h"], json={"full_name": "Hải Nam"})
    r = await client.post(f"{ME}/onboarding:complete", headers=j["h"], json={"club_choice": "skip"})
    assert r.status_code == 204


async def test_profile_patch_is_gated_by_onboarding(client, sms):
    j = await phone_login(client, sms)
    r = await client.patch(f"{ME}/profile", headers=j["h"], json={"bio": "hi"})
    assert r.status_code == 403 and r.json()["code"] == "ONBOARDING_REQUIRED"  # BR-01-15
    await client.put(
        f"{ME}/onboarding/profile",
        headers=j["h"],
        json={"full_name": "Hải Nam", "self_assessed_rating": 1500},
    )
    r = await client.patch(
        f"{ME}/profile", headers=j["h"], json={"bio": "Đánh đôi", "self_assessed_rating": 1000}
    )
    assert r.status_code == 200
    me = r.json()
    # BR-02-05: re-basing allowed while games_played == 0.
    assert me["profile"]["bio"] == "Đánh đôi" and me["rating"]["rating"] == 1000


async def test_settings_patch_keeps_mandatory_categories_on(client, sms):
    j = await phone_login(client, sms)
    r = await client.patch(
        f"{ME}/settings",
        headers=j["h"],
        json={"notify": {"fund": False, "remind_before_min": 30}, "elo_visibility": "private"},
    )
    assert r.status_code == 200, r.text
    s = r.json()
    assert s["notify"]["fund"] is False and s["notify"]["remind_before_min"] == 30
    assert s["notify"]["club"] is True and s["elo_visibility"] == "private"
    bad = await client.patch(
        f"{ME}/settings", headers=j["h"], json={"notify": {"remind_before_min": 45}}
    )
    assert bad.status_code == 422


async def test_tiers_catalog_seeded(client, sms):
    j = await phone_login(client, sms)
    tiers = (await client.get("/api/v1/tiers", headers=j["h"])).json()
    assert len(tiers) == 11 and tiers[0]["code"] == "bronze" and tiers[-1]["max_rating"] is None
    seasons = (await client.get("/api/v1/seasons", headers=j["h"])).json()
    assert sum(s["is_current"] for s in seasons) == 1


def test_tier_progress_matches_canon():
    assert tier_for(1420).name == "Vàng II" and tier_for(1420).progress_pct == 79
    assert tier_for(1548).name == "Bạch Kim III" and tier_for(1548).progress_pct == 72
    assert tier_for(1000).progress_pct is None and tier_for(1000).to_next == 100
    assert tier_for(1800).name == "Kim Cương" and tier_for(1800).next_name is None


async def test_onboarding_name_becomes_the_account_name(client, sms):
    """Email / phone accounts have no provider name: /auth/me shows the onboarding name."""
    j = await phone_login(client, sms, "+84912000777")
    assert j["user"]["full_name"] is None
    r = await client.put(
        "/api/v1/me/onboarding/profile",
        headers=j["h"],
        json={"full_name": "Lan Ngọc", "self_assessed_rating": 1350},
    )
    assert r.status_code == 200, r.text
    me = await client.get("/api/v1/auth/me", headers=j["h"])
    assert me.json()["full_name"] == "Lan Ngọc"
