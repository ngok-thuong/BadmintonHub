"""F07 jobs: hold expiry every minute (BR-07-09) and the daily fixed-hold extension
(BR-07-16). Idempotent; ``now`` is injectable for tests."""

from datetime import datetime

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.services.venues.booking import expire_holds
from app.services.venues.court_holds import CourtHoldService


async def expire_booking_holds(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> int:
    async with sm() as db:
        rows = await expire_holds(db, now=now or utcnow())
        await db.commit()
        return len(rows)


async def extend_court_holds(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> int:
    async with sm() as db:
        n = await CourtHoldService(db).extend_all(now or utcnow())
        await db.commit()
        return n
