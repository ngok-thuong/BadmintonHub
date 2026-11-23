"""Platform jobs (ASYNC-INTEGRATIONS §1): outbox relay and housekeeping."""

from datetime import timedelta
from typing import Any

import structlog
from sqlalchemy import delete, or_, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.core.events import handlers_for
from app.models import AuthSession, EmailSuppression, IdempotencyKey, OtpChallenge, OutboxEvent

log = structlog.get_logger("jobs")
MAX_ATTEMPTS = 10
BATCH = 100


async def relay_outbox(sm: async_sessionmaker[AsyncSession]) -> int:
    """Deliver unpublished events to handlers (at-least-once). Rows are claimed with
    SKIP LOCKED so several workers can run side by side."""
    async with sm() as db:
        rows = list(
            (
                await db.scalars(
                    select(OutboxEvent)
                    .where(OutboxEvent.published_at.is_(None), OutboxEvent.attempts < MAX_ATTEMPTS)
                    .order_by(OutboxEvent.created_at)
                    .limit(BATCH)
                    .with_for_update(skip_locked=True)
                )
            ).all()
        )
        for ev in rows:
            try:
                for h in handlers_for(ev.event_type):
                    await h(ev)
                ev.published_at = utcnow()
                ev.last_error = None
            except Exception as e:  # noqa: BLE001 - recorded and retried
                ev.attempts += 1
                ev.last_error = f"{type(e).__name__}: {e}"[:500]
                log.warning(
                    "outbox_handler_failed", event_type=ev.event_type, error=type(e).__name__
                )
        await db.commit()
        return len(rows)


async def purge(sm: async_sessionmaker[AsyncSession]) -> dict[str, int]:
    """otp_cleanup, auth_session_purge, idempotency_purge, outbox_purge (DATABASE §8)."""
    now = utcnow()
    out: dict[str, int] = {}
    async with sm() as db:
        for name, stmt in {
            "otp": delete(OtpChallenge).where(OtpChallenge.created_at < now - timedelta(hours=24)),
            "sessions": delete(AuthSession).where(
                or_(
                    AuthSession.revoked_at < now - timedelta(days=30),
                    AuthSession.expires_at < now - timedelta(days=30),
                )
            ),
            "idempotency": delete(IdempotencyKey).where(IdempotencyKey.expires_at < now),
            "outbox": delete(OutboxEvent).where(OutboxEvent.published_at < now - timedelta(days=7)),
            "email_suppressions": delete(EmailSuppression).where(EmailSuppression.until < now),
        }.items():
            res: Any = await db.execute(stmt)
            out[name] = res.rowcount or 0
        await db.commit()
    return out
