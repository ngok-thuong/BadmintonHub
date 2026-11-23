"""Shared helpers for the F06 (matches / Elo) API tests. No tests here.

CANON line-up of tonight (F06 UC-06-01 / UC-06-06): Tuấn Kiệt 1.420, Minh Quân 1.372,
Văn Đức 1.338, Hải Nam 1.548 (men), Minh Hoàng 1.612 (man), Bích Phương 1.486 (woman).
"""

import secrets
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import select, update

from app.core import security
from app.core.db import utcnow
from app.models import (
    AuthSession,
    Device,
    PlayerProfile,
    PlayerRating,
    SessionRegistration,
)
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import fast_user, new_session, seed_venues, set_session

API = "/api/v1"

CANON = {
    "TK": ("Tuấn Kiệt", 1420, "male"),
    "MQ": ("Minh Quân", 1372, "male"),
    "VD": ("Văn Đức", 1338, "male"),
    "HN": ("Hải Nam", 1548, "male"),
    "MH": ("Minh Hoàng", 1612, "male"),
    "BP": ("Bích Phương", 1486, "female"),
    "LA": ("Lan Anh", 1250, "female"),
}


async def set_rating(
    sm, user_id, rating: int, *, provisional_left: int = 0, games: int = 0, wins: int = 0
) -> None:
    async with sm() as s:
        await s.execute(
            update(PlayerRating)
            .where(PlayerRating.user_id == uuid.UUID(str(user_id)))
            .values(
                rating=rating,
                peak_rating=rating,
                provisional_left=provisional_left,
                games_played=games,
                wins=wins,
            )
        )
        await s.commit()


async def rating_of(sm, user_id) -> PlayerRating:
    async with sm() as s:
        pr = await s.scalar(
            select(PlayerRating).where(PlayerRating.user_id == uuid.UUID(str(user_id)))
        )
        assert pr is not None
        return pr


async def player(
    sm, club_id, name: str, rating: int, gender: str | None, *, role: str = "member", **kw: Any
) -> dict[str, Any]:
    u = await fast_user(sm, name)
    await add_to_club(sm, club_id, u["id"], role=role)
    async with sm() as s:
        p = await s.get(PlayerProfile, uuid.UUID(u["id"]))
        assert p is not None
        p.gender = gender
        p.display_name = name[:20]  # CANON names are shown in full
        await s.commit()
    await set_rating(sm, u["id"], rating, **kw)
    return u


async def give_device(sm, user: dict[str, Any]) -> uuid.UUID:
    """Links the user's (only) login session to a new device."""
    async with sm() as s:
        d = Device(user_id=uuid.UUID(user["id"]), installation_id=uuid.uuid4(), platform="android")
        s.add(d)
        await s.flush()
        a = await s.scalar(
            select(AuthSession)
            .where(AuthSession.user_id == uuid.UUID(user["id"]))
            .order_by(AuthSession.created_at)
            .limit(1)
        )
        assert a is not None
        a.device_id = d.id
        await s.commit()
        return d.id


async def second_device(sm, user: dict[str, Any]) -> dict[str, str]:
    """Another login of the same user on another device; returns its auth header."""
    async with sm() as s:
        d = Device(user_id=uuid.UUID(user["id"]), installation_id=uuid.uuid4(), platform="ios")
        s.add(d)
        await s.flush()
        a = AuthSession(
            user_id=uuid.UUID(user["id"]),
            refresh_token_hash=secrets.token_hex(32),
            expires_at=utcnow() + timedelta(days=1),
            device_id=d.id,
        )
        s.add(a)
        await s.commit()
        token, _ = security.create_access_token(uuid.UUID(user["id"]), a.id)
    return {"Authorization": f"Bearer {token}"}


async def check_in(sm, session_id, users: list[dict[str, Any]]) -> None:
    async with sm() as s:
        sid = uuid.UUID(str(session_id))
        n = len(
            (
                await s.scalars(
                    select(SessionRegistration.id).where(SessionRegistration.session_id == sid)
                )
            ).all()
        )
        for i, u in enumerate(users, start=n + 1):
            s.add(
                SessionRegistration(
                    session_id=sid,
                    user_id=uuid.UUID(u["id"]),
                    status="checked_in",
                    slot_no=i,
                    checked_in_at=utcnow(),
                    check_in_method="manual",
                )
            )
        await s.commit()


