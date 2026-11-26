"""Redis cache for ``PermissionService.context`` (ARCHITECTURE §5, ROADMAP Sprint 2).

What is cached: the per-(club, user) membership snapshot (member row fields, active role,
role scope). The effective permission set is recomputed from it on every read, and the club row
itself is always read from the DB (404 on deleted clubs, callers mutate it).

Correctness over hit rate:

* Every entry carries the *validity tokens* it was built under: a global token, a club token and
  a (club, user) token, read in the same round trip as the entry and **before** the DB read. A
  change replaces the relevant token with a fresh random value, so older entries can never match
  again (random tokens, not counters: an evicted token cannot "count back" to an old value).
* Changes are found automatically: an ``after_flush`` listener records every ORM insert/update/
  delete of ``club_members``, ``club_member_roles`` and ``club_finance_policies``; bulk ORM DML on
  those tables bumps the global token unless the statement names its keys through the
  ``perm_invalidate`` execution option.
* ``AppSession.commit`` (app/core/db.py) bumps the recorded tokens right before COMMIT and again
  right after it, inside the same request. The second bump closes the race where another request
  rebuilds an entry from the pre-commit state between the first bump and the COMMIT.
* A session holding unflushed or uncommitted changes to those tables bypasses the cache, so it
  never reads a stale entry nor publishes its own uncommitted state.
* Any Redis error or a slow Redis (``permission_cache_timeout_seconds``) falls back to the DB.
  Entries live ``permission_cache_ttl_seconds`` (30 s), which also bounds the damage should the
  post-commit bump itself fail.
"""

import asyncio
import json
import secrets
import uuid
from collections.abc import Awaitable, Iterable
from typing import Any

import structlog
from sqlalchemy import event
from sqlalchemy.orm import ORMExecuteState, Session, UOWTransaction

from app.core.config import settings
from app.core.redis import redis_client

log = structlog.get_logger("permission_cache")

Key = tuple[str, ...]  # ("g",) | ("c", club) | ("cu", club, user)

WATCHED = frozenset({"club_members", "club_member_roles", "club_finance_policies"})
_PENDING = "perm_cache_pending"
_APP_SESSION = "perm_cache_app_session"
TOKEN_TTL_S = 86_400  # must stay far above the entry TTL


def entry_key(club_id: uuid.UUID | str, user_id: uuid.UUID | str) -> str:
    return f"perm:ctx:{club_id}:{user_id}"


def token_keys(club_id: uuid.UUID | str, user_id: uuid.UUID | str) -> list[str]:
    return ["perm:v:g", f"perm:v:c:{club_id}", f"perm:v:cu:{club_id}:{user_id}"]


def _token_key(k: Key) -> str:
    return "perm:v:" + ":".join(k)


def enabled() -> bool:
    return settings.permission_cache_ttl_seconds > 0


async def _bounded[T](aw: Awaitable[T]) -> T:
    return await asyncio.wait_for(aw, settings.permission_cache_timeout_seconds)


# ----------------------------------------------------------------- read / write
async def get(club_id: uuid.UUID, user_id: uuid.UUID) -> tuple[dict[str, Any] | None, list[str]]:
    """(entry or None, current tokens). Raises on Redis errors (caller falls back)."""
    raw, *tokens = await _bounded(
        redis_client().mget([entry_key(club_id, user_id), *token_keys(club_id, user_id)])
    )
    current = [t or "" for t in tokens]
    if raw is None:
        return None, current
    data: dict[str, Any] = json.loads(raw)
    return (data if data.get("v") == current else None), current


async def put(
    club_id: uuid.UUID, user_id: uuid.UUID, tokens: list[str], data: dict[str, Any]
) -> None:
    payload = json.dumps({**data, "v": tokens}, separators=(",", ":"))
    await _bounded(
        redis_client().set(
            entry_key(club_id, user_id), payload, ex=settings.permission_cache_ttl_seconds
        )
    )


