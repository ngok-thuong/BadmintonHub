"""F06 UC-06-04 (confirmation), UC-06-05 (dispute / resolve / void + Elo reversal),
UC-06-06 (Elo, CANON numbers, idempotent) and the auto-confirm job."""

import uuid
from datetime import timedelta

from sqlalchemy import func, select, update

from app.core.db import utcnow
from app.models import Match, MatchConfirmation, OutboxEvent, RatingEvent
from app.services.matches.confirmations import auto_confirm
from app.services.rating.service import EloService
from tests.match_helpers import API, finished_2_0, live_match, rating_of, world
from tests.test_clubs_helpers import step_up


async def _confirm(client, user, match_id, team, **kw):
    return await client.post(
        f"{API}/matches/{match_id}/confirmations",
        headers=user["h"],
        json={"team": team, **kw},
    )


async def _rating_events(sm, match_id, reason="match"):
    async with sm() as s:
        return list(
            (
                await s.scalars(
                    select(RatingEvent).where(
                        RatingEvent.match_id == uuid.UUID(match_id), RatingEvent.reason == reason
                    )
                )
            ).all()
        )


async def test_tap_and_qr_confirm_then_elo_once(client, sessionmaker):
    """AC UC-06-04 + UC-06-06: TK (A) taps, VĐ (B) scans the QR → confirmed, 2 confirmation rows,
    Elo once: expected_a ≈ 0.4328, TK 1.420 → 1.438, MQ 1.390, VĐ 1.320, HN 1.530 (Σ Δ = 0)."""
    w = await world(client, sessionmaker)
    p = w["p"]
    m = await finished_2_0(client, w)
    detail = (await client.get(f"{API}/matches/{m['id']}", headers=p["TK"]["h"])).json()
    assert detail["status"] == "finished" and detail["winner_team"] == "A"
    assert [(g["a"], g["b"]) for g in detail["games"]] == [(21, 18), (21, 17)]
    assert detail["preview"]["delta_if_a_wins"] == 18
    r = await _confirm(client, p["TK"], m["id"], "A")
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "finished"
    assert [c["display_name"] for c in r.json()["confirmations"]] == ["Tuấn Kiệt"]
    qr = await client.get(f"{API}/matches/{m['id']}/confirm-qr", headers=w["bcm"]["h"])
    assert qr.status_code == 200, qr.text
    r = await _confirm(client, p["VD"], m["id"], "B", method="qr", qr_token=qr.json()["token"])
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["status"] == "confirmed" and j["expected_a"] == 0.4328 and j["preview"] is None
    after = {
        x["display_name"]: (x["rating_before"], x["rating_after"], x["delta"])
        for x in j["participants"]
    }
    assert after == {
        "Tuấn Kiệt": (1420, 1438, 18),
        "Minh Quân": (1372, 1390, 18),
        "Văn Đức": (1338, 1320, -18),
        "Hải Nam": (1548, 1530, -18),
    }
    evs = await _rating_events(sessionmaker, m["id"])
    assert len(evs) == 4 and sum(e.delta for e in evs) == 0
    tk = await rating_of(sessionmaker, p["TK"]["id"])
    assert (tk.rating, tk.games_played, tk.wins, tk.peak_rating) == (1438, 1, 1, 1438)
    async with sessionmaker() as s:
        assert (
            await s.scalar(
                select(func.count()).where(MatchConfirmation.match_id == uuid.UUID(m["id"]))
            )
        ) == 2
        types = (await s.scalars(select(OutboxEvent.event_type))).all()
        tier = await s.scalar(
            select(OutboxEvent).where(
                OutboxEvent.event_type == "rating.tier_changed",
                OutboxEvent.aggregate_id == uuid.UUID(p["TK"]["id"]),
            )
        )
    assert "match.confirmed" in types and "leaderboard.updated" in types
    assert types.count("rating.updated") == 4
    assert tier is not None and tier.payload == {
        "from": "gold_2",
        "to": "gold_1",
        "match_id": m["id"],
    }  # "Bạn lên hạng Vàng I!"
    # E1 of UC-06-06: running the Elo job again changes nothing
    async with sessionmaker() as s:
        mm = await s.get(Match, uuid.UUID(m["id"]))
        assert mm is not None
        assert await EloService(s).apply_match(mm) == []
        await s.commit()
    assert len(await _rating_events(sessionmaker, m["id"])) == 4
    assert (await rating_of(sessionmaker, p["TK"]["id"])).rating == 1438


