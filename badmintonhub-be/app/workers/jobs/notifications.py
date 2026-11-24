"""Notification jobs (ASYNC-INTEGRATIONS §1): notification_dispatch, notification_purge."""

from app.core.db import SessionLocal
from app.core.redis import redis_client
from app.integrations.fcm import get_push_sender
from app.services.notifications.push import dispatch_due, purge_old


async def notification_dispatch() -> dict[str, int]:
    return await dispatch_due(SessionLocal, get_push_sender(), redis_client())


async def notification_purge() -> int:
    return await purge_old(SessionLocal)
