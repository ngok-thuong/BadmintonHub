"""F09 jobs: media processing (UC-09-02 step 6), pin expiry (UC-09-05 step 4) and the sweep of
unattached / deleted media (BR-09-11, NFR-09-04)."""

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.services.media.service import process_job, sweep_orphans
from app.services.social.posts import expire_pins


async def process_media(sm: async_sessionmaker[AsyncSession], media_id: str) -> str:
    return await process_job(sm, media_id)


async def unpin_expired(sm: async_sessionmaker[AsyncSession]) -> int:
    return await expire_pins(sm)


async def sweep_media(sm: async_sessionmaker[AsyncSession]) -> int:
    return await sweep_orphans(sm)
