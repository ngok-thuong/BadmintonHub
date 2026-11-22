"""Shared helpers for the clubs / roles API tests (no tests here)."""

import uuid

from sqlalchemy import select

from app.models import ClubMember

API = "/api/v1"
SCHED = [{"weekday": 2, "start_time": "19:30"}, {"weekday": 4, "start_time": "19:30"}]


async def create_club(client, h, **kw) -> dict:
    body = {"name": "CLB Smashers Q7", "join_mode": "approval", "schedules": SCHED, **kw}
    r = await client.post(f"{API}/clubs", headers=h, json=body)
    assert r.status_code == 201, r.text
    return r.json()


async def step_up(client, sms, h, purpose: str) -> str:
    r = await client.post(f"{API}/me/step-up", headers=h, json={"purpose": purpose})
    assert r.status_code == 201, r.text
    c = await client.post(
        f"{API}/me/step-up/{r.json()['challenge_id']}:complete",
        headers=h,
        json={"otp": sms.last_code},
    )
    assert c.status_code == 200, c.text
    return c.json()["step_up_token"]


async def member_id(sessionmaker, club_id, user_id) -> uuid.UUID:
    async with sessionmaker() as s:
        mid = await s.scalar(
            select(ClubMember.id).where(
                ClubMember.club_id == uuid.UUID(str(club_id)),
                ClubMember.user_id == uuid.UUID(str(user_id)),
            )
        )
        assert mid is not None
        return mid


async def set_standing(sessionmaker, club_id, user_id, standing: str) -> None:
    async with sessionmaker() as s:
        m = await s.scalar(
            select(ClubMember).where(
                ClubMember.club_id == uuid.UUID(str(club_id)),
                ClubMember.user_id == uuid.UUID(str(user_id)),
            )
        )
        assert m is not None
        m.standing = standing
        await s.commit()
