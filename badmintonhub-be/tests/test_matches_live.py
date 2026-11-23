"""F06 UC-06-02: batch score events, idempotency (I-09), seq rules, scorer lock (BR-06-14),
undo across games, pause, early cancel."""

import asyncio
import uuid

from sqlalchemy import func, select, text

from app.models import Match, MatchGame, ScoreEvent
from tests.match_helpers import (
    API,
    Scorer,
    alternating,
    create_match,
    give_device,
    live_match,
    second_device,
    world,
)


async def _game2_14_12(client, w):
    """CANON: game 1 A 21–18, game 2 at 14–12 with A serving from the right."""
    m, sc = await live_match(client, w)
    await sc.rallies("B" * 18 + "A" * 21)
    r = await sc.rallies(alternating(14, 12))
    st = r.json()["state"]
    if st["server_team"] != "A":
        r = await sc.send([sc.ev("serve_change", "A")])
        st = r.json()["state"]
    assert (st["game_no"], st["score_a"], st["score_b"]) == (2, 14, 12)
    assert (st["server_team"], st["server_side"]) == ("A", "right")
    return m, sc


async def test_canon_point_to_serving_team(client, sessionmaker):
    w = await world(client, sessionmaker)
    m, sc = await _game2_14_12(client, w)
    pos = (await client.get(f"{API}/matches/{m['id']}", headers=w["bcm"]["h"])).json()["state"]
    r = await sc.send([sc.ev("point", "A", score_a_after=15, score_b_after=12)])
    assert r.status_code == 200, r.text
    st = r.json()["state"]
    assert (st["score_a"], st["score_b"], st["server_team"], st["server_side"]) == (
        15,
        12,
        "A",
        "left",
    )
    assert st["server_position"] == pos["server_position"]  # same server, other box


async def test_canon_point_to_receivers(client, sessionmaker):
    w = await world(client, sessionmaker)
    m, sc = await _game2_14_12(client, w)
    r = await sc.send([sc.ev("point", "B", server_team="B", server_side="left")])
    st = r.json()["state"]
    assert (st["score_a"], st["score_b"], st["server_team"], st["server_side"]) == (
        14,
        13,
        "B",
        "left",
    )
    assert r.json()["status"] == "live"


async def test_deuce_and_golden_point_through_api(client, sessionmaker):
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    r = await sc.rallies(alternating(20, 20) + "A")
    st = r.json()["state"]
    assert (st["game_no"], st["score_a"], st["score_b"], st["phase"]) == (1, 21, 20, "game_point")
    r = await sc.rallies("B" + "AB" * 8)
    st = r.json()["state"]
    assert (st["score_a"], st["score_b"]) == (29, 29) and st["phase"] == "golden_point"
    r = await sc.rallies("B")
    st = r.json()["state"]
    assert st["games"] == [{"no": 1, "a": 29, "b": 30, "w": "B"}] and st["game_no"] == 2
    async with sessionmaker() as s:
        kinds = (
            await s.scalars(
                select(ScoreEvent.kind)
                .where(ScoreEvent.match_id == uuid.UUID(m["id"]), ScoreEvent.seq == sc.seq)
                .order_by(ScoreEvent.id)
            )
        ).all()
        assert kinds == ["point", "game_end", "switch_ends"]
        g = await s.get(MatchGame, (uuid.UUID(m["id"]), 1))
        assert g is not None and (g.score_a, g.score_b, g.winner_team) == (29, 30, "B")


async def test_undo_reopens_game_two_and_match(client, sessionmaker):
    """AC: mis-tap +1 A wins game 2 21–19 → undo → 20–19, match_games game 2 gone, undo event
    points at the reverted seq."""
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    await sc.rallies("A" * 21)
    await sc.rallies(alternating(20, 19))
    r = await sc.rallies("A")
    assert r.json()["status"] == "finished"
    bad = sc.seq
    async with sessionmaker() as s:
        assert await s.get(MatchGame, (uuid.UUID(m["id"]), 2)) is not None
        mm = await s.get(Match, uuid.UUID(m["id"]))
        assert mm is not None and mm.winner_team == "A" and mm.confirm_deadline_at is not None
    r = await sc.send([sc.ev("undo")])
    assert r.status_code == 200, r.text
    st = r.json()["state"]
    assert (st["game_no"], st["score_a"], st["score_b"]) == (2, 20, 19)
    assert r.json()["status"] == "live"
    async with sessionmaker() as s:
        assert await s.get(MatchGame, (uuid.UUID(m["id"]), 2)) is None
        undo = await s.scalar(
            select(ScoreEvent).where(
                ScoreEvent.match_id == uuid.UUID(m["id"]), ScoreEvent.kind == "undo"
            )
        )
        assert undo is not None and undo.reverts_seq == bad
        assert (undo.score_a_after, undo.score_b_after) == (20, 19)
        mm = await s.get(Match, uuid.UUID(m["id"]))
        assert mm is not None and mm.winner_team is None and mm.ended_at is None
        # the log is append-only (BR-06-08)
        try:
            await s.execute(text("DELETE FROM score_events"))
            raise AssertionError("delete should fail")
        except Exception as e:  # noqa: BLE001
            assert "append-only" in str(e)


