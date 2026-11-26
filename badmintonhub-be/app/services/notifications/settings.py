"""Quiet hours (F11 BR-11-06) live in ``user_settings.notify.quiet_hours``; the reminder lead
time (F02 BR-02-19) in ``user_settings.notify.remind_before_min``."""

import uuid
from datetime import UTC, datetime, time, timedelta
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


REMIND_EVENING = time(21, 0)  # BR-11-07


def _tz(tz_name: str | None) -> ZoneInfo:
    try:
        return ZoneInfo(tz_name or DEFAULT_TZ)
    except (ZoneInfoNotFoundError, ValueError):
        return ZoneInfo(DEFAULT_TZ)


def remind_before_min(notify: dict[str, Any] | None) -> int:
    """F02 BR-02-19: 30 / 60 / 120 / 240, default 120 (anything else falls back to 120)."""
    v = (notify or {}).get("remind_before_min", DEFAULT_NOTIFY["remind_before_min"])
    return v if v in (30, 60, 120, 240) else int(DEFAULT_NOTIFY["remind_before_min"])


def reminder_due_at(
    start_at: datetime, notify: dict[str, Any] | None, tz_name: str | None
) -> datetime:
    """When ``session_reminder`` is due: ``start_at - remind_before_min`` (F02 BR-02-19), or
    21:00 the evening before when that instant falls in the user's quiet hours (BR-11-07,
    e.g. 06:00 with 2 h = 04:00 -> 21:00 the day before). If 21:00 is itself quiet (a custom
    window), the plain instant is kept: a reminder is high priority and goes out anyway."""
    due = start_at - timedelta(minutes=remind_before_min(notify))
    q = quiet_from(notify)
    if not in_quiet_hours(q, tz_name, due):
        return due
    local = due.astimezone(_tz(tz_name))
    eve = datetime.combine(local.date(), REMIND_EVENING, tzinfo=local.tzinfo)
    if eve > local:
        eve -= timedelta(days=1)
    return due if in_quiet_hours(q, tz_name, eve) else eve.astimezone(UTC)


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
