"""F09 test helpers: a CANON-ish club (Smashers Q7), uploads through the signed blob URLs,
posts and a confirmed match."""

import uuid
from typing import Any

from app.core.db import utcnow
from app.models import Match, MatchGame, MatchParticipant
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import fast_user

API = "/api/v1"
JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00" + b"\x00" * 200
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 200
MP4 = b"\x00\x00\x00\x18ftypmp42" + b"\x00" * 300


async def feed_club(sm) -> dict[str, Any]:
    """Minh Hoàng (Chủ nhiệm), Tuấn Kiệt (Ban chuyên môn), Bích Phương, Văn Đức, Hải Nam
    (Thành viên); Phúc An is not a member."""
    w: dict[str, Any] = {}
    w["cn"] = await fast_user(sm, "Minh Hoàng", 1500)
    w["club"] = str(await make_club(sm, w["cn"]["id"]))
    for key, name, role in (
        ("tk", "Tuấn Kiệt", "pro_committee"),
        ("bp", "Bích Phương", "member"),
        ("vd", "Văn Đức", "member"),
        ("hn", "Hải Nam", "member"),
    ):
        w[key] = await fast_user(sm, name, 1400)
        await add_to_club(sm, w["club"], w[key]["id"], role=role)
    w["pa"] = await fast_user(sm, "Phúc An", 1300)
    return w


async def upload(
    client,
    h: dict[str, str],
    club_id: str | None,
    data: bytes = JPEG,
    *,
    mime: str = "image/jpeg",
    kind: str = "image",
    duration_ms: int | None = None,
    purpose: str = "post",
    complete: bool = True,
) -> dict[str, Any]:
    body: dict[str, Any] = {"kind": kind, "mime": mime, "size_bytes": len(data)}
    if duration_ms is not None:
        body["duration_ms"] = duration_ms
    if purpose != "post":
        body["purpose"] = purpose
    if club_id is not None:
        body["club_id"] = club_id
    r = await client.post(f"{API}/media/uploads", headers=h, json=body)
    assert r.status_code == 201, r.text
    j = r.json()
    up = j["upload"]
    if up["url"]:
        assert (await client.put(up["url"], content=data)).status_code == 200
    else:
        size = up["part_size"]
        for p in up["parts"]:
            n = p["part_number"]
            chunk = data[(n - 1) * size : n * size]
            assert (await client.put(p["url"], content=chunk)).status_code == 200
    if not complete:
        return j
    r = await client.post(f"{API}/media/uploads/{j['media']['id']}/complete", headers=h)
    assert r.status_code == 200, r.text
    return r.json()


async def post(client, h: dict[str, str], club_id: str, **body: Any):
    body.setdefault("body", "Tối nay ai ra sân không?")
    return await client.post(
        f"{API}/clubs/{club_id}/posts",
        headers={**h, "Idempotency-Key": str(uuid.uuid4())},
        json=body,
    )


async def ok_post(client, h: dict[str, str], club_id: str, **body: Any) -> dict[str, Any]:
    r = await post(client, h, club_id, **body)
    assert r.status_code == 201, r.text
    return r.json()


async def feed(client, h: dict[str, str], club_id: str, **params: Any):
    return await client.get(f"{API}/clubs/{club_id}/feed", headers=h, params=params)


async def confirmed_match(
    sm, club_id: str, a: list[dict[str, Any]], b: list[dict[str, Any]], status: str = "confirmed"
) -> str:
    """Kiệt & Quân 2–1 Đức & Hải Nam style result, inserted directly."""
    async with sm() as s:
        creator = uuid.UUID(a[0]["id"])
        m = Match(
            club_id=uuid.UUID(club_id),
            event_type="MD",
            scorer_id=creator,
            created_by=creator,
            status=status,
            winner_team="A",
            started_at=utcnow(),
            ended_at=utcnow(),
            confirmed_at=utcnow() if status == "confirmed" else None,
        )
        s.add(m)
        await s.flush()
        for team, users in (("A", a), ("B", b)):
            for i, u in enumerate(users, start=1):
                s.add(
                    MatchParticipant(
                        match_id=m.id,
                        user_id=uuid.UUID(u["id"]),
                        team=team,
                        position=i,
                        rating_before=1400,
                        rating_after=1418 if team == "A" else 1382,
                        delta=18 if team == "A" else -18,
                    )
                )
        for no, (sa, sb) in enumerate(((21, 18), (19, 21), (21, 15)), start=1):
            s.add(
                MatchGame(
                    match_id=m.id,
                    game_no=no,
                    score_a=sa,
                    score_b=sb,
                    winner_team="A" if sa > sb else "B",
                )
            )
        await s.commit()
        return str(m.id)