# ----------------------------------------------------------------- invalidation
def pending(session: Session) -> set[Key]:
    p: set[Key] = session.info.setdefault(_PENDING, set())
    return p


def invalidate_member(session: Session, club_id: uuid.UUID, user_id: uuid.UUID) -> None:
    """Explicit hint for changes the listeners cannot see (raw SQL)."""
    pending(session).add(("cu", str(club_id), str(user_id)))


def invalidate_club(session: Session, club_id: uuid.UUID) -> None:
    pending(session).add(("c", str(club_id)))


def must_bypass(session: Session) -> bool:
    """True while this session has changes that may alter a context and are not committed."""
    if session.info.get(_PENDING):
        return True
    return any(
        getattr(o, "__tablename__", None) in WATCHED
        for o in (*session.new, *session.dirty, *session.deleted)
    )


async def bump(keys: Iterable[Key]) -> None:
    """Replaces the tokens (and drops the entries) of ``keys``. Logs, never raises."""
    keys = list(keys)
    if not keys:
        return
    try:
        pipe = redis_client().pipeline(transaction=False)
        for k in keys:
            pipe.set(_token_key(k), secrets.token_hex(8), ex=TOKEN_TTL_S)
            if k[0] == "cu":
                pipe.delete(entry_key(k[1], k[2]))
        await _bounded(pipe.execute())
    except Exception as e:  # noqa: BLE001 - Redis down must not fail the request
        log.warning("permission_cache_invalidate_failed", error=type(e).__name__, keys=len(keys))


async def before_commit(session: Session) -> None:
    if session.info.get(_PENDING):
        await bump(session.info[_PENDING])


async def after_commit(session: Session) -> None:
    keys = session.info.pop(_PENDING, None)
    if keys:
        await bump(keys)


def mark_app_session(session: Session) -> None:
    session.info[_APP_SESSION] = True


# ----------------------------------------------------------------- ORM listeners
def _member_user(session: Session, member_id: uuid.UUID) -> uuid.UUID | None:
    for o in session.identity_map.values():
        if getattr(o, "__tablename__", None) == "club_members" and getattr(o, "id", None) == (
            member_id
        ):
            uid: uuid.UUID | None = getattr(o, "user_id", None)
            return uid
    return None


def _keys_for(session: Session, obj: Any) -> Key | None:
    table = getattr(obj, "__tablename__", None)
    if table == "club_members":
        return ("cu", str(obj.club_id), str(obj.user_id))
    if table == "club_member_roles":
        uid = _member_user(session, obj.club_member_id)
        return ("cu", str(obj.club_id), str(uid)) if uid else ("c", str(obj.club_id))
    if table == "club_finance_policies":
        return ("c", str(obj.club_id))
    return None


@event.listens_for(Session, "after_flush")
def _after_flush(session: Session, _ctx: UOWTransaction) -> None:
    for obj in (*session.new, *session.dirty, *session.deleted):
        k = _keys_for(session, obj)
        if k is not None:
            pending(session).add(k)


@event.listens_for(Session, "do_orm_execute")
def _bulk_dml(state: ORMExecuteState) -> None:
    if not (state.is_update or state.is_delete or state.is_insert):
        return
    table = getattr(state.statement, "table", None)
    if getattr(table, "name", None) not in WATCHED:
        return
    hint = state.execution_options.get("perm_invalidate")
    if hint:
        pending(state.session).update(tuple(str(p) for p in k) for k in hint)
    else:
        pending(state.session).add(("g",))  # unknown rows: invalidate everything


@event.listens_for(Session, "after_commit")
def _committed_elsewhere(session: Session) -> None:
    # AppSession pops the set right after COMMIT; anything left here means a plain session
    # committed permission-relevant rows and the cache stays stale until the TTL.
    if session.info.get(_PENDING) and not session.info.get(_APP_SESSION):
        log.warning("permission_cache_plain_session_commit", keys=len(session.info[_PENDING]))
