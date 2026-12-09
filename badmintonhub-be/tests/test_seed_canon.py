"""CANON demo seed (``app/scripts/seed_canon.py``, DATABASE.md §6) and realtime channel access on
that data (API-CONVENTIONS §6).

The seed is anchored one day ahead so "tối nay" is still in the future whatever time the suite
runs (registration for tonight closes at 18:30 VN)."""

import asyncio
import uuid
from datetime import date, timedelta

import pytest
from sqlalchemy import func, select

from app.core.db import utcnow
from app.models import (
    Club,
    ClubMember,
    Invite,
    JournalEntry,
    Notification,
    OutboxEvent,
    SessionRegistration,
    User,
)
from app.scripts.seed_canon import DEFAULT_PASSWORD, SeedReport, email_of, seed
from app.services.realtime_access import can_subscribe
from app.services.sessions.rules import VN_TZ
from tests.fund_helpers import check_invariants
from tests.test_realtime import _auth, ws_client  # noqa: F401  (fixture)

CANON_CLUB_SIZES = {
    "clb-smashers-q7": 24,
    "cau-long-sang-phu-my-hung": 12,
    "hoi-cau-long-it-sg": 18,
    "clb-rach-mieu-weekend": 36,
    "smash-dem-binh-thanh": 15,
    "badminton-thu-duc-club": 42,
    "cau-long-nu-q3": 20,
    "keo-trua-van-phong-q1": 28,
}


def anchor() -> date:
    return utcnow().astimezone(VN_TZ).date() + timedelta(days=1)


async def run_seed(sessionmaker, **kw) -> SeedReport:
    async with sessionmaker() as s:
        rep = await seed(s, today=anchor(), **kw)
        await s.commit()
        return rep


async def login(client, name: str) -> dict:
    r = await client.post(
        "/api/v1/auth/password/login",
        json={"email": email_of(name), "password": DEFAULT_PASSWORD},
    )
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


async def counts(sessionmaker) -> tuple[int, ...]:
    async with sessionmaker() as s:
        return tuple(
            [
                int(await s.scalar(select(func.count()).select_from(t)) or 0)
                for t in (User, Club, ClubMember, JournalEntry, Notification, Invite)
            ]
        )


@pytest.fixture
async def seeded(sessionmaker) -> SeedReport:
    return await run_seed(sessionmaker)


