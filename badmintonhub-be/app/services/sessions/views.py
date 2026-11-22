"""Read-model helpers shared by the session and invite services (no business decisions)."""

import uuid
from collections.abc import Sequence

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import PlayerProfile, PlayerRating, SessionRegistration
from app.schemas.session import RegistrationOut
from app.services.rating.service import RatingService


async def ratings_of(db: AsyncSession, user_ids: Sequence[uuid.UUID]) -> dict[uuid.UUID, int]:
    if not user_ids:
        return {}
    season = await RatingService(db).current_season()
    rows = await db.execute(
        select(PlayerRating.user_id, PlayerRating.rating).where(
            PlayerRating.season_id == season.id, PlayerRating.user_id.in_(list(user_ids))
        )
    )
    return {u: int(r) for u, r in rows.all()}


async def registration_outs(
    db: AsyncSession, regs: Sequence[SessionRegistration], *, show_full: bool
) -> list[RegistrationOut]:
    """BR-05-14: viewers outside the club only get display name + Elo, never phone/full name."""
    uids = list({r.user_id for r in regs if r.user_id is not None})
    profiles: dict[uuid.UUID, PlayerProfile] = {}
    if uids:
        profiles = {
            p.user_id: p
            for p in (
                await db.scalars(select(PlayerProfile).where(PlayerProfile.user_id.in_(uids)))
            ).all()
        }
    ratings = await ratings_of(db, uids)
    out: list[RegistrationOut] = []
    for r in regs:
        p = profiles.get(r.user_id) if r.user_id else None
        out.append(
            RegistrationOut(
                id=r.id,
                session_id=r.session_id,
                user_id=r.user_id,
                display_name=(p.display_name or p.full_name) if p else r.guest_name,
                full_name=(p.full_name if p else r.guest_name) if show_full else None,
                avatar_key=p.avatar_key if p else None,
                rating=ratings.get(r.user_id) if r.user_id else None,
                guest_name=r.guest_name,
                is_guest=r.is_guest,
                status=r.status,
                slot_no=r.slot_no,
                waitlist_pos=r.waitlist_pos,
                source=r.source,
                checked_in_at=r.checked_in_at,
                check_in_method=r.check_in_method,
                cancelled_at=r.cancelled_at,
                cancel_fee_waived=r.cancel_fee_waived,
                promoted_at=r.promoted_at,
                created_at=r.created_at,
            )
        )
    return out


async def registration_out(
    db: AsyncSession, r: SessionRegistration, *, show_full: bool = True
) -> RegistrationOut:
    return (await registration_outs(db, [r], show_full=show_full))[0]
