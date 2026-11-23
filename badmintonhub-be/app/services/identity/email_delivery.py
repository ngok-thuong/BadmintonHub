"""Background delivery of email OTPs (F01 UC-01-08 steps 9–15, BR-01-34, BR-01-36).

The request handler never talks to a provider. It stores the challenge (hash only), commits,
then hands ``EmailJob`` to a dispatcher:

* ``ArqEmailDispatcher`` enqueues ``send_email_otp`` for the ARQ worker (production);
* ``InlineEmailDispatcher`` runs the same delivery inside the request (dev / tests).

The plaintext code exists only in memory and, Fernet-encrypted, in the job payload; ARQ is told
not to keep the job result. ``deliver_email_otp`` tries the providers in order with the SAME
code, switching only on retryable errors, then records ``delivery_status``.
"""

import asyncio
import uuid
from collections.abc import Awaitable, Callable
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from typing import Any, Protocol

import structlog
from redis.asyncio import Redis
from sqlalchemy import update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core import security
from app.core.config import settings
from app.core.db import utcnow
from app.integrations.email import (
    EmailPermanent,
    EmailRetryable,
    EmailSender,
    mask_email,
    otp_email,
)
from app.models import OtpChallenge

log = structlog.get_logger("email")

Sleep = Callable[[float], Awaitable[None]]


@dataclass(frozen=True)
class EmailJob:
    challenge_id: uuid.UUID
    code_enc: str  # Fernet token; never the plaintext code
    send_count: int  # stale-job guard: a resend bumps it


def make_job(challenge_id: uuid.UUID, code: str, send_count: int) -> EmailJob:
    return EmailJob(challenge_id, security.encrypt_field(code), send_count)


class EmailDispatcher(Protocol):
    async def dispatch(self, job: EmailJob) -> None: ...


# ---------------------------------------------------------------- usage counters
def _day(now: datetime | None = None) -> str:
    return (now or utcnow()).astimezone(UTC).strftime("%Y%m%d")


def seconds_to_next_day(now: datetime | None = None) -> int:
    n = (now or utcnow()).astimezone(UTC)
    nxt = (n + timedelta(days=1)).replace(hour=0, minute=0, second=0, microsecond=0)
    return max(1, int((nxt - n).total_seconds()))


def quota_key(now: datetime | None = None) -> str:
    return f"email:quota:{_day(now)}"


async def quota_used(redis: Redis) -> int:
    return int(await redis.get(quota_key()) or 0)


async def count_issued(redis: Redis) -> int:
    """One more email OTP issued today (global cap, BR-01-32). Warns at 70 % (BR-01-36)."""
    k = quota_key()
    n = int(await redis.incr(k))
    if n == 1:
        await redis.expire(k, 2 * 86400)
    warn_at = settings.email_daily_quota * settings.email_quota_warn_pct // 100
    if n >= warn_at and await redis.set(f"email:quota_warned:{_day()}", "1", nx=True, ex=86400):
        log.warning(
            "email_quota_warning",
            used=n,
            quota=settings.email_daily_quota,
            cap=settings.email_daily_cap,
        )
    return n