async def test_seed_matches_canon(client, sessionmaker, seeded):
    ids = seeded.ids
    assert seeded.users_created == 58
    assert sorted(seeded.clubs_created) == sorted(CANON_CLUB_SIZES)
    async with sessionmaker() as s:
        sizes = dict(
            (
                await s.execute(
                    select(Club.slug, func.count(ClubMember.id))
                    .join(ClubMember, ClubMember.club_id == Club.id)
                    .where(ClubMember.status == "active")
                    .group_by(Club.slug)
                )
            ).all()
        )
        # outbox events from the service calls must not reach the relay
        assert (
            await s.scalar(
                select(func.count())
                .select_from(OutboxEvent)
                .where(OutboxEvent.published_at.is_(None))
            )
            == 0
        )
    assert sizes == CANON_CLUB_SIZES
    await check_invariants(sessionmaker, ids["smashers_q7_fund_id"])

    tk = await login(client, "Tuấn Kiệt")
    club, fund = ids["smashers_q7_club_id"], ids["smashers_q7_fund_id"]

    # J4 / wallet: 3.450.000 = 2.780.000 available + 670.000 held for tonight
    r = await client.get(f"/api/v1/clubs/{club}/fund", headers=tk)
    assert r.status_code == 200, r.text
    f = r.json()
    assert (f["balance"], f["held"], f["available"]) == (3_450_000, 670_000, 2_780_000)
    assert f["bank"]["account_masked"] == "•••• 8012" and f["transfer_prefix"] == "SMQ7"
    assert f["webhook_enabled"] is True
    assert f["me"]["debt"] == 150_000  # this month's dues, due on the 25th

    mine = (await client.get("/api/v1/me/clubs", headers=tk)).json()
    assert (mine["total"], mine["managed"], mine["joined"]) == (3, 2, 1)
    assert mine["primary_club_id"] == club

    # J1 / J10: tonight 7/8, 670.000 of costs, 65.000 per head when 8 check in; TK has slot #4
    s = (await client.get(f"/api/v1/sessions/{ids['tonight_session_id']}", headers=tk)).json()
    assert (s["registered_count"], s["slots_left"], s["capacity"]) == (7, 1, 8)
    assert (s["expenses_total"], s["est_fee_per_head"], s["fund_subsidy"]) == (
        670_000,
        65_000,
        150_000,
    )
    assert (s["elo_min"], s["elo_max"], s["status"]) == (1250, 1650, "open")
    assert s["my_registration"]["slot_no"] == 4
    assert [c["name"] for c in s["courts"]] == ["Sân 3", "Sân 4"]

    # J5: #EXP-1042 (1 approver) and #EXP-1043 (2 approvers) pending
    r = await client.get(
        f"/api/v1/funds/{fund}/expense-requests", params={"status": "pending"}, headers=tk
    )
    pending = {e["code"]: e for e in r.json()["items"]}
    assert set(pending) == {"EXP-1042", "EXP-1043"}
    assert pending["EXP-1042"]["amount"] == 1_240_000
    assert pending["EXP-1042"]["required_approvals"] == 1
    assert (pending["EXP-1043"]["amount"], pending["EXP-1043"]["required_approvals"]) == (
        2_400_000,
        2,
    )

    # Lê Quốc Anh owes 350.000 (2 months dues + 1 session) and is restricted
    qa = (
        await client.get(f"/api/v1/clubs/{club}/fund", headers=await login(client, "Lê Quốc Anh"))
    ).json()
    assert qa["me"] == {"debt": 350_000, "credit": 0, "standing": "restricted", "open_charges": 3}

    # notifications: CANON "hôm nay" unread, older ones read
    unread = (await client.get("/api/v1/me/notifications/unread-count", headers=tk)).json()
    assert unread == {"total": 5, "session_match": 2, "fund": 1, "club": 2}
    items = (await client.get("/api/v1/me/notifications", headers=tk)).json()["items"]
    types = {n["type"] for n in items}
    assert {
        "session_last_slot",
        "expense_approved",
        "join_request",
        "registration_via_invite",
    } <= types
    join = next(n for n in items if n["type"] == "join_request")
    assert join["body"] == "Lê Mai Trang xin vào CLB Smashers Q7"
    assert [a["id"] for a in join["data"]["actions"]] == ["reject", "approve"]
    elo = next(n for n in items if n["type"] == "match_rating_updated")
    assert elo["title"] == "+18 Elo" and elo["read_at"] is not None
    ln_unread = (
        await client.get(
            "/api/v1/me/notifications/unread-count", headers=await login(client, "Lan Ngọc")
        )
    ).json()
    assert ln_unread["fund"] == 2  # EXP-1042 + EXP-1043 waiting for the treasurer

    # yesterday's ranked match: A (TK + MQ) beat B 2–1, +18 / −18, already on the leaderboard
    m = (await client.get(f"/api/v1/matches/{ids['yesterday_match_id']}", headers=tk)).json()
    assert (m["status"], m["winner_team"]) == ("confirmed", "A")
    lb = (await client.get(f"/api/v1/clubs/{club}/leaderboard", headers=tk)).json()["items"]
    row = next(i for i in lb if i["display_name"] == "Kiệt Smash")
    assert (row["rating"], row["tier_name"], row["delta"], row["wins"]) == (1420, "Vàng II", 18, 1)

    # J0: the club code works for a brand-new player
    prev = (await client.get("/api/v1/invites/Q7SMSH")).json()
    assert prev["club"]["member_count"] == 24 and prev["club"]["requires_approval"] is True


async def test_seed_is_idempotent(sessionmaker, seeded):
    before = await counts(sessionmaker)
    again = await run_seed(sessionmaker)
    assert again.users_created == 0 and again.clubs_created == []
    assert again.notifications_created == 0
    assert sorted(again.clubs_skipped) == sorted(CANON_CLUB_SIZES)
    assert again.ids == seeded.ids  # still reported on a re-run
    assert await counts(sessionmaker) == before
    await check_invariants(sessionmaker, seeded.ids["smashers_q7_fund_id"])


