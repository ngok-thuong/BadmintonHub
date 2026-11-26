"""WebSocket resource caps (SECURITY_REVIEW O-3, OWASP API4).

* Concurrent sockets per user, across every API instance: a Redis sorted set
  ``ws:conns:<user_id>`` (member = connection id, score = last activity). Entries of sockets
  that died without a clean close (crashed instance) age out after ``STALE_S``; a live socket
  is never older than the 60 s idle timeout plus ``REFRESH_S``.
* Frame size: frames above ``WS_MAX_FRAME_BYTES`` are refused before JSON parsing. uvicorn
  buffers a whole frame first, so production also runs ``--ws-max-size 65536``.
* Frame rate: ``WS_MAX_FRAMES_PER_MINUTE`` client frames per socket (fixed window).

Close codes: ``4429`` too many sockets / frames, ``1009`` frame too large (RFC 6455).
"""

import time
import uuid
from dataclasses import dataclass, field

from redis.asyncio import Redis

from app.core.config import settings

CLOSE_RATE_LIMITED = 4429
CLOSE_TOO_BIG = 1009
STALE_S = 180
REFRESH_S = 20


def _key(user_id: uuid.UUID) -> str:
    return f"ws:conns:{user_id}"


@dataclass
class ConnectionSlot:
    """One socket's entry in the per-user registry."""

    redis: Redis
    user_id: uuid.UUID
    conn_id: str = field(default_factory=lambda: uuid.uuid4().hex)
    _refreshed_at: float = 0.0

    async def acquire(self) -> bool:
        """Registers the socket; False when the user already holds the maximum."""
        cap = settings.ws_max_connections_per_user
        if cap <= 0:
            return True
        now = time.time()
        k = _key(self.user_id)
        async with self.redis.pipeline(transaction=True) as p:
            p.zremrangebyscore(k, 0, now - STALE_S)
            p.zadd(k, {self.conn_id: now})
            p.zcard(k)
            p.expire(k, STALE_S)
            _, _, n, _ = await p.execute()
        if int(n) > cap:
            await self.redis.zrem(k, self.conn_id)
            return False
        self._refreshed_at = now
        return True

    async def touch(self) -> None:
        """Keeps the entry fresh while the socket is in use (at most every REFRESH_S)."""
        if settings.ws_max_connections_per_user <= 0:
            return
        now = time.time()
        if now - self._refreshed_at < REFRESH_S:
            return
        self._refreshed_at = now
        k = _key(self.user_id)
        async with self.redis.pipeline(transaction=False) as p:
            p.zadd(k, {self.conn_id: now}, xx=True)
            p.expire(k, STALE_S)
            await p.execute()

    async def release(self) -> None:
        await self.redis.zrem(_key(self.user_id), self.conn_id)


@dataclass
class FrameBudget:
    """Client frames per minute on one socket."""

    per_minute: int = field(default_factory=lambda: settings.ws_max_frames_per_minute)
    _window: int = -1
    _count: int = 0

    def allow(self, now: float | None = None) -> bool:
        if self.per_minute <= 0:
            return True
        window = int((time.time() if now is None else now) // 60)
        if window != self._window:
            self._window, self._count = window, 0
        self._count += 1
        return self._count <= self.per_minute


def frame_too_large(size: int) -> bool:
    return settings.ws_max_frame_bytes > 0 and size > settings.ws_max_frame_bytes
