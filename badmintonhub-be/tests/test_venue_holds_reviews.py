"""F07 UC-07-05 (club fixed holds), UC-07-06 (reviews), UC-07-07 (open sessions), bookmarks,
UC-07-08 (CSV import), realtime frames and the daily hold extension."""

import uuid
from datetime import timedelta

from sqlalchemy import func, select, update

from app.core.config import settings
from app.core.db import utcnow
from app.models import Booking, ClubCourtHold, OutboxEvent, SessionRegistration, User
from app.services.notifications.handlers import realtime_frames
from app.services.realtime_access import can_subscribe
from app.workers.jobs.venues import extend_court_holds
from tests.conftest import add_to_club, make_club
from tests.test_bookings_api import API, at, court, day, hold, item
from tests.test_fund_expenses import quick_step_up
from tests.test_sessions_helpers import (
    KY_HOA,
    RACH_MIEU,
    TAN_PHONG,
    fast_user,
    new_session,
    seed_venues,
)


async def _club(sm):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    bcm = await fast_user(sm, "Tuấn Kiệt", 1420)
    await add_to_club(sm, club_id, bcm["id"], role="pro_committee")
    return club_id, cn, bcm


async def _token(sm, who, club_id) -> dict[str, str]:
    t = await quick_step_up(sm, who, f"court_hold.manage:{club_id}")
    return {**who["h"], "X-Step-Up-Token": t}


def _hold_body(courts, d, **over):
    return {
        "court_ids": courts,
        "weekday": d.isoweekday(),
        "start_time": "20:30",
        "end_time": "22:30",
        "valid_from": d.isoformat(),
        "valid_to": (d + timedelta(days=70)).isoformat(),
        **over,
    }


