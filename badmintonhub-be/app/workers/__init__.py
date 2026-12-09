"""ARQ worker: ``uv run arq app.workers.WorkerSettings`` (ASYNC-INTEGRATIONS §1)."""

from typing import Any

from arq import cron
from arq.connections import RedisSettings
from arq.worker import func

from app.core.config import settings
from app.core.db import SessionLocal
from app.core.logging import configure_logging
from app.workers.jobs import fund as fund_jobs
from app.workers.jobs import matches as match_jobs
from app.workers.jobs.accounts import purge_deleted_accounts
from app.workers.jobs.email import send_email_otp
from app.workers.jobs.feed import process_media, sweep_media, unpin_expired
from app.workers.jobs.fund_payments import expire_payment_intents, retry_bank_reconcile
from app.workers.jobs.notifications import notification_dispatch as _dispatch
from app.workers.jobs.notifications import notification_purge as _purge
from app.workers.jobs.platform import purge, relay_outbox
from app.workers.jobs.sessions import (
    advance_sessions,
    close_registration,
    expire_invites,
    mark_no_show,
    materialize_series,
    send_reminders,
)
from app.workers.jobs.venues import expire_booking_holds, extend_court_holds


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


async def session_reminders(ctx: dict[str, Any]) -> int:
    return await send_reminders(SessionLocal)


async def booking_hold_expire(ctx: dict[str, Any]) -> int:
    return await expire_booking_holds(SessionLocal)


async def court_hold_extend(ctx: dict[str, Any]) -> int:
    return await extend_court_holds(SessionLocal)


async def media_process(ctx: dict[str, Any], media_id: str) -> str:
    return await process_media(SessionLocal, media_id)


async def feed_unpin_expired(ctx: dict[str, Any]) -> int:
    return await unpin_expired(SessionLocal)


async def media_sweep(ctx: dict[str, Any]) -> int:
    return await sweep_media(SessionLocal)


async def invite_expire(ctx: dict[str, Any]) -> int:
    return await expire_invites(SessionLocal)


async def payment_intent_expire(ctx: dict[str, Any]) -> int:
    return await expire_payment_intents(SessionLocal)


async def bank_reconcile_retry(ctx: dict[str, Any]) -> dict[str, int]:
    return await retry_bank_reconcile(SessionLocal)


async def dues_generate(ctx: dict[str, Any]) -> int:
    return await fund_jobs.dues_generate(SessionLocal)


async def debt_evaluate_standing(ctx: dict[str, Any]) -> int:
    return await fund_jobs.debt_evaluate_standing(SessionLocal)


async def debt_auto_remind(ctx: dict[str, Any]) -> int:
    return await fund_jobs.debt_auto_remind(SessionLocal)


async def grace_expire(ctx: dict[str, Any]) -> int:
    return await fund_jobs.grace_expire(SessionLocal)


async def expense_ttl(ctx: dict[str, Any]) -> dict[str, int]:
    return await fund_jobs.expense_ttl(SessionLocal)


async def match_auto_confirm(ctx: dict[str, Any]) -> dict[str, int]:
    return await match_jobs.match_auto_confirm(SessionLocal)


async def notification_dispatch(ctx: dict[str, Any]) -> dict[str, int]:
    return await _dispatch()


async def notification_purge(ctx: dict[str, Any]) -> int:
    return await _purge()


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
        session_reminders,
        booking_hold_expire,
        court_hold_extend,
        feed_unpin_expired,
        media_sweep,
        # F09: ffmpeg on a 60 s video takes well under the 2-minute NFR-09-02 budget.
        func(media_process, max_tries=3, timeout=300),
        invite_expire,
        payment_intent_expire,
        bank_reconcile_retry,
        dues_generate,
        debt_evaluate_standing,
        debt_auto_remind,
        grace_expire,
        expense_ttl,
        match_auto_confirm,
        notification_dispatch,
        notification_purge,
        # F01 UC-01-08: never keep the (encrypted) code in Redis after the job ran.
        func(send_email_otp, keep_result=0, max_tries=1, timeout=90),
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
        # F05 UC-05-11 / F11 §9: every minute, at most 1 minute late.
        cron(session_reminders, second={25}, unique=True),
        # F07: lapsed holds every minute, fixed club holds 8 weeks ahead daily (00:20 VN)
        cron(booking_hold_expire, second={55}, unique=True),
        cron(court_hold_extend, hour={17}, minute={20}, unique=True),
        # F09: pins expire every minute; unattached uploads swept hourly (BR-09-11)
        cron(feed_unpin_expired, second={35}, unique=True),
        cron(media_sweep, minute={40}, unique=True),
        cron(invite_expire, minute=set(range(0, 60, 5)), second={45}, unique=True),
        # F08 BR-08-09 / UC-08-03 E2: every minute.
        cron(payment_intent_expire, second={5}, unique=True),
        cron(bank_reconcile_retry, second={35}, unique=True),
        # Fund (F08). VN = UTC+7: 00:05 VN = 17:05 UTC, 00:10 VN = 17:10 UTC.
        cron(dues_generate, hour={17}, minute={5}, second={20}, unique=True),
        cron(debt_evaluate_standing, hour={17}, minute={10}, unique=True),
        cron(debt_auto_remind, hour={2}, minute={0}, unique=True),  # 09:00 VN
        cron(grace_expire, minute=set(range(1, 60, 5)), second={10}, unique=True),
        cron(expense_ttl, hour={18}, minute={0}, unique=True),  # 01:00 VN
        # F06 BR-06-19: every 10 minutes.
        cron(match_auto_confirm, minute=set(range(3, 60, 10)), second={40}, unique=True),
        # F11: deferred / retried pushes every minute; purge 04:00 VN = 21:00 UTC (BR-11-17).
        cron(notification_dispatch, second={50}, unique=True),
        cron(notification_purge, hour={21}, minute={0}, unique=True),
    ]
    on_startup = startup
    redis_settings = RedisSettings.from_dsn(settings.redis_url)
