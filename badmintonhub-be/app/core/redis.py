"""Shared Redis client + sliding-window rate limiter (F01 BR-01-05, ARCHITECTURE §8)."""

import secrets
import time
from collections.abc import AsyncGenerator
from dataclasses import dataclass

from redis.asyncio import Redis

from app.core.config import settings

_client: Redis | None = None


def redis_client() -> Redis:
    global _client
    if _client is None:
        _client = Redis.from_url(settings.redis_url, decode_responses=True)
    return _client


async def get_redis() -> AsyncGenerator[Redis, None]:
    yield redis_client()


async def close_redis() -> None:
    global _client
    if _client is not None:
        await _client.aclose()
        _client = None


@dataclass(frozen=True)
class Limit:
    key: str
    max: int
    window_s: int


@dataclass(frozen=True)
class LimitResult:
    allowed: bool
    retry_after_s: int = 0
    key: str | None = None


class RateLimiter:
    """Sliding window over a sorted set (member = unique hit, score = ms timestamp)."""

    def __init__(self, redis: Redis) -> None:
        self.r = redis

    async def _count(self, limit: Limit, now_ms: int) -> tuple[int, int | None]:
        k = f"rl:{limit.key}"
        await self.r.zremrangebyscore(k, 0, now_ms - limit.window_s * 1000)
        n = int(await self.r.zcard(k))
        oldest = await self.r.zrange(k, 0, 0, withscores=True)
        return n, int(oldest[0][1]) if oldest else None

    async def check(self, *limits: Limit) -> LimitResult:
        """Checks every limit without recording a hit."""
        now_ms = int(time.time() * 1000)
        worst = LimitResult(True)
        for lim in limits:
            n, oldest = await self._count(lim, now_ms)
            if n >= lim.max:
                retry = max(1, ((oldest or now_ms) + lim.window_s * 1000 - now_ms + 999) // 1000)
                if worst.allowed or retry > worst.retry_after_s:
                    worst = LimitResult(False, retry, lim.key)
        return worst

    async def hit(self, *limits: Limit) -> None:
        now_ms = int(time.time() * 1000)
        for lim in limits:
            k = f"rl:{lim.key}"
            await self.r.zadd(k, {f"{now_ms}-{secrets.token_hex(4)}": now_ms})
            await self.r.expire(k, lim.window_s)

    async def fixed_window(self, limit: Limit) -> LimitResult:
        """Counts one hit in the current window (one round trip: INCR + EXPIRE pipelined).
        Cheaper than the sliding window, for limits checked on every request (O-2); a client
        can burst up to twice ``max`` across a window boundary."""
        now = int(time.time())
        window = now // limit.window_s
        k = f"rl:{limit.key}:{window}"
        async with self.r.pipeline(transaction=False) as p:
            p.incr(k)
            p.expire(k, limit.window_s + 1)
            n, _ = await p.execute()
        if int(n) > limit.max:
            return LimitResult(False, max(1, (window + 1) * limit.window_s - now), limit.key)
        return LimitResult(True)

    async def consume(self, *limits: Limit) -> LimitResult:
        res = await self.check(*limits)
        if res.allowed:
            await self.hit(*limits)
        return res