async def test_court_hold_create_conflicts_list_and_end(client, sessionmaker):
    """AC UC-07-05: 2 courts × 8 weeks = 16 confirmed bookings at 202.500; a taken week → 409
    listing the date and nothing created; skip_conflicts creates the rest."""
    club_id, cn, bcm = await _club(sessionmaker)
    d = day()
    c3, c4 = await court(sessionmaker, "Sân 3"), await court(sessionmaker, "Sân 4")
    url = f"{API}/clubs/{club_id}/court-holds"
    body = _hold_body([c3, c4], d)
    r = await client.post(url, headers=bcm["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.post(url, headers=cn["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await client.post(
        url,
        headers=await _token(sessionmaker, cn, club_id),
        json={**body, "valid_to": (d + timedelta(days=20)).isoformat()},
    )
    assert r.status_code == 422 and r.json()["code"] == "HOLD_TOO_SHORT"
    # somebody holds Sân 3 in week 3
    other = await fast_user(sessionmaker, "Khách")
    d3 = d + timedelta(days=14)
    assert (await hold(client, other["h"], item(c3, d3, "21:00", "22:00"))).status_code == 201
    r = await client.post(url, headers=await _token(sessionmaker, cn, club_id), json=body)
    assert r.status_code == 409 and r.json()["code"] == "COURT_UNAVAILABLE"
    assert r.json()["details"]["conflicts"] == [d3.isoformat()]
    async with sessionmaker() as s:
        assert await s.scalar(select(func.count()).select_from(ClubCourtHold)) == 0
    r = await client.post(
        url, headers=await _token(sessionmaker, cn, club_id), json={**body, "skip_conflicts": True}
    )
    assert r.status_code == 201, r.text
    j = r.json()
    assert j["bookings_created"] == 15 and len(j["skipped"]) == 1
    h3 = next(h for h in j["holds"] if h["court_name"] == "Sân 3")
    # 20:30–22:30 at Tân Phong: 3 peak slots × 60.000 + 1 × 45.000 = 225.000 − 10%
    assert h3["price_base"] == 225_000 and h3["price_per_session"] == 202_500
    assert h3["discount_pct"] == 10 and h3["upcoming_bookings"] == 7
    async with sessionmaker() as s:
        rows = (
            await s.scalars(select(Booking).where(Booking.club_court_hold_id.is_not(None)))
        ).all()
        assert len(rows) == 15 and {b.status for b in rows} == {"confirmed"}
        assert {b.price_total for b in rows} == {202_500} and {b.discount_amount for b in rows} == {
            22_500
        }
    # grid: club_hold with the club label; other courts free
    grid = (
        await client.get(
            f"{API}/venues/{TAN_PHONG}/availability",
            headers=other["h"],
            params={"date": d.isoformat()},
        )
    ).json()["days"][0]
    s3 = next(c for c in grid["courts"] if c["name"] == "Sân 3")["slots"]
    late = [s for s in s3 if s["status"] == "club_hold"]
    assert len(late) == 4 and late[0]["label"] == "CLB Smashers Q7 · giữ cố định"
    # detail badge + members list
    det = (await client.get(f"{API}/venues/{TAN_PHONG}", headers=other["h"])).json()
    assert det["club_holds"][0]["courts"] == ["Sân 3", "Sân 4"]
    assert det["club_holds"][0]["start_time"] == "20:30"
    lst = await client.get(url, headers=bcm["h"])
    assert lst.status_code == 200 and len(lst.json()) == 2
    assert (await client.get(url, headers=other["h"])).status_code == 403
    # booking a held slot as an outsider → 409
    r = await hold(client, other["h"], item(c4, d, "21:00", "22:00"))
    assert r.status_code == 409
    # end from week 5: future bookings from that day are cancelled, earlier ones kept
    cut = d + timedelta(days=28)
    r = await client.delete(
        f"{url}/{h3['id']}",
        headers=await _token(sessionmaker, cn, club_id),
        params={"from": cut.isoformat()},
    )
    assert r.status_code == 200, r.text
    assert r.json()["valid_to"] == (cut - timedelta(days=1)).isoformat()
    assert r.json()["upcoming_bookings"] == 3  # weeks 1, 2, 4 (week 3 was taken)


async def test_court_hold_extension_job(client, sessionmaker):
    club_id, cn, _ = await _club(sessionmaker)
    d = day()
    c5 = await court(sessionmaker, "Sân 5")
    body = _hold_body([c5], d, valid_to=(d + timedelta(days=120)).isoformat())
    r = await client.post(
        f"{API}/clubs/{club_id}/court-holds",
        headers=await _token(sessionmaker, cn, club_id),
        json=body,
    )
    assert r.json()["bookings_created"] == 8
    assert await extend_court_holds(sessionmaker) == 0
    assert await extend_court_holds(sessionmaker, now=utcnow() + timedelta(days=14)) == 2
    async with sessionmaker() as s:
        assert await s.scalar(select(func.count()).select_from(Booking)) == 10


async def test_hold_links_existing_club_session(client, sessionmaker):
    club_id, cn, bcm = await _club(sessionmaker)
    d = day()
    c3, c4 = await court(sessionmaker, "Sân 3"), await court(sessionmaker, "Sân 4")
    s = await new_session(
        client,
        sessionmaker,
        bcm["h"],
        club_id,
        start=utcnow() + timedelta(days=1),
        start_at=at(d, "20:30"),
        end_at=at(d, "22:30"),
    )
    r = await client.post(
        f"{API}/clubs/{club_id}/court-holds",
        headers=await _token(sessionmaker, cn, club_id),
        json=_hold_body([c3, c4], d),
    )
    assert r.status_code == 201, r.text
    async with sessionmaker() as db:
        linked = (
            await db.scalars(select(Booking).where(Booking.session_id == uuid.UUID(s["id"])))
        ).all()
        assert len(linked) == 2


async def test_reviews_eligibility_recompute_and_list(client, sessionmaker):
    """AC UC-07-06: check-in required; 5★ → count 313 and avg recomputed; delete restores."""
    club_id, _, bcm = await _club(sessionmaker)
    bp = await fast_user(sessionmaker, "Bích Phương", 1450)
    url = f"{API}/venues/{TAN_PHONG}/reviews/me"
    r = await client.put(url, headers=bp["h"], json={"stars": 5})
    assert r.status_code == 403 and r.json()["code"] == "REVIEW_NOT_ELIGIBLE"
    s = await new_session(client, sessionmaker, bcm["h"], club_id)
    async with sessionmaker() as db:
        db.add(
            SessionRegistration(
                session_id=uuid.UUID(s["id"]),
                user_id=uuid.UUID(bp["id"]),
                status="checked_in",
                slot_no=1,
            )
        )
        await db.commit()
    r = await client.put(url, headers=bp["h"], json={"stars": 6})
    assert r.status_code == 422 and r.json()["code"] == "INVALID_STARS"
    r = await client.put(
        url,
        headers=bp["h"],
        json={
            "stars": 5,
            "body": "Thảm êm, đèn tốt",
            "tags": ["Thảm êm", "Thảm êm", "Đèn không chói"],
        },
    )
    assert r.status_code == 201, r.text
    j = r.json()
    assert j["summary"]["review_count"] == 313 and j["summary"]["rating_avg"] == 4.7
    assert j["summary"]["distribution"]["5"] == 232
    assert (
        j["review"]["tags"] == ["Thảm êm", "Đèn không chói"] and j["review"]["checkins_here"] == 1
    )
    assert j["review"]["author"]["display_name"] and j["review"]["author"]["rating"] == 1450
    r = await client.put(
        url, headers=bp["h"], json={"stars": 1, "tags": ["Thảm êm", "Đèn không chói"]}
    )
    assert r.status_code == 200 and r.json()["summary"]["review_count"] == 313
    assert r.json()["summary"]["distribution"]["1"] == 3
    page = (await client.get(f"{API}/venues/{TAN_PHONG}/reviews", headers=bp["h"])).json()
    assert len(page["items"]) == 1 and page["mine"]["stars"] == 1 and page["can_review"]
    page2 = (await client.get(f"{API}/venues/{TAN_PHONG}/reviews", headers=bcm["h"])).json()
    assert page2["mine"] is None and page2["can_review"] is False
    assert {t["tag"] for t in page2["summary"]["tags"]} == {"Thảm êm", "Đèn không chói"}
    assert (await client.delete(url, headers=bp["h"])).status_code == 204
    v = (await client.get(f"{API}/venues/{TAN_PHONG}", headers=bp["h"])).json()
    assert v["review_count"] == 312 and v["rating_avg"] == 4.7


async def test_bookmarks(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker)
    assert (
        await client.post(f"{API}/venues/{RACH_MIEU}/bookmark", headers=u["h"])
    ).status_code == 204
    assert (
        await client.post(f"{API}/venues/{RACH_MIEU}/bookmark", headers=u["h"])
    ).status_code == 204
    assert (await client.get(f"{API}/venues/{RACH_MIEU}", headers=u["h"])).json()["bookmarked"]
    j = (await client.get(f"{API}/me/venue-bookmarks", headers=u["h"])).json()
    assert [v["id"] for v in j["items"]] == [RACH_MIEU]
    assert (
        await client.delete(f"{API}/venues/{RACH_MIEU}/bookmark", headers=u["h"])
    ).status_code == 204
    assert (await client.get(f"{API}/me/venue-bookmarks", headers=u["h"])).json()["items"] == []
    r = await client.post(
        f"{API}/venues/0193a000-0000-7000-8000-0000000000ff/bookmark", headers=u["h"]
    )
    assert r.status_code == 404


async def test_open_sessions_elo_radius_and_venue(client, sessionmaker):
    """AC UC-07-07: fits_my_elo hides 1.500–1.800 for Tuấn Kiệt (1.420); off → shown."""
    club_id, _, bcm = await _club(sessionmaker)
    tk = await fast_user(sessionmaker, "Tuấn Kiệt", 1420)
    base = utcnow() + timedelta(hours=6)
    s1 = await new_session(
        client,
        sessionmaker,
        bcm["h"],
        club_id,
        start=base,
        audience="public",
        elo_min=1250,
        elo_max=1650,
    )
    s2 = await new_session(
        client,
        sessionmaker,
        bcm["h"],
        club_id,
        start=base + timedelta(hours=1),
        audience="members_and_guests",
        elo_min=1500,
        elo_max=1800,
        court_ids=[await court(sessionmaker, "Sân 1")],
        capacity=4,
    )
    await new_session(client, sessionmaker, bcm["h"], club_id, start=base + timedelta(hours=2))
    url = f"{API}/explore/open-sessions"
    j = (await client.get(url, headers=tk["h"])).json()
    assert [x["id"] for x in j["items"]] == [s1["id"], s2["id"]]
    assert j["items"][0]["fits_my_elo"] and not j["items"][1]["fits_my_elo"]
    j = (await client.get(url, headers=tk["h"], params={"fits_my_elo": "true"})).json()
    assert [x["id"] for x in j["items"]] == [s1["id"]]
    j = (
        await client.get(
            url, headers=tk["h"], params={"near": "10.7380,106.7215", "radius_m": 5000}
        )
    ).json()
    assert len(j["items"]) == 2 and j["items"][0]["distance_m"] < 1000
    r = await client.get(url, headers=tk["h"], params={"radius_m": 5000})
    assert r.status_code == 422 and r.json()["code"] == "LOCATION_REQUIRED"
    j = (await client.get(url, headers=tk["h"], params={"limit": 1})).json()
    assert len(j["items"]) == 1 and j["next_cursor"]
    j2 = (
        await client.get(url, headers=tk["h"], params={"limit": 1, "cursor": j["next_cursor"]})
    ).json()
    assert [x["id"] for x in j2["items"]] == [s2["id"]] and j2["next_cursor"] is None
    j = (await client.get(f"{API}/venues/{TAN_PHONG}/open-sessions", headers=tk["h"])).json()
    assert len(j["items"]) == 2
    j = (await client.get(f"{API}/venues/{KY_HOA}/open-sessions", headers=tk["h"])).json()
    assert j["items"] == []


async def test_admin_import_dry_run_and_commit(client, sessionmaker, monkeypatch):
    await seed_venues(sessionmaker)
    admin = await fast_user(sessionmaker, "Admin")
    async with sessionmaker() as s:
        await s.execute(
            update(User).where(User.id == uuid.UUID(admin["id"])).values(email="ops@smashclub.app")
        )
        await s.commit()
    monkeypatch.setattr(settings, "platform_admin_emails", "ops@smashclub.app")
    csv_ok = (
        "name,address,district_code,lat,lng,courts,price_regular,price_peak,peak_from,peak_to,open,close,phone,is_partner,amenities\n"
        "Sân Mới Q4,1 Khánh Hội Q4,hcm_q4,10.758,106.703,4,70000,100000,"
        "17:00,21:00,06:00,22:00,0281,true,Đỗ xe máy;Wifi\n"
    )
    csv_bad = csv_ok + "Sân Lỗi,2 Q4,,10.7,106.7,3,90000,80000,,,,,,,\n"
    u = await fast_user(sessionmaker, "Thường")
    url = f"{API}/admin/venues/import"
    hdr = {"Content-Type": "text/csv"}
    r = await client.post(url, headers={**u["h"], **hdr}, content=csv_ok.encode())
    assert r.status_code == 403
    r = await client.post(url, headers={**admin["h"], **hdr}, content=csv_bad.encode())
    assert r.status_code == 200 and r.json()["valid"] == 1
    assert r.json()["errors"][0]["code"] == "PEAK_NOT_HIGHER" and r.json()["errors"][0]["row"] == 3
    r = await client.post(
        url, headers={**admin["h"], **hdr}, params={"dry_run": "false"}, content=csv_bad.encode()
    )
    assert r.status_code == 422 and r.json()["code"] == "IMPORT_INVALID"
    r = await client.post(
        url, headers={**admin["h"], **hdr}, params={"dry_run": "false"}, content=csv_ok.encode()
    )
    assert r.status_code == 200 and r.json()["created"] == 1, r.text
    found = (await client.get(f"{API}/venues", headers=admin["h"], params={"q": "Sân Mới"})).json()[
        "items"
    ]
    assert len(found) == 1 and found[0]["court_count"] == 4 and found[0]["is_partner"]
    det = (await client.get(f"{API}/venues/{found[0]['id']}", headers=admin["h"])).json()
    assert [p["price_per_hour"] for p in det["pricing_today"]] == [70_000, 100_000, 70_000]
    # re-import: an update, no duplicate
    r = await client.post(
        url, headers={**admin["h"], **hdr}, params={"dry_run": "false"}, content=csv_ok.encode()
    )
    assert r.json()["updated"] == 1


async def test_realtime_channel_and_frames(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker)
    d = day()
    c = await court(sessionmaker)
    g = (await hold(client, u["h"], item(c, d, "12:00", "13:00"))).json()
    async with sessionmaker() as s:
        ev = await s.scalar(select(OutboxEvent).where(OutboxEvent.event_type == "booking.held"))
        assert ev is not None and str(ev.aggregate_id) == g["group_id"]
        frames = await realtime_frames(s, ev)
        ch, event, data, only = frames[0]
        assert ch == f"venue:{TAN_PHONG}:availability:{d.isoformat()}"
        assert event == "availability.changed" and data["status"] == "held" and only is None
        assert await can_subscribe(s, uuid.UUID(u["id"]), ch)
        assert not await can_subscribe(
            s, uuid.UUID(u["id"]), f"venue:{uuid.uuid4()}:availability:2026-01-01"
        )


async def test_venue_search_filters(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker)
    p = {"near": "10.7380,106.7215", "radius_m": 10000}
    j = (
        await client.get(f"{API}/venues", headers=u["h"], params={**p, "max_price": 99_999})
    ).json()
    assert {v["name"] for v in j["items"]} == {"Sân Cầu Lông Tân Phong", "Sân Kỳ Hòa"}
    j = (await client.get(f"{API}/venues", headers=u["h"], params={**p, "min_rating": 4.5})).json()
    assert "Sân Kỳ Hòa" not in {v["name"] for v in j["items"]} and len(j["items"]) == 3
    tp = next(v for v in j["items"] if v["id"] == TAN_PHONG)
    assert tp["free_courts_tonight"] in (0, 6)  # 0 once it is past 22:00 in Asia/Ho_Chi_Minh
    j = (
        await client.get(f"{API}/venues", headers=u["h"], params={"lat": 10.738, "lng": 106.7215})
    ).json()
    assert j["items"][0]["id"] == TAN_PHONG
    r = await client.get(f"{API}/venues", headers=u["h"], params={"sort": "distance"})
    assert r.status_code == 422 and r.json()["code"] == "LOCATION_REQUIRED"
    j = (
        await client.get(f"{API}/venues", headers=u["h"], params={**p, "amenities": "Wifi"})
    ).json()
    assert [v["name"] for v in j["items"]] == ["Nhà thi đấu Rạch Miễu"]
