"""account_purge (F02 BR-02-26): anonymise PII of deleted accounts after 72 hours."""

from datetime import timedelta

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import settings
from app.core.db import utcnow
from app.models import PlayerProfile, User, UserConsent

DELETED_NAME = "Người chơi đã xoá"


async def purge_deleted_accounts(sm: async_sessionmaker[AsyncSession]) -> int:
    cutoff = utcnow() - timedelta(hours=settings.account_purge_after_hours)
    async with sm() as db:
        users = list(
            (
                await db.scalars(
                    select(User)
                    .where(
                        User.deletion_requested_at.is_not(None),
                        User.deletion_requested_at <= cutoff,
                        User.anonymized_at.is_(None),
                    )
                    .with_for_update(skip_locked=True)
                    .limit(200)
                )
            ).all()
        )
        for u in users:
            u.full_name = DELETED_NAME
            u.avatar_url = None
            u.email = None
            u.phone_e164 = None
            u.password_hash = None
            u.email_verified_at = None
            u.anonymized_at = utcnow()
            p = await db.get(PlayerProfile, u.id)
            if p is not None:
                p.full_name = DELETED_NAME
                p.display_name = "Đã xoá"
                p.avatar_key = p.bio = p.racket = p.gender = None
                p.birth_date = None
                p.areas = []
                p.time_slots = []
            await db.execute(delete(UserConsent).where(UserConsent.user_id == u.id))
        await db.commit()
        return len(users)
