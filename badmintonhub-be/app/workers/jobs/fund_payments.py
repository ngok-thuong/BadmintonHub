"""Fund payment jobs (F08 BR-08-09, UC-08-03 E2 / EC-01).

``payment_intent_expire``: pending intents past ``expires_at`` → ``expired`` (every minute).
``bank_reconcile_retry``: bank transactions whose inline processing failed or was deferred
(``processed_at IS NULL``) are processed again, at most ``MAX_ATTEMPTS`` times. The spec's
1/5/30-minute backoff is approximated by the one-minute cadence plus the attempt cap.
Both are idempotent and take an injectable ``now`` for tests.
"""

import uuid
from datetime import datetime, timedelta

import structlog
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.models import BankTransaction, PaymentIntent
from app.services.fund.reconciliation import ReconciliationService
from app.services.fund.topup import publish_intent

log = structlog.get_logger("fund.jobs")

BATCH = 200
RETRY_AFTER = timedelta(seconds=5)
MAX_ATTEMPTS = 5


async def expire_payment_intents(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> int:
    now = now or utcnow()
    async with sm() as db:
        rows = list(
            (
                await db.scalars(
                    select(PaymentIntent)
                    .where(PaymentIntent.status == "pending", PaymentIntent.expires_at <= now)
                    .limit(BATCH)
                    .with_for_update(skip_locked=True)
                )
            ).all()
        )
        for pi in rows:
            pi.status = "expired"
            publish_intent(db, pi)
        await db.commit()
        return len(rows)


async def retry_bank_reconcile(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> dict[str, int]:
    now = now or utcnow()
    out = {"processed": 0, "deferred": 0, "failed": 0}
    async with sm() as db:
        ids: list[uuid.UUID] = list(
            (
                await db.scalars(
                    select(BankTransaction.id)
                    .where(
                        BankTransaction.processed_at.is_(None),
                        BankTransaction.created_at <= now - RETRY_AFTER,
                        BankTransaction.attempts < MAX_ATTEMPTS,
                    )
                    .order_by(BankTransaction.created_at)
                    .limit(BATCH)
                )
            ).all()
        )
    for txn_id in ids:
        async with sm() as db:
            # Count the attempt first and on its own, so a crashing row stops after the cap.
            res = await db.execute(
                update(BankTransaction)
                .where(BankTransaction.id == txn_id, BankTransaction.processed_at.is_(None))
                .values(attempts=BankTransaction.attempts + 1)
                .execution_options(synchronize_session=False)
            )
            await db.commit()
            if not getattr(res, "rowcount", 0):
                continue
            try:
                outcome = await ReconciliationService(db).process(txn_id)
                await db.commit()
            except Exception:  # noqa: BLE001 - keep the row for the next run
                await db.rollback()
                log.exception("bank_reconcile_failed", bank_transaction_id=str(txn_id))
                out["failed"] += 1
                continue
            if outcome == "deferred":
                out["deferred"] += 1
            elif outcome != "skipped":
                out["processed"] += 1
    return out
