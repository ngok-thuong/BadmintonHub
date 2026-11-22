"""ARQ worker: ``uv run arq app.workers.WorkerSettings`` (ASYNC-INTEGRATIONS §1)."""

from typing import Any

from arq import cron
from arq.connections import RedisSettings

from app.core.config import settings
from app.core.db import SessionLocal
from app.core.logging import configure_logging
from app.workers.jobs.accounts import purge_deleted_accounts
from app.workers.jobs.fund_payments import expire_payment_intents, retry_bank_reconcile
from app.workers.jobs.platform import purge, relay_outbox
from app.workers.jobs.sessions import (
    advance_sessions,
    close_registration,
    expire_invites,
    mark_no_show,
    materialize_series,
)


async def outbox_relay(ctx: dict[str, Any]) -> int:
    total = 0
    while (n := await relay_outbox(SessionLocal)) > 0:
        total += n
    return total


async def housekeeping(ctx: dict[str, Any]) -> dict[str, int]:
    return await purge(SessionLocal)


async def account_purge(ctx: dict[str, Any]) -> int:
    return await purge_deleted_accounts(SessionLocal)


async def session_close_registration(ctx: dict[str, Any]) -> int:
    return await close_registration(SessionLocal)


async def session_advance(ctx: dict[str, Any]) -> dict[str, int]:
    return await advance_sessions(SessionLocal)


async def session_mark_no_show(ctx: dict[str, Any]) -> int:
    return await mark_no_show(SessionLocal)


async def session_materialize_series(ctx: dict[str, Any]) -> int:
    return await materialize_series(SessionLocal)


async def invite_expire(ctx: dict[str, Any]) -> int:
    return await expire_invites(SessionLocal)


async def payment_intent_expire(ctx: dict[str, Any]) -> int:
    return await expire_payment_intents(SessionLocal)


async def bank_reconcile_retry(ctx: dict[str, Any]) -> dict[str, int]:
    return await retry_bank_reconcile(SessionLocal)


async def startup(ctx: dict[str, Any]) -> None:
    configure_logging(json=settings.log_json)


class WorkerSettings:
    functions = [
        outbox_relay,
        housekeeping,
        account_purge,
        session_close_registration,
        session_advance,
        session_mark_no_show,
        session_materialize_series,
        invite_expire,
        payment_intent_expire,
        bank_reconcile_retry,
    ]
    cron_jobs = [
        cron(outbox_relay, second=set(range(0, 60, 2)), run_at_startup=True, unique=True),
        cron(account_purge, minute={5}, unique=True),
        cron(housekeeping, hour={3}, minute={30}, unique=True),
        cron(session_close_registration, second={0}, unique=True),
        cron(session_advance, second={15}, unique=True),
        cron(session_mark_no_show, minute=set(range(0, 60, 10)), second={30}, unique=True),
        # 00:05 Asia/Ho_Chi_Minh = 17:05 UTC (the worker clock runs in UTC).
        cron(session_materialize_series, hour={17}, minute={5}, unique=True),
        cron(invite_expire, minute=set(range(0, 60, 5)), second={45}, unique=True),
        # F08 BR-08-09 / UC-08-03 E2: every minute.
        cron(payment_intent_expire, second={5}, unique=True),
        cron(bank_reconcile_retry, second={35}, unique=True),
    ]
    on_startup = startup
    redis_settings = RedisSettings.from_dsn(settings.redis_url)