async def test_offline_batch_and_resend_are_idempotent(client, sessionmaker):
    """AC: 3 points made offline arrive in one batch in seq order; a resend after a timeout
    returns the old ack and stores nothing new."""
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    await sc.rallies("AB")
    batch = [sc.ev("point", "B"), sc.ev("point", "A"), sc.ev("undo")]
    r = await sc.send(batch)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["accepted"] == [3, 4, 5] and j["duplicates"] == [] and j["last_seq"] == 5
    assert (j["state"]["score_a"], j["state"]["score_b"]) == (1, 2)
    r2 = await sc.send(batch[:1])
    assert r2.status_code == 200
    assert r2.json()["accepted"] == [] and r2.json()["duplicates"] == [3]
    detail = (await client.get(f"{API}/matches/{m['id']}", headers=w["p"]["VD"]["h"])).json()
    assert detail["last_seq"] == 5
    assert (detail["state"]["score_a"], detail["state"]["score_b"]) == (1, 2)
    async with sessionmaker() as s:
        n = await s.scalar(select(func.count()).where(ScoreEvent.match_id == uuid.UUID(m["id"])))
    assert n == 5
    evs = (
        await client.get(f"{API}/matches/{m['id']}/events?after_seq=2", headers=w["bcm"]["h"])
    ).json()
    assert [e["seq"] for e in evs] == [3, 4, 5] and evs[-1]["reverts_seq"] == 4


async def test_seq_rules(client, sessionmaker):
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    await sc.rallies("A")
    # gap
    r = await sc.send(
        [{"client_event_id": str(uuid.uuid4()), "seq": 5, "kind": "point", "team": "A"}]
    )
    assert r.status_code == 409 and r.json()["code"] == "SEQ_GAP"
    assert r.json()["details"]["last_seq"] == 1
    # same seq, other client_event_id
    r = await sc.send(
        [{"client_event_id": str(uuid.uuid4()), "seq": 1, "kind": "point", "team": "B"}]
    )
    assert r.status_code == 409 and r.json()["code"] == "SEQ_CONFLICT"
    # state mismatch returns the server snapshot
    r = await sc.send([sc.ev("point", "A", score_a_after=5)])
    assert r.status_code == 422 and r.json()["code"] == "SCORE_STATE_MISMATCH"
    assert r.json()["details"]["state"]["score_a"] == 1
    sc.seq -= 1
    # partly accepted batch → 200 with the rejected list (F06 §7.1 example)
    r = await sc.send(
        [sc.ev("point", "B"), sc.ev("point", "B"), sc.ev("point", "A", score_b_after=9)]
    )
    j = r.json()
    assert r.status_code == 200 and j["accepted"] == [2, 3] and j["last_seq"] == 3
    assert j["rejected"][0]["seq"] == 4 and j["rejected"][0]["code"] == "SCORE_STATE_MISMATCH"
    assert (j["state"]["score_a"], j["state"]["score_b"]) == (1, 2)


async def test_nothing_to_undo_and_finished(client, sessionmaker):
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    r = await sc.send([sc.ev("undo")])
    assert r.status_code == 409 and r.json()["code"] == "NOTHING_TO_UNDO"
    sc.seq -= 1
    await sc.rallies("A" * 42)
    r = await sc.send([sc.ev("point", "B")])
    assert r.status_code == 409 and r.json()["code"] == "MATCH_FINISHED"


async def test_pause_and_resume(client, sessionmaker):
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    r = await sc.send([sc.ev("point", "A"), sc.ev("pause")])
    assert r.json()["status"] == "paused" and r.json()["state"]["paused"]
    r = await sc.send([sc.ev("point", "A")])
    assert r.status_code == 409 and r.json()["code"] == "MATCH_PAUSED"
    sc.seq -= 1
    r = await sc.send([sc.ev("resume"), sc.ev("point", "A")])
    assert r.json()["status"] == "live" and r.json()["state"]["score_a"] == 2