async def test_b_wins_minus_14_and_minh_quan_drops_a_tier(client, sessionmaker):
    w = await world(client, sessionmaker)
    p = w["p"]
    m, sc = await live_match(client, w)
    await sc.rallies("B" * 21 + "B" * 21)
    await _confirm(client, p["MQ"], m["id"], "A")
    r = await _confirm(client, p["HN"], m["id"], "B")
    j = r.json()
    assert j["status"] == "confirmed" and j["winner_team"] == "B"
    d = {x["display_name"]: (x["rating_after"], x["delta"]) for x in j["participants"]}
    assert d == {
        "Tuấn Kiệt": (1406, -14),
        "Minh Quân": (1358, -14),
        "Văn Đức": (1352, 14),
        "Hải Nam": (1562, 14),
    }
    async with sessionmaker() as s:
        ev = await s.scalar(
            select(OutboxEvent).where(
                OutboxEvent.event_type == "rating.tier_changed",
                OutboxEvent.aggregate_id == uuid.UUID(p["MQ"]["id"]),
            )
        )
    assert ev is not None and ev.payload["to"] == "gold_3"  # Vàng III


async def test_confirmation_rejections(client, sessionmaker):
    w = await world(client, sessionmaker)
    p = w["p"]
    m, sc = await live_match(client, w)
    r = await _confirm(client, p["TK"], m["id"], "A")
    assert r.status_code == 409 and r.json()["code"] == "MATCH_NOT_FINISHED"
    await sc.rallies("A" * 42)
    r = await _confirm(client, p["TK"], m["id"], "B")  # not on team B
    assert r.status_code == 403 and r.json()["code"] == "NOT_PARTICIPANT"
    r = await _confirm(client, w["bcm"], m["id"], "A")
    assert r.status_code == 403 and r.json()["code"] == "NOT_PARTICIPANT"
    r = await _confirm(client, p["VD"], m["id"], "B", method="qr", qr_token="123.abc")
    assert r.status_code == 422 and r.json()["code"] == "CONFIRM_QR_INVALID"
    assert (await _confirm(client, p["TK"], m["id"], "A")).status_code == 200
    # AC: Minh Quân (team A too) after Tuấn Kiệt → ALREADY_CONFIRMED
    r = await _confirm(client, p["MQ"], m["id"], "A")
    assert r.status_code == 409 and r.json()["code"] == "ALREADY_CONFIRMED"
    # after a confirmation the final point can no longer be undone (BR-06-09)
    r = await sc.send([sc.ev("undo")])
    assert r.status_code == 409 and r.json()["code"] == "ALREADY_CONFIRMED"
    # QR expired
    qr = (await client.get(f"{API}/matches/{m['id']}/confirm-qr", headers=w["bcm"]["h"])).json()
    old = str(int(utcnow().timestamp()) - 1) + "." + qr["token"].split(".")[1]
    r = await _confirm(client, p["VD"], m["id"], "B", method="qr", qr_token=old)
    assert r.json()["code"] == "CONFIRM_QR_INVALID"
    r = await client.get(f"{API}/matches/{m['id']}/confirm-qr", headers=p["HN"]["h"])
    assert r.status_code == 403


async def test_friendly_match_confirmed_without_elo(client, sessionmaker):
    w = await world(client, sessionmaker)
    m = await finished_2_0(client, w, is_ranked=False)
    await _confirm(client, w["p"]["TK"], m["id"], "A")
    r = await _confirm(client, w["p"]["VD"], m["id"], "B")
    assert r.json()["status"] == "confirmed"
    assert await _rating_events(sessionmaker, m["id"]) == []
    assert (await rating_of(sessionmaker, w["p"]["TK"]["id"])).games_played == 0


