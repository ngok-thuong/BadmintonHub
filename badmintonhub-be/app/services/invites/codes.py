"""Invite codes (BR-10-01): 6 chars from a 32-symbol alphabet, CSPRNG, unique forever (I-10)."""

import re
import secrets
import uuid
from datetime import date, datetime

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import Invite

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
CODE_LEN = 6
_CODE_RE = re.compile(rf"^[{ALPHABET}]{{{CODE_LEN}}}$")


def normalize_code(raw: str) -> str:
    """BR-10-19: drop spaces and dashes, upper-case."""
    return re.sub(r"[\s\-]", "", raw or "").upper()


def is_valid_code(code: str) -> bool:
    return bool(_CODE_RE.match(code))


def random_code() -> str:
    return "".join(secrets.choice(ALPHABET) for _ in range(CODE_LEN))


async def unique_code(db: AsyncSession) -> str:
    for _ in range(5):
        c = random_code()
        if await db.scalar(select(Invite.id).where(Invite.code == c)) is None:
            return c
    raise AppError(500, "INVITE_CODE_EXHAUSTED", "Không tạo được mã mời, vui lòng thử lại.")


async def create_invite(
    db: AsyncSession,
    *,
    target_type: str,
    target_id: uuid.UUID,
    created_by: uuid.UUID | None,
    expires_at: datetime | None,
    requires_approval: bool = False,
    audience: str | None = None,
    occurrence_date: date | None = None,
    elo_min: int | None = None,
    elo_max: int | None = None,
    max_uses: int | None = None,
) -> Invite:
    inv = Invite(
        code=await unique_code(db),
        target_type=target_type,
        target_id=target_id,
        created_by=created_by,
        expires_at=expires_at,
        requires_approval=requires_approval,
        audience=audience,
        occurrence_date=occurrence_date,
        elo_min=elo_min,
        elo_max=elo_max,
        max_uses=max_uses,
    )
    db.add(inv)
    await db.flush()
    return inv
