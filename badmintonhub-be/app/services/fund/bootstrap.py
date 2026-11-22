"""A fund for every club (BR-03-05): created with the club, bank account linked later."""

import re
import unicodedata

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Club, Fund


def default_prefix(monogram: str | None) -> str:
    """Transfer-content prefix from the club monogram ("SQ7" → "SQ7"); "BH…" when too short."""
    plain = unicodedata.normalize("NFKD", (monogram or "").replace("Đ", "D").replace("đ", "d"))
    p = re.sub(r"[^A-Z0-9]", "", plain.encode("ascii", "ignore").decode().upper())
    return p[:6] if len(p) >= 2 else ("BH" + p)[:6]


async def create_fund(db: AsyncSession, club: Club) -> Fund:
    f = Fund(club_id=club.id, transfer_prefix=default_prefix(club.monogram))
    db.add(f)
    await db.flush()
    return f