async def test_check_in_flag_and_guest_joins_with_session_code(client, sessionmaker):
    rep = await run_seed(sessionmaker, check_in=True)
    sid = uuid.UUID(rep.ids["tonight_session_id"])
    async with sessionmaker() as s:
        n = await s.scalar(
            select(func.count())
            .select_from(SessionRegistration)
            .where(
                SessionRegistration.session_id == sid, SessionRegistration.status == "checked_in"
            )
        )
    assert n == 7
    # J10: guest Gia Bảo (Elo 1.290, inside 1.250–1.650) takes the last slot with 8QXK2M
    gb = await login(client, "Gia Bảo")
    r = await client.post(
        "/api/v1/invites/8QXK2M/accept", headers={**gb, "Idempotency-Key": str(uuid.uuid4())}
    )
    assert r.status_code == 200, r.text
    assert r.json()["result"] == "registered" and r.json()["registration"]["slot_no"] == 8
    s = (await client.get(f"/api/v1/sessions/{sid}", headers=gb)).json()
    assert s["slots_left"] == 0


# ------------------------------------------------------------------ realtime access
async def test_channel_access_matrix_on_canon_data(sessionmaker, seeded):
    ids = seeded.ids
    async with sessionmaker() as s:
        uid = {
            n: await s.scalar(select(User.id).where(User.email == email_of(n)))
            for n in ("Tuấn Kiệt", "Hải Nam", "Gia Bảo", "Phúc An", "Đức Thịnh")
        }
    tk, hn, gb, pa, dt = (uid[n] for n in uid)
    fund = f"club:{ids['smashers_q7_club_id']}:fund"
    tonight = f"session:{ids['tonight_session_id']}"
    match = f"match:{ids['yesterday_match_id']}"
    cases = [
        (tk, f"user:{tk}", True),
        (tk, f"user:{hn}", False),  # someone else's private channel
        (tk, fund, True),
        (tk, tonight, True),
        (tk, match, True),
        (hn, match, True),  # participant and member
        (gb, fund, False),  # not a member: never sees the club balance
        (gb, tonight, False),  # guest without a registration
        (pa, match, False),
        (dt, fund, False),  # chairman of another club
        (tk, f"session:{uuid.uuid4()}", False),
        (tk, f"club:{ids['smashers_q7_club_id']}:members", False),  # unknown channel kind
        (tk, "club:not-a-uuid:fund", False),
    ]
    async with sessionmaker() as s:
        got = [(who, ch, await can_subscribe(s, who, ch)) for who, ch, _ in cases]
    assert [g[2] for g in got] == [c[2] for c in cases], [
        (ch, want) for (_, ch, want), (_, _, have) in zip(cases, got, strict=True) if want != have
    ]


async def test_guest_gains_session_channel_after_registering(client, sessionmaker, seeded):
    async with sessionmaker() as s:
        gb = await s.scalar(select(User.id).where(User.email == email_of("Gia Bảo")))
    ch = f"session:{seeded.ids['tonight_session_id']}"
    async with sessionmaker() as s:
        assert not await can_subscribe(s, gb, ch)
    h = {**await login(client, "Gia Bảo"), "Idempotency-Key": str(uuid.uuid4())}
    r = await client.post("/api/v1/invites/8QXK2M/accept", headers=h)
    assert r.status_code == 200, r.text
    async with sessionmaker() as s:
        assert await can_subscribe(s, gb, ch)
        # still no access to the club fund: a session guest is not a member
        assert not await can_subscribe(s, gb, f"club:{seeded.ids['smashers_q7_club_id']}:fund")