async def test_scorer_lock_second_device_of_bcm(client, sessionmaker):
    """AC: the lock is on Tuấn Kiệt's device → another device (the BCM's) gets SCORER_CONFLICT."""
    w = await world(client, sessionmaker)
    await give_device(sessionmaker, w["p"]["TK"])
    m, sc = await live_match(client, w, scorer="TK")
    assert m["scorer_locked"] is True
    await sc.rallies("A")
    r = await sc.send([sc.ev("point", "A")], h=w["bcm"]["h"])
    assert r.status_code == 409 and r.json()["code"] == "SCORER_CONFLICT"
    # TK's second phone too
    other = await second_device(sessionmaker, w["p"]["TK"])
    r = await sc.send([sc.ev("point", "A")], h=other)
    assert r.status_code == 409 and r.json()["code"] == "SCORER_CONFLICT"
    # a plain member is not a scorer at all
    r = await sc.send([sc.ev("point", "A")], h=w["p"]["MQ"]["h"])
    assert r.status_code == 403 and r.json()["code"] == "NOT_SCORER"


async def test_scorer_transfer_moves_the_lock(client, sessionmaker):
    """A7: POST /scorer moves the lock; the old device is refused on its next batch."""
    w = await world(client, sessionmaker)
    await give_device(sessionmaker, w["p"]["TK"])
    m, sc = await live_match(client, w, scorer="TK")
    await sc.rallies("AB")
    new_phone = await second_device(sessionmaker, w["p"]["TK"])
    r = await client.post(f"{API}/matches/{m['id']}/scorer", headers=new_phone, json={})
    assert r.status_code == 200, r.text
    r = await sc.send([sc.ev("point", "A")])
    assert r.status_code == 409 and r.json()["code"] == "SCORER_CONFLICT"
    sc.seq -= 1
    r = await sc.send([sc.ev("point", "A")], h=new_phone)
    assert r.status_code == 200 and r.json()["last_seq"] == 3
    # the BCM takes over
    r = await client.post(f"{API}/matches/{m['id']}/scorer", headers=w["bcm"]["h"], json={})
    assert r.json()["scorer_id"] == w["bcm"]["id"]
    r = await sc.send([sc.ev("point", "B")], h=new_phone)
    assert r.status_code == 403 and r.json()["code"] == "NOT_SCORER"
    sc.seq -= 1
    r = await sc.send([sc.ev("point", "B")], h=w["bcm"]["h"])
    assert r.status_code == 200
    # members cannot move the lock
    r = await client.post(f"{API}/matches/{m['id']}/scorer", headers=w["p"]["HN"]["h"], json={})
    assert r.status_code == 403


async def test_two_concurrent_batches_for_the_same_seq(client, sessionmaker):
    """The match row lock serialises batches: one wins seq 2, the other gets SEQ_CONFLICT;
    UNIQUE (match_id, seq) is the last line of defence."""
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    await sc.rallies("A")
    a = {"client_event_id": str(uuid.uuid4()), "seq": 2, "kind": "point", "team": "A"}
    b = {"client_event_id": str(uuid.uuid4()), "seq": 2, "kind": "point", "team": "B"}
    r1, r2 = await asyncio.gather(sc.send([a]), sc.send([b]))
    codes = sorted([r1.status_code, r2.status_code])
    assert codes == [200, 409]
    loser = r1 if r1.status_code == 409 else r2
    assert loser.json()["code"] == "SEQ_CONFLICT"
    async with sessionmaker() as s:
        n = await s.scalar(
            select(func.count()).where(
                ScoreEvent.match_id == uuid.UUID(m["id"]), ScoreEvent.seq == 2
            )
        )
    assert n == 1
    # the same batch sent twice at once: one stores it, the other is a duplicate ack
    c = [{"client_event_id": str(uuid.uuid4()), "seq": 3, "kind": "point", "team": "B"}]
    r1, r2 = await asyncio.gather(sc.send(c), sc.send(c))
    got = sorted([tuple(r1.json()["accepted"]), tuple(r2.json()["accepted"])])
    assert got == [(), (3,)]


async def test_early_cancel_by_scorer_frees_the_court(client, sessionmaker):
    """A5: "Hủy trận (không tính Elo)" → void, the court is free again."""
    w = await world(client, sessionmaker)
    m, sc = await live_match(client, w)
    await sc.rallies("AAB")
    r = await client.post(
        f"{API}/matches/{m['id']}/void", headers=w["bcm"]["h"], json={"reason": "Mưa dột sân"}
    )
    assert r.status_code == 200, r.text
    assert r.json()["status"] == "void" and r.json()["end_reason"] == "cancelled"
    r = await sc.send([sc.ev("point", "A")])
    assert r.status_code == 409 and r.json()["code"] == "MATCH_FINISHED"
    # players and court are free again
    r = await create_match(client, w)
    assert r.status_code == 201, r.text


async def test_events_before_start(client, sessionmaker):
    w = await world(client, sessionmaker)
    m = (await create_match(client, w)).json()
    sc = Scorer(client, w["bcm"]["h"], m["id"])
    r = await sc.send([sc.ev("point", "A")])
    assert r.status_code == 409 and r.json()["code"] == "MATCH_NOT_STARTED"
