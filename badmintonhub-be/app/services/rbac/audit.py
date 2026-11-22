"""AuditService (F04 §4.4, BR-04-18/19): append-only, hash-chained per club.

``record`` adds the row to the caller's transaction; the ``audit_chain`` trigger assigns
``seq`` / ``prev_hash`` / ``hash`` under ``pg_advisory_xact_lock(club_id)``, so a failing audit
insert rolls back the business change too.
"""

import uuid
from dataclasses import dataclass
from typing import Any

from fastapi.encoders import jsonable_encoder
from sqlalchemy import func, select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import AuditLog


@dataclass
class AuditActor:
    user_id: uuid.UUID | None
    ip: str | None = None
    device: str | None = None
    auth_method: str = "none"  # biometric+otp | biometric | otp | system | none
    step_up_id: uuid.UUID | None = None


SYSTEM = AuditActor(None, auth_method="system")


def _json(v: Any) -> Any:
    return jsonable_encoder(v) if v is not None else None


class AuditService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def record(
        self,
        club_id: uuid.UUID,
        actor: AuditActor,
        action: str,
        target_type: str,
        target_id: uuid.UUID | None,
        before: dict[str, Any] | None = None,
        after: dict[str, Any] | None = None,
    ) -> AuditLog:
        row = AuditLog(
            club_id=club_id,
            actor_id=actor.user_id,
            action=action,
            target_type=target_type,
            target_id=target_id,
            before=_json(before),
            after=_json(after),
            auth_method=actor.auth_method,
            device=(actor.device or "")[:120] or None,
            ip=actor.ip,
            step_up_id=actor.step_up_id,
        )
        self.db.add(row)
        await self.db.flush()
        return row

    async def verify(self, club_id: uuid.UUID, to_seq: int | None = None) -> dict[str, Any]:
        """Recomputes the chain in SQL with the same formula as the trigger."""
        rows = await self.db.execute(
            text(
                """
                SELECT seq, hash = digest(prev_hash || convert_to(jsonb_build_object(
                  'id', id, 'club_id', club_id, 'seq', seq, 'actor_id', actor_id,
                  'action', action, 'target_type', target_type, 'target_id', target_id,
                  'before', before, 'after', after, 'auth_method', auth_method,
                  'step_up_id', step_up_id, 'created_at', created_at)::text, 'UTF8'), 'sha256')
                  AS ok,
                  prev_hash = COALESCE(
                    lag(hash) OVER (ORDER BY seq), decode(repeat('00', 32), 'hex')
                  ) AS linked
                FROM audit_logs WHERE club_id = :club
                  AND (CAST(:to_seq AS bigint) IS NULL OR seq <= CAST(:to_seq AS bigint))
                ORDER BY seq
                """
            ).bindparams(club=club_id, to_seq=to_seq)
        )
        checked = 0
        for seq, ok, linked in rows.all():
            checked += 1
            if not (ok and linked):
                return {"valid": False, "checked": checked, "broken_at_seq": seq}
        return {"valid": True, "checked": checked, "broken_at_seq": None}

    async def count(self, club_id: uuid.UUID) -> int:
        return int(
            await self.db.scalar(select(func.count()).where(AuditLog.club_id == club_id)) or 0
        )