async def _record_outcome(redis: Redis, ok: bool) -> None:
    """Daily sent/failed counters + 15-minute failure-rate warning (> 5 %, BR-01-36)."""
    day = _day()
    await redis.incr(f"email:stats:{day}:{'sent' if ok else 'failed'}")
    await redis.expire(f"email:stats:{day}:{'sent' if ok else 'failed'}", 8 * 86400)
    bucket = int(utcnow().timestamp() // 900)
    tk, fk = f"email:15m:{bucket}:total", f"email:15m:{bucket}:failed"
    total = int(await redis.incr(tk))
    await redis.expire(tk, 1800)
    failed = int(await redis.get(fk) or 0)
    if not ok:
        failed = int(await redis.incr(fk))
        await redis.expire(fk, 1800)
    if (
        total >= 20
        and failed * 100 > total * 5
        and await redis.set(f"email:15m:{bucket}:warned", "1", nx=True, ex=1800)
    ):
        log.warning("email_failure_rate_warning", failed=failed, total=total, window_min=15)


async def record_bounce(redis: Redis) -> None:
    """Bounce-rate warning (> 2 % of today's sends, BR-01-36)."""
    day = _day()
    b = int(await redis.incr(f"email:stats:{day}:bounced"))
    await redis.expire(f"email:stats:{day}:bounced", 8 * 86400)
    sent = int(await redis.get(f"email:stats:{day}:sent") or 0)
    if (
        sent >= 50
        and b * 100 > sent * 2
        and await redis.set(f"email:bounce_warned:{day}", "1", nx=True, ex=86400)
    ):
        log.warning("email_bounce_rate_warning", bounced=b, sent=sent)


# --------------------------------------------------------------------- delivery
async def _set_status(
    sm: async_sessionmaker[AsyncSession],
    job: EmailJob,
    status: str,
    provider: str | None = None,
    message_id: str | None = None,
) -> None:
    async with sm() as db:
        await db.execute(
            update(OtpChallenge)
            .where(
                OtpChallenge.id == job.challenge_id,
                OtpChallenge.send_count == job.send_count,
            )
            .values(delivery_status=status, provider=provider, provider_message_id=message_id)
            .execution_options(synchronize_session=False)
        )
        await db.commit()


async def deliver_email_otp(
    sm: async_sessionmaker[AsyncSession],
    redis: Redis,
    senders: list[EmailSender],
    job: EmailJob,
    sleep: Sleep = asyncio.sleep,
) -> str:
    """Returns the final delivery status (``sent`` | ``delivery_failed`` | ``stale``)."""
    async with sm() as db:
        ch = await db.get(OtpChallenge, job.challenge_id)
        if (
            ch is None
            or ch.email is None
            or ch.send_count != job.send_count
            or ch.status != "pending"
            or ch.expires_at <= utcnow()
        ):
            log.info("email_otp_stale", challenge_id=str(job.challenge_id))
            return "stale"
        to, purpose = ch.email, ch.purpose
    if not senders:
        await _set_status(sm, job, "delivery_failed")
        log.error("email_otp_no_provider", challenge_id=str(job.challenge_id))
        return "delivery_failed"
    code = security.decrypt_field(job.code_enc)
    msg = otp_email(to, code, purpose, str(job.challenge_id))
    del code
    delays = [0.0, *settings.email_retry_delay_list]
    last_provider: str | None = None
    for i, delay in enumerate(delays):
        if delay:
            await sleep(delay)
        sender = senders[i % len(senders)]  # Resend, Brevo, Resend, Brevo…
        last_provider = sender.name
        started = utcnow()
        try:
            message_id = await sender.send(msg)
        except EmailRetryable as e:
            log.warning(
                "email_otp_retryable",
                provider=sender.name,
                attempt=i + 1,
                error=str(e),
                to=mask_email(to),
            )
            continue
        except EmailPermanent as e:
            await _set_status(sm, job, "delivery_failed", sender.name)
            await _record_outcome(redis, ok=False)
            log.warning("email_otp_failed", provider=sender.name, error=str(e), to=mask_email(to))
            return "delivery_failed"
        await _set_status(sm, job, "sent", sender.name, message_id[:128] or None)
        await _record_outcome(redis, ok=True)
        log.info(
            "email_otp_sent",
            provider=sender.name,
            message_id=message_id,
            attempt=i + 1,
            ms=round((utcnow() - started).total_seconds() * 1000, 1),
            to=mask_email(to),
        )
        return "sent"
    await _set_status(sm, job, "delivery_failed", last_provider)
    await _record_outcome(redis, ok=False)
    log.error(
        "email_otp_failed", provider=last_provider, error="retries_exhausted", to=mask_email(to)
    )
    return "delivery_failed"


# ------------------------------------------------------------------ dispatchers
class InlineEmailDispatcher:
    def __init__(
        self,
        sm: async_sessionmaker[AsyncSession],
        redis: Redis,
        senders: list[EmailSender],
        sleep: Sleep = asyncio.sleep,
    ) -> None:
        self.sm = sm
        self.redis = redis
        self.senders = senders
        self.sleep = sleep

    async def dispatch(self, job: EmailJob) -> None:
        await deliver_email_otp(self.sm, self.redis, self.senders, job, self.sleep)


class _ArqPool(Protocol):
    async def enqueue_job(self, function: str, *args: Any, **kwargs: Any) -> Any: ...


_pool: Any = None


async def _arq_pool() -> _ArqPool:
    global _pool
    if _pool is None:
        from arq import create_pool
        from arq.connections import RedisSettings

        _pool = await create_pool(RedisSettings.from_dsn(settings.redis_url))
    return _pool  # type: ignore[no-any-return]


class ArqEmailDispatcher:
    def __init__(self, pool: _ArqPool | None = None) -> None:
        self._pool = pool

    async def dispatch(self, job: EmailJob) -> None:
        pool = self._pool or await _arq_pool()
        await pool.enqueue_job(
            "send_email_otp",
            str(job.challenge_id),
            job.code_enc,
            job.send_count,
            _job_id=f"email-otp:{job.challenge_id}:{job.send_count}",
        )


def get_email_dispatcher() -> EmailDispatcher:
    if settings.email_dispatch == "inline":
        from app.core.db import SessionLocal
        from app.core.redis import redis_client
        from app.integrations.email import build_email_senders

        return InlineEmailDispatcher(SessionLocal, redis_client(), build_email_senders())
    return ArqEmailDispatcher()
