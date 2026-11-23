"""Match jobs (ASYNC-INTEGRATIONS §1, F06 BR-06-19).

``match_auto_confirm`` every 10 minutes: matches past ``confirm_deadline_at`` with one team
confirmed and no dispute become ``confirmed`` (Elo applied in the same transaction,
idempotent); matches nobody confirmed raise one ``match.confirm_overdue`` notice for the BCM.
The Elo itself is applied synchronously on confirmation, so no separate ``elo_apply`` job is
needed (re-running ``EloService.apply_match`` is a no-op).
"""

from datetime import datetime

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.services.matches.confirmations import auto_confirm


async def match_auto_confirm(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> dict[str, int]:
    return await auto_confirm(sm, now)
