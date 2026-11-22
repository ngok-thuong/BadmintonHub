"""ARQ worker: ``uv run arq app.workers.WorkerSettings`` (ASYNC-INTEGRATIONS §1)."""

from typing import Any

from arq import cron
from arq.connections import RedisSettings

from app.core.config import settings
from app.core.db import SessionLocal
from app.core.logging import configure_logging
from app.workers.jobs.accounts import purge_deleted_accounts
from app.workers.jobs.platform import purge, relay_outbox


async def outbox_relay(ctx: dict[str, Any]) -> int:
    total = 0
    while (n := await relay_outbox(SessionLocal)) > 0:
        total += n
    return total


async def housekeeping(ctx: dict[str, Any]) -> dict[str, int]:
    return await purge(SessionLocal)


async def account_purge(ctx: dict[str, Any]) -> int:
    return await purge_deleted_accounts(SessionLocal)


async def startup(ctx: dict[str, Any]) -> None:
    configure_logging(json=settings.log_json)


class WorkerSettings:
    functions = [outbox_relay, housekeeping, account_purge]
    cron_jobs = [
        cron(outbox_relay, second=set(range(0, 60, 2)), run_at_startup=True, unique=True),
        cron(account_purge, minute={5}, unique=True),
        cron(housekeeping, hour={3}, minute={30}, unique=True),
    ]
    on_startup = startup
    redis_settings = RedisSettings.from_dsn(settings.redis_url)