async def world(client, sm, *, players=("TK", "MQ", "VD", "HN"), ongoing=True, capacity=12):
    """Club + chairman (CN) + BCM + CANON players checked in to an ongoing session."""
    await seed_venues(sm)
    cn = await fast_user(sm, "Chủ Nhiệm")
    club_id = await make_club(sm, cn["id"])
    bcm = await fast_user(sm, "Ban Chuyên Môn")
    await add_to_club(sm, club_id, bcm["id"], role="pro_committee")
    p = {}
    for k in players:
        name, rating, gender = CANON[k]
        p[k] = await player(sm, club_id, name, rating, gender)
    sess = await new_session(client, sm, cn["h"], club_id, capacity=capacity)
    if ongoing:
        now = utcnow()
        await set_session(
            sm,
            sess["id"],
            start_at=now - timedelta(minutes=10),
            end_at=now + timedelta(hours=2),
            registration_closes_at=now - timedelta(hours=1),
            status="ongoing",
        )
    await check_in(sm, sess["id"], list(p.values()))
    return {"club_id": str(club_id), "cn": cn, "bcm": bcm, "p": p, "session": sess}


def ids(*users: dict[str, Any]) -> list[str]:
    return [u["id"] for u in users]


async def create_match(client, w, h=None, *, a=("TK", "MQ"), b=("VD", "HN"), **over):
    body: dict[str, Any] = {
        "event_type": "MD",
        "team_a": [w["p"][k]["id"] for k in a],
        "team_b": [w["p"][k]["id"] for k in b],
        "court_label": "Sân 3",
        "is_ranked": True,
    }
    body.update(over)
    return await client.post(
        f"{API}/sessions/{w['session']['id']}/matches", headers=h or w["bcm"]["h"], json=body
    )


class Scorer:
    """Builds client events with consecutive ``seq`` and posts them."""

    def __init__(self, client, h: dict[str, str], match_id: str, seq: int = 0) -> None:
        self.client, self.h, self.match_id, self.seq = client, h, match_id, seq

    def ev(self, kind: str, team: str | None = None, **kw: Any) -> dict[str, Any]:
        self.seq += 1
        e = {"client_event_id": str(uuid.uuid4()), "seq": self.seq, "kind": kind, **kw}
        if team:
            e["team"] = team
        return e

    async def send(self, events: list[dict[str, Any]], h: dict[str, str] | None = None):
        return await self.client.post(
            f"{API}/matches/{self.match_id}/events", headers=h or self.h, json={"events": events}
        )

    async def rallies(self, seq: str):
        r = None
        evs = [self.ev("point", c) for c in seq]
        for i in range(0, len(evs), 200):
            r = await self.send(evs[i : i + 200])
            assert r.status_code == 200, r.text
        return r


def alternating(a: int, b: int) -> str:
    """Rally string reaching a–b without either side winning on the way."""
    out = []
    x = y = 0
    while x < a or y < b:
        if x < a and (x <= y or y >= b):
            out.append("A")
            x += 1
        else:
            out.append("B")
            y += 1
    return "".join(out)


async def live_match(client, w, *, scorer="bcm", **over) -> tuple[dict[str, Any], Scorer]:
    """Created + started by the BCM (or the given player key as scorer)."""
    who = w["bcm"] if scorer == "bcm" else w["p"][scorer]
    if scorer != "bcm":
        over.setdefault("scorer_id", who["id"])
    r = await create_match(client, w, **over)
    assert r.status_code == 201, r.text
    m = r.json()
    s = await client.post(f"{API}/matches/{m['id']}/start", headers=who["h"])
    assert s.status_code == 200, s.text
    return s.json(), Scorer(client, who["h"], m["id"])


async def finished_2_0(client, w, **over) -> dict[str, Any]:
    """A wins 21–18, 21–17 (CANON sheet "Đội A thắng 2–0")."""
    m, sc = await live_match(client, w, **over)
    await sc.rallies("B" * 18 + "A" * 21)
    r = await sc.rallies("B" * 17 + "A" * 21)
    assert r is not None and r.json()["status"] == "finished", r.text
    return m
