"""Who may subscribe to which realtime channel (API-CONVENTIONS §6 table)."""

import re
import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import (
    ClubMember,
    Match,
    MatchParticipant,
    Session,
    SessionRegistration,
    Venue,
)

_RE = re.compile(
    r"^(?:(?P<kind>user|session|match):(?P<id>[0-9a-fA-F-]{36})|club:(?P<club>[0-9a-fA-F-]{36}):fund"
    r"|venue:(?P<venue>[0-9a-fA-F-]{36}):availability:(?P<day>\d{4}-\d{2}-\d{2}))$"
)


async def _active_member(db: AsyncSession, club_id: uuid.UUID, user_id: uuid.UUID) -> bool:
    return (
        await db.scalar(
            select(ClubMember.id).where(
                ClubMember.club_id == club_id,
                ClubMember.user_id == user_id,
                ClubMember.status == "active",
            )
        )
    ) is not None


async def can_subscribe(db: AsyncSession, user_id: uuid.UUID, channel: str) -> bool:
    m = _RE.match(channel)
    if m is None:
        return False
    if m["venue"]:  # F07 §7.2: free / booked grid, no personal data - any signed-in user
        try:
            return await db.get(Venue, uuid.UUID(m["venue"])) is not None
        except ValueError:
            return False
    try:
        if m["club"]:  # club:{id}:fund - members see the balance (fund.view: every role)
            return await _active_member(db, uuid.UUID(m["club"]), user_id)
        target = uuid.UUID(m["id"])
    except ValueError:
        return False
    if m["kind"] == "user":
        return target == user_id
    if m["kind"] == "session":
        s = await db.get(Session, target)
        if s is None:
            return False
        if s.club_id is not None and await _active_member(db, s.club_id, user_id):
            return True
        return (
            await db.scalar(
                select(SessionRegistration.id).where(
                    SessionRegistration.session_id == target, SessionRegistration.user_id == user_id
                )
            )
        ) is not None
    match = await db.get(Match, target)
    if match is None:
        return False
    if await _active_member(db, match.club_id, user_id):
        return True
    return (
        await db.scalar(
            select(MatchParticipant.user_id).where(
                MatchParticipant.match_id == target, MatchParticipant.user_id == user_id
            )
        )
    ) is not None
