"""Redis cache of the unread counts (F11 §6.1 "cache Redis, xoá khi đọc/tạo").

Keys are versioned per user: ``ntf:unread:gen:{user}`` holds a random generation replaced on
every change and the counts live under ``ntf:unread:{user}:{gen}``. A reader notes the
generation *before* it counts in the database, so a count computed just before a concurrent
commit is written under the old generation and never read again (no stale value survives an
invalidation). Generations are random, never reused, so an expired generation key is harmless.

Redis is an optimisation only: any Redis error falls back to the database count, and a failed
invalidation is bounded by ``VALUE_TTL_S``. Invalidate only *after* the change is committed.
"""

import secrets
import uuid
from collections.abc import Iterable

import structlog
from redis.asyncio import Redis
from redis.exceptions import RedisError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.redis import redis_client
from app.schemas.notification import UnreadCountOut
from app.services.notifications.service import NotificationService

log = structlog.get_logger("notifications")
VALUE_TTL_S = 300
GEN_TTL_S = 86400


def _gen_key(user_id: uuid.UUID) -> str:
    return f"ntf:unread:gen:{user_id}"


def _value_key(user_id: uuid.UUID, gen: str) -> str:
    return f"ntf:unread:{user_id}:{gen}"


def _text(v: object) -> str:
    return v.decode() if isinstance(v, bytes) else str(v)


async def cached_unread_count(
    db: AsyncSession, user_id: uuid.UUID, redis: Redis | None = None
) -> UnreadCountOut:
    r = redis or redis_client()
    gen: str | None = None
    try:
        raw_gen = await r.get(_gen_key(user_id))
        gen = _text(raw_gen) if raw_gen is not None else "0"
        hit = await r.get(_value_key(user_id, gen))
        if hit is not None:
            return UnreadCountOut.model_validate_json(hit)
    except (RedisError, OSError, ValueError) as e:
        log.warning("unread_cache_read_failed", error=type(e).__name__)
        gen = None
    out = await NotificationService(db).unread_count(user_id)
    if gen is not None:
        try:
            await r.set(_value_key(user_id, gen), out.model_dump_json(), ex=VALUE_TTL_S)
        except (RedisError, OSError) as e:
            log.warning("unread_cache_write_failed", error=type(e).__name__)
    return out


async def invalidate_unread(user_ids: Iterable[uuid.UUID], redis: Redis | None = None) -> None:
    """Call after the commit that changed the users' notifications; never raises."""
    r = redis or redis_client()
    for uid in dict.fromkeys(user_ids):
        try:
            # a fresh random generation (not a counter) is never reused after the key expired
            await r.set(_gen_key(uid), secrets.token_hex(8), ex=GEN_TTL_S)
        except (RedisError, OSError) as e:
            log.warning("unread_cache_invalidate_failed", error=type(e).__name__)
