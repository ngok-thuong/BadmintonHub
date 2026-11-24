"""Transactional outbox (ASYNC-INTEGRATIONS §2).

``publish`` adds an ``outbox_events`` row to the caller's session, so the event commits or
rolls back together with the business data. The ``outbox_relay`` worker job delivers it to
the registered handlers at least once; handlers must be idempotent (dedupe on event id).
"""

import uuid
from collections.abc import Awaitable, Callable
from typing import Any

from sqlalchemy.ext.asyncio import AsyncSession

from app.models.infra import OutboxEvent

Handler = Callable[[OutboxEvent], Awaitable[None]]
# Handlers that write: they get the relay's session and run inside a SAVEPOINT per event, so a
# failure rolls back only that event's rows. Side effects that must wait for the commit (push,
# realtime) go through ``after_commit``.
DbHandler = Callable[[OutboxEvent, AsyncSession], Awaitable[None]]
AfterCommit = Callable[[], Awaitable[None]]
_handlers: dict[str, list[Handler]] = {}
_db_handlers: dict[str, list[DbHandler]] = {}


def publish(
    db: AsyncSession,
    event_type: str,
    aggregate: str,
    aggregate_id: uuid.UUID,
    payload: dict[str, Any] | None = None,
) -> OutboxEvent:
    ev = OutboxEvent(
        aggregate=aggregate,
        aggregate_id=aggregate_id,
        event_type=event_type,
        payload=payload or {},
    )
    db.add(ev)
    return ev


def subscribe(event_type: str) -> Callable[[Handler], Handler]:
    """Registers a handler; ``"*"`` receives every event."""

    def deco(fn: Handler) -> Handler:
        _handlers.setdefault(event_type, []).append(fn)
        return fn

    return deco


def handlers_for(event_type: str) -> list[Handler]:
    return [*_handlers.get(event_type, []), *_handlers.get("*", [])]


def subscribe_db(event_type: str) -> Callable[[DbHandler], DbHandler]:
    """Like ``subscribe`` for handlers that need the relay's session (``"*"`` = every event)."""

    def deco(fn: DbHandler) -> DbHandler:
        _db_handlers.setdefault(event_type, []).append(fn)
        return fn

    return deco


def db_handlers_for(event_type: str) -> list[DbHandler]:
    return [*_db_handlers.get(event_type, []), *_db_handlers.get("*", [])]


_AFTER_COMMIT = "after_commit"


def after_commit(db: AsyncSession, fn: AfterCommit) -> None:
    """Runs ``fn`` once the relay commits this batch (never inside the transaction)."""
    db.info.setdefault(_AFTER_COMMIT, []).append(fn)


def pop_after_commit(db: AsyncSession) -> list[AfterCommit]:
    out: list[AfterCommit] = db.info.pop(_AFTER_COMMIT, [])
    return out