async def test_ws_subscriptions_on_canon_data(client, sessionmaker, seeded, ws_client):  # noqa: F811
    ids = seeded.ids
    tok = {}
    for n in ("Tuấn Kiệt", "Gia Bảo"):
        r = await client.post(
            "/api/v1/auth/password/login", json={"email": email_of(n), "password": DEFAULT_PASSWORD}
        )
        tok[n] = r.json()["access_token"]
    allowed = [
        f"club:{ids['smashers_q7_club_id']}:fund",
        f"session:{ids['tonight_session_id']}",
        f"match:{ids['yesterday_match_id']}",
    ]

    def run(token: str) -> list[dict]:
        out = []
        with ws_client.websocket_connect("/api/v1/ws") as ws:
            assert _auth(ws, token)["type"] == "auth_ok"
            first = ws.receive_json()
            assert first["event"] == "unread_count"
            out.append(first)
            for ch in allowed:
                ws.send_json({"type": "sub", "channel": ch})
                out.append(ws.receive_json())
        return out

    tk_frames = await asyncio.to_thread(run, tok["Tuấn Kiệt"])
    assert tk_frames[0]["data"]["total"] == 5  # unread badge comes with the connection
    assert [f["type"] for f in tk_frames[1:]] == ["subscribed"] * 3
    gb_frames = await asyncio.to_thread(run, tok["Gia Bảo"])
    assert gb_frames[0]["data"]["total"] == 0
    assert gb_frames[1:] == [{"type": "error", "code": "FORBIDDEN", "channel": c} for c in allowed]


async def test_j4_topup_paid_by_signed_demo_bank_notice(client, sessionmaker, seeded):
    """J4 on the seeded fund: TK creates a VietQR intent, the demo bank notice pays it."""
    from app.scripts.demo_bank_webhook import build

    tk = await login(client, "Tuấn Kiệt")
    fund, club = seeded.ids["smashers_q7_fund_id"], seeded.ids["smashers_q7_club_id"]
    r = await client.post(
        f"/api/v1/funds/{fund}/payment-intents",
        json={"amount": 150_000},
        headers={**tk, "Idempotency-Key": str(uuid.uuid4())},
    )
    assert r.status_code == 201, r.text
    intent = r.json()
    assert intent["transfer"]["content"].startswith("SMQ7 ")
    raw, headers = build(intent["transfer"]["content"], 150_000)
    w = await client.post("/api/v1/webhooks/bank/demo", content=raw, headers=headers)
    assert w.status_code == 200 and w.json()["accepted"] is True, w.text
    got = (await client.get(f"/api/v1/payment-intents/{intent['id']}", headers=tk)).json()
    assert got["status"] == "paid"
    f = (await client.get(f"/api/v1/clubs/{club}/fund", headers=tk)).json()
    assert (f["balance"], f["available"], f["me"]["debt"]) == (3_600_000, 2_930_000, 0)
    # a tampered body is refused
    bad, hdr = build(intent["transfer"]["content"], 150_000, secret="wrong")
    assert (
        await client.post("/api/v1/webhooks/bank/demo", content=bad, headers=hdr)
    ).status_code == 401
    await check_invariants(sessionmaker, fund)


async def test_seed_feed_matches_canon(client, sessionmaker, seeded):
    """F09 §6: pinned notice first; Bích Phương's smash video with 24 cảm xúc
    (12 · 7 · 4 · 1) and 6 bình luận, tagged Tuấn Kiệt, on the confirmed match."""
    h = await login(client, "Tuấn Kiệt")
    club = seeded.ids["smashers_q7_club_id"]
    r = await client.get(f"/api/v1/clubs/{club}/feed", headers=h)
    assert r.status_code == 200, r.text
    items = r.json()["items"]
    assert [p["type"] for p in items] == ["announcement", "moment", "find_partner", "qa"]
    assert items[0]["pinned"] and items[0]["author"]["display_name"] == "Minh Hoàng"
    smash = items[1]
    assert smash["reaction_count"] == 24 and smash["comment_count"] == 6
    assert smash["reactions"] == {"like": 12, "fire": 7, "shuttle": 4, "haha": 1}
    assert smash["media"][0]["kind"] == "video" and smash["media"][0]["duration_ms"] == 9000
    assert smash["media"][0]["thumbnail_url"] and smash["match"]["score"] == "2–1"
    assert [t["display_name"] for t in smash["tagged"]] == ["Kiệt Smash"]
    assert items[2]["session"] is not None
    r = await client.get(f"/api/v1/posts/{smash['id']}/comments", headers=h)
    assert r.json()["total"] == 6 and len(r.json()["items"]) == 3
    assert (await client.get(smash["media"][0]["thumbnail_url"])).status_code == 200
