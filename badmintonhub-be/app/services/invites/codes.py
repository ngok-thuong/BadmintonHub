"""Invite codes (BR-10-01): 6 chars from a 32-symbol alphabet, CSPRNG, unique forever (I-10)."""

import re
import secrets
import uuid
from datetime import date, datetime

from sqlalchemy import or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.models import Invite, Session
from app.services.sessions.rules import local_date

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


# ------------------------------------------------------------ session codes (F10 BR-10-04/09)
def session_invite_expiry(s: Session) -> datetime:
    """BR-10-04: a session code expires at ``registration_closes_at``, else at ``start_at``."""
    return s.registration_closes_at or s.start_at


async def create_session_invite(
    db: AsyncSession, s: Session, created_by: uuid.UUID | None
) -> Invite:
    """The code created with every session; settings are copied from the session (BR-10-09)."""
    return await create_invite(
        db,
        target_type="session",
        target_id=s.id,
        created_by=created_by,
        expires_at=session_invite_expiry(s),
        requires_approval=s.guests_need_approval,
        audience=s.audience,
        occurrence_date=s.occurrence_date or local_date(s.start_at),
        elo_min=s.elo_min,
        elo_max=s.elo_max,
    )


async def sync_session_invites(db: AsyncSession, s: Session) -> None:
    """Write-through of session settings into its live codes (BR-10-09, Q-10-01)."""
    await db.execute(
        update(Invite)
        .where(
            Invite.target_type == "session",
            Invite.target_id == s.id,
            Invite.revoked_at.is_(None),
        )
        .values(
            audience=s.audience,
            elo_min=s.elo_min,
            elo_max=s.elo_max,
            requires_approval=s.guests_need_approval,
            expires_at=session_invite_expiry(s),
        )
        .execution_options(synchronize_session=False)
    )


async def revoke_target_invites(db: AsyncSession, target_type: str, target_id: uuid.UUID) -> int:
    res = await db.execute(
        update(Invite)
        .where(
            Invite.target_type == target_type,
            Invite.target_id == target_id,
            Invite.revoked_at.is_(None),
        )
        .values(revoked_at=utcnow())
        .execution_options(synchronize_session=False)
    )
    return int(getattr(res, "rowcount", 0) or 0)


async def expire_target_invites(db: AsyncSession, target_id: uuid.UUID) -> int:
    """Session finished: its codes stop working now (BR-10-04) without looking revoked."""
    now = utcnow()
    res = await db.execute(
        update(Invite)
        .where(
            Invite.target_type == "session",
            Invite.target_id == target_id,
            Invite.revoked_at.is_(None),
            or_(Invite.expires_at.is_(None), Invite.expires_at > now),
        )
        .values(expires_at=now)
        .execution_options(synchronize_session=False)
    )
    return int(getattr(res, "rowcount", 0) or 0)