async def test_auto_confirm_after_24h(client, sessionmaker):
    """AC: only team A confirmed and 24 h passed without a dispute → the job confirms."""
    w = await world(client, sessionmaker)
    m = await finished_2_0(client, w)
    other = await finished_2_0(client, w, court_label="Sân 4")  # nobody confirms this one
    await _confirm(client, w["p"]["TK"], m["id"], "A")
    assert await auto_confirm(sessionmaker) == {"confirmed": 0, "overdue": 0}
    later = utcnow() + timedelta(hours=24, minutes=1)
    assert await auto_confirm(sessionmaker, now=later) == {"confirmed": 1, "overdue": 1}
    assert await auto_confirm(sessionmaker, now=later) == {"confirmed": 0, "overdue": 1}
    assert await auto_confirm(sessionmaker, now=later + timedelta(hours=1)) == {
        "confirmed": 0,
        "overdue": 0,
    }
    async with sessionmaker() as s:
        mm = await s.get(Match, uuid.UUID(m["id"]))
        oo = await s.get(Match, uuid.UUID(other["id"]))
        assert mm is not None and mm.status == "confirmed"
        assert oo is not None and oo.status == "finished"
    assert len(await _rating_events(sessionmaker, m["id"])) == 4
    # A2: nobody confirmed → the BCM decides
    r = await client.post(
        f"{API}/matches/{other['id']}/resolve",
        headers=w["bcm"]["h"],
        json={"action": "keep", "note": "Xác nhận thay theo biên bản"},
    )
    assert r.status_code == 409  # deadline not passed in real time
    async with sessionmaker() as s:
        await s.execute(
            update(Match)
            .where(Match.id == uuid.UUID(other["id"]))
            .values(confirm_deadline_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    r = await client.post(
        f"{API}/matches/{other['id']}/resolve",
        headers=w["bcm"]["h"],
        json={"action": "keep", "note": "Xác nhận thay theo biên bản"},
    )
    assert r.status_code == 200 and r.json()["status"] == "confirmed"


async def test_dispute_and_resolve(client, sessionmaker):
    w = await world(client, sessionmaker)
    p = w["p"]
    m = await finished_2_0(client, w)
    r = await _confirm(client, p["VD"], m["id"], "B", decision="dispute")
    assert r.status_code == 422  # a reason is needed
    r = await _confirm(
        client, p["VD"], m["id"], "B", decision="dispute", note="game 2 thực tế 19–21"
    )
    assert r.status_code == 200 and r.json()["status"] == "disputed"
    r = await _confirm(client, p["TK"], m["id"], "A")
    assert r.status_code == 409 and r.json()["code"] == "MATCH_NOT_FINISHED"
    # members cannot resolve
    r = await client.post(
        f"{API}/matches/{m['id']}/resolve",
        headers=p["TK"]["h"],
        json={"action": "keep", "note": "giữ nguyên"},
    )
    assert r.status_code == 403
    # invalid corrected score
    r = await client.post(
        f"{API}/matches/{m['id']}/resolve",
        headers=w["bcm"]["h"],
        json={"action": "edit", "games": [{"a": 21, "b": 18}, {"a": 21, "b": 20}], "note": "sửa"},
    )
    assert r.status_code == 422 and r.json()["code"] == "INVALID_GAME_SCORE"
    assert r.json()["details"]["game_no"] == 2
    r = await client.post(
        f"{API}/matches/{m['id']}/resolve",
        headers=w["bcm"]["h"],
        json={
            "action": "edit",
            "games": [{"a": 21, "b": 18}, {"a": 19, "b": 21}, {"a": 15, "b": 21}],
            "note": "Sửa theo video",
        },
    )
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["status"] == "confirmed" and j["winner_team"] == "B" and len(j["games"]) == 3
    assert {x["delta"] for x in j["participants"]} == {14, -14}


async def test_dispute_window_and_self_resolve(client, sessionmaker):
    from tests.match_helpers import player

    w = await world(client, sessionmaker)
    # a BCM who plays and disputes cannot resolve their own dispute
    bcm_player = await player(
        sessionmaker, w["club_id"], "Quang Huy", 1338, "male", role="pro_committee"
    )
    from tests.match_helpers import check_in

    await check_in(sessionmaker, w["session"]["id"], [bcm_player])
    w["p"]["QH"] = bcm_player
    m = await finished_2_0(client, w, b=("VD", "QH"))
    r = await _confirm(client, bcm_player, m["id"], "B", decision="dispute", note="sai điểm")
    assert r.json()["status"] == "disputed"
    r = await client.post(
        f"{API}/matches/{m['id']}/resolve",
        headers=bcm_player["h"],
        json={"action": "void", "note": "huỷ"},
    )
    assert r.status_code == 403 and r.json()["code"] == "SELF_RESOLVE_FORBIDDEN"
    r = await client.post(
        f"{API}/matches/{m['id']}/resolve",
        headers=w["cn"]["h"],
        json={"action": "void", "note": "Huỷ do tranh chấp"},
    )
    assert r.status_code == 200 and r.json()["status"] == "void"
    assert await _rating_events(sessionmaker, m["id"]) == []
    # E1: dispute after 24 h
    m2 = await finished_2_0(client, w, court_label="Sân 4")
    async with sessionmaker() as s:
        await s.execute(
            update(Match)
            .where(Match.id == uuid.UUID(m2["id"]))
            .values(confirm_deadline_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    r = await _confirm(client, w["p"]["TK"], m2["id"], "A", decision="dispute", note="sai")
    assert r.status_code == 409 and r.json()["code"] == "DISPUTE_WINDOW_CLOSED"


async def test_void_confirmed_match_reverses_elo(client, sessionmaker, sms):
    """UC-06-05 A1 / BR-06-26: compensating match_void rows, ratings and counters restored."""
    w = await world(client, sessionmaker)
    p = w["p"]
    before = {k: await rating_of(sessionmaker, p[k]["id"]) for k in ("TK", "VD")}
    m = await finished_2_0(client, w)
    await _confirm(client, p["TK"], m["id"], "A")
    await _confirm(client, p["VD"], m["id"], "B")
    url = f"{API}/matches/{m['id']}/void"
    body = {"reason": "Phát hiện gian lận tỉ số"}
    r = await client.post(url, headers=w["bcm"]["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "STEP_UP_REQUIRED"
    r = await client.post(url, headers=p["TK"]["h"], json=body)
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    tok = await step_up(client, sms, w["bcm"]["h"], "match.void")
    r = await client.post(url, headers={**w["bcm"]["h"], "X-Step-Up-Token": tok}, json=body)
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "void" and r.json()["void_reason"] == body["reason"]
    voids = await _rating_events(sessionmaker, m["id"], "match_void")
    assert sorted(e.delta for e in voids) == [-18, -18, 18, 18]
    assert len(await _rating_events(sessionmaker, m["id"])) == 4  # old rows untouched
    for k in ("TK", "VD"):
        now = await rating_of(sessionmaker, p[k]["id"])
        b = before[k]
        assert (now.rating, now.games_played, now.wins, now.provisional_left) == (
            b.rating,
            b.games_played,
            b.wins,
            b.provisional_left,
        )
    # again → not voidable, and the reversal is not repeated
    tok = await step_up(client, sms, w["bcm"]["h"], "match.void")
    r = await client.post(url, headers={**w["bcm"]["h"], "X-Step-Up-Token": tok}, json=body)
    assert r.status_code == 409 and r.json()["code"] == "MATCH_NOT_VOIDABLE"
    async with sessionmaker() as s:
        mm = await s.get(Match, uuid.UUID(m["id"]))
        assert mm is not None
        assert await EloService(s).reverse_match(mm, None, None) == []
    async with sessionmaker() as s:
        n = await s.scalar(
            select(func.count()).where(
                OutboxEvent.event_type == "match.voided",
                OutboxEvent.aggregate_id == uuid.UUID(m["id"]),
            )
        )
    assert n == 1


async def test_void_window_and_provisional_restore(client, sessionmaker, sms):
    w = await world(client, sessionmaker)
    p = w["p"]
    from tests.match_helpers import set_rating

    await set_rating(sessionmaker, p["TK"]["id"], 1420, provisional_left=3, games=2, wins=1)
    m = await finished_2_0(client, w)
    await _confirm(client, p["TK"], m["id"], "A")
    await _confirm(client, p["HN"], m["id"], "B")
    tk = await rating_of(sessionmaker, p["TK"]["id"])
    assert (tk.provisional_left, tk.games_played, tk.wins) == (2, 3, 2)
    tok = await step_up(client, sms, w["cn"]["h"], "match.void")
    r = await client.post(
        f"{API}/matches/{m['id']}/void",
        headers={**w["cn"]["h"], "X-Step-Up-Token": tok},
        json={"reason": "Nhập nhầm đội hình"},
    )
    assert r.status_code == 200
    tk = await rating_of(sessionmaker, p["TK"]["id"])
    assert (tk.rating, tk.provisional_left, tk.games_played, tk.wins) == (1420, 3, 2, 1)
    # 7-day window
    m2 = await finished_2_0(client, w, court_label="Sân 4")
    await _confirm(client, p["TK"], m2["id"], "A")
    await _confirm(client, p["HN"], m2["id"], "B")
    async with sessionmaker() as s:
        await s.execute(
            update(Match)
            .where(Match.id == uuid.UUID(m2["id"]))
            .values(confirmed_at=utcnow() - timedelta(days=8))
        )
        await s.commit()
    tok = await step_up(client, sms, w["cn"]["h"], "match.void")
    r = await client.post(
        f"{API}/matches/{m2['id']}/void",
        headers={**w["cn"]["h"], "X-Step-Up-Token": tok},
        json={"reason": "Quá hạn"},
    )
    assert r.status_code == 409 and r.json()["code"] == "VOID_WINDOW_CLOSED"
