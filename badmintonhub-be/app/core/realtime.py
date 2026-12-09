"""Realtime hub (API-CONVENTIONS §6): one WebSocket per app, channels multiplexed over it.

Publishing goes through Redis pub/sub (``rt:<channel>``) so every API instance can reach the
sockets it holds; each instance runs one listener (``Hub.start``) that fans messages out to its
local subscribers. Payloads carry ids and state only, never sensitive data.

Wire format (server -> client)::

    {"type": "event", "channel": "user:<id>", "event": "notification.created", "data": {...}}
    {"type": "auth_ok", "user_id": "<id>"} · {"type": "subscribed", "channel": "..."}
    {"type": "unsubscribed", "channel": "..."} · {"type": "pong"}
    {"type": "error", "code": "FORBIDDEN|BAD_MESSAGE|UNAUTHORIZED|TOO_MANY_CHANNELS|
     TOO_MANY_CONNECTIONS|FRAME_TOO_LARGE|RATE_LIMITED", "channel": "..."?}
"""

import asyncio
import contextlib
import json
import uuid
from dataclasses import dataclass, field
from typing import Any, Protocol

import structlog
from redis.asyncio import Redis

from app.core.redis import redis_client

log = structlog.get_logger("realtime")
PREFIX = "rt:"


def user_channel(user_id: uuid.UUID | str) -> str:
    return f"user:{user_id}"


def fund_channel(club_id: uuid.UUID | str) -> str:
    return f"club:{club_id}:fund"


def session_channel(session_id: uuid.UUID | str) -> str:
    return f"session:{session_id}"


def match_channel(match_id: uuid.UUID | str) -> str:
    return f"match:{match_id}"


def venue_availability_channel(venue_id: uuid.UUID | str, day: str) -> str:
    """F07 §7.2: ``venue:{id}:availability:{YYYY-MM-DD}`` (local date)."""
    return f"venue:{venue_id}:availability:{day}"


async def publish(
    channel: str,
    event: str,
    data: dict[str, Any],
    *,
    only: list[uuid.UUID] | list[str] | None = None,
    redis: Redis | None = None,
) -> None:
    """Best effort: a realtime failure must never break the caller (REST responses, outbox
    relay). ``only`` restricts delivery to those user ids (e.g. expense status)."""
    msg: dict[str, Any] = {"channel": channel, "event": event, "data": data}
    if only is not None:
        msg["only"] = [str(u) for u in only]
    try:
        await (redis or redis_client()).publish(PREFIX + channel, json.dumps(msg, default=str))
    except Exception as e:  # noqa: BLE001
        log.warning("realtime_publish_failed", channel=channel, error=type(e).__name__)


class Connection(Protocol):
    user_id: uuid.UUID

    async def send_json(self, data: dict[str, Any]) -> None: ...


@dataclass
class Hub:
    redis: Redis
    _subs: dict[str, set[Connection]] = field(default_factory=dict)
    _task: asyncio.Task[None] | None = None
    _ready: asyncio.Event = field(default_factory=asyncio.Event)

    # -- local registry
    def subscribe(self, conn: Connection, channel: str) -> None:
        self._subs.setdefault(channel, set()).add(conn)

    def unsubscribe(self, conn: Connection, channel: str) -> None:
        subs = self._subs.get(channel)
        if subs:
            subs.discard(conn)
            if not subs:
                del self._subs[channel]

    def drop(self, conn: Connection) -> None:
        for ch in [c for c, s in self._subs.items() if conn in s]:
            self.unsubscribe(conn, ch)

    def connection_count(self) -> float:
        return float(len({c for subs in self._subs.values() for c in subs}))

    def channels_of(self, conn: Connection) -> set[str]:
        return {c for c, s in self._subs.items() if conn in s}

    # -- fan-out
    async def dispatch(self, raw: str | bytes) -> None:
        try:
            msg = json.loads(raw)
            channel: str = msg["channel"]
        except (ValueError, KeyError, TypeError):
            return
        only: set[str] | None = {str(u) for u in msg["only"]} if "only" in msg else None
        frame = {
            "type": "event",
            "channel": channel,
            "event": msg.get("event"),
            "data": msg.get("data", {}),
        }
        for conn in list(self._subs.get(channel, ())):
            if only is not None and str(conn.user_id) not in only:
                continue
            try:
                await conn.send_json(frame)
            except Exception:  # noqa: BLE001 - dead socket: its handler cleans up
                self.drop(conn)

    async def _listen(self) -> None:
        pubsub = self.redis.pubsub()
        await pubsub.psubscribe(PREFIX + "*")
        self._ready.set()
        try:
            async for m in pubsub.listen():
                if m.get("type") == "pmessage":
                    await self.dispatch(m["data"])
        finally:
            with contextlib.suppress(Exception):
                await pubsub.aclose()  # type: ignore[no-untyped-call]

    async def start(self) -> None:
        if self._task is None:
            self._task = asyncio.create_task(self._listen())
            await asyncio.wait_for(self._ready.wait(), timeout=5)

    async def stop(self) -> None:
        if self._task is not None:
            self._task.cancel()
            with contextlib.suppress(asyncio.CancelledError, Exception):
                await self._task
            self._task = None
            self._ready.clear()
