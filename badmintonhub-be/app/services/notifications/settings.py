"""Quiet hours (F11 BR-11-06) live in ``user_settings.notify.quiet_hours``."""

import uuid
from datetime import UTC, datetime, time
from typing import Any
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from sqlalchemy.ext.asyncio import AsyncSession

from app.models.profile import DEFAULT_NOTIFY
from app.schemas.me import QuietHours
from app.services.profile.service import ProfileService

DEFAULT_TZ = "Asia/Ho_Chi_Minh"


def parse_hhmm(v: str) -> time:
    h, m = v.split(":")
    return time(int(h), int(m))


def quiet_from(notify: dict[str, Any] | None) -> QuietHours:
    raw = {**DEFAULT_NOTIFY["quiet_hours"], **((notify or {}).get("quiet_hours") or {})}
    return QuietHours(**raw)


def in_quiet_hours(q: QuietHours, tz_name: str | None, now: datetime | None = None) -> bool:
    """``start`` > ``end`` wraps over midnight; ``start == end`` is an empty window."""
    if not q.enabled:
        return False
    try:
        tz = ZoneInfo(tz_name or DEFAULT_TZ)
    except (ZoneInfoNotFoundError, ValueError):
        tz = ZoneInfo(DEFAULT_TZ)
    t = (now or datetime.now(UTC)).astimezone(tz).time().replace(second=0, microsecond=0)
    start, end = parse_hhmm(q.start), parse_hhmm(q.end)
    if start == end:
        return False
    return start <= t < end if start < end else t >= start or t < end


class QuietHoursService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.profiles = ProfileService(db)

    async def get(self, user_id: uuid.UUID) -> QuietHours:
        s = await self.profiles.settings(user_id)
        return quiet_from(s.notify)

    async def update(self, user_id: uuid.UUID, changes: dict[str, Any]) -> QuietHours:
        s = await self.profiles.update_settings(user_id, {"notify": {"quiet_hours": changes}})
        return quiet_from(s.notify)
