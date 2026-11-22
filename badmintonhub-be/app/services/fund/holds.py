"""Session holds (F05 BR-05-20…22) as seen from the sessions module.

Holds only apply once the club's fund is in use (bank account linked): before that there is
no balance to commit against and session creation must not be blocked."""

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Session
from app.services.fund.ledger import LedgerService


async def sync_session_hold(
    db: AsyncSession, s: Session, amount: int, *, strict: bool = True
) -> None:
    """Make the session's active hold equal ``amount`` (0 releases it)."""
    if s.club_id is None:
        return
    ledger = LedgerService(db)
    fund = await ledger.fund_of_club(s.club_id, lock=True)
    if fund.bank_linked_at is None and amount > 0:
        return
    await ledger.replace_session_hold(fund, s.id, amount, strict=strict)
