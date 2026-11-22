"""Slot / waitlist primitives (F05 BR-05-07…09, I-04). Every function expects the caller to
hold ``SELECT … FOR UPDATE`` on the session row (``lock_session``) for the whole transaction."""

import uuid
from collections import Counter
from datetime import datetime

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.events import publish
from app.models import ClubMember, Session, SessionRegistration
from app.services.rating.service import RatingService
from app.services.sessions.rules import HOLDER_STATUSES, PROMOTION_STOP_BEFORE


async def lock_session(db: AsyncSession, session_id: uuid.UUID) -> Session | None:
    # populate_existing: a row already in the identity map must be re-read under the lock.
    return await db.scalar(
        select(Session)
        .where(Session.id == session_id)
        .with_for_update()
        .execution_options(populate_existing=True)
    )


async def status_counts(db: AsyncSession, session_id: uuid.UUID) -> Counter[str]:
    rows = await db.execute(
        select(SessionRegistration.status, func.count())
        .where(SessionRegistration.session_id == session_id)
        .group_by(SessionRegistration.status)
    )
    return Counter({st: int(n) for st, n in rows.all()})


async def holders(db: AsyncSession, session_id: uuid.UUID) -> int:
    c = await status_counts(db, session_id)
    return sum(c[s] for s in HOLDER_STATUSES)


async def free_slot(db: AsyncSession, s: Session) -> int | None:
    """Lowest free ``slot_no`` in 1…capacity (BR-05-07)."""
    taken = set(
        (
            await db.scalars(
                select(SessionRegistration.slot_no).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.status.in_(HOLDER_STATUSES),
                )
            )
        ).all()
    )
    for n in range(1, s.capacity + 1):
        if n not in taken:
            return n
    return None


async def waitlist(db: AsyncSession, session_id: uuid.UUID) -> list[SessionRegistration]:
    return list(
        (
            await db.scalars(
                select(SessionRegistration)
                .where(
                    SessionRegistration.session_id == session_id,
                    SessionRegistration.status == "waitlisted",
                )
                .order_by(SessionRegistration.waitlist_pos, SessionRegistration.created_at)
            )
        ).all()
    )


async def compact_waitlist(db: AsyncSession, session_id: uuid.UUID) -> None:
    """BR-05-08: positions stay contiguous from 1."""
    for i, r in enumerate(await waitlist(db, session_id), start=1):
        if r.waitlist_pos != i:
            r.waitlist_pos = i
    await db.flush()


async def refresh_status(db: AsyncSession, s: Session) -> None:
    """open ⇄ full is derived from the slots (BR-05-06)."""
    if s.status in ("open", "full"):
        s.status = "full" if await holders(db, s.id) >= s.capacity else "open"
        await db.flush()


async def still_eligible(db: AsyncSession, s: Session, r: SessionRegistration) -> str | None:
    """Re-check debt and Elo before promoting (UC-05-06 step 1). Returns the reason if not."""
    if r.user_id is None or s.club_id is None:
        return None
    m = await db.scalar(
        select(ClubMember).where(ClubMember.club_id == s.club_id, ClubMember.user_id == r.user_id)
    )
    if m is not None and m.status == "active":
        return "Bạn đang bị hạn chế do còn nợ quỹ." if m.standing == "restricted" else None
    if m is not None and m.status == "banned":
        return "Bạn không thể tham gia CLB này."
    if s.elo_min is not None or s.elo_max is not None:
        pr = await RatingService(db).current_rating(r.user_id)
        rating = pr.rating if pr else None
        if rating is None or not (
            (s.elo_min is None or rating >= s.elo_min)
            and (s.elo_max is None or rating <= s.elo_max)
        ):
            return "Elo của bạn không còn nằm trong khoảng của buổi."
    return None


async def promote(db: AsyncSession, s: Session, now: datetime) -> list[SessionRegistration]:
    """Fill free slots from the head of the waitlist (BR-05-08/09). No promotion from
    ``start_at − 30′``; slots left after that are filled by hand (UC-05-12)."""
    promoted: list[SessionRegistration] = []
    if s.status not in ("open", "full", "closed") or now >= s.start_at - PROMOTION_STOP_BEFORE:
        return promoted
    await db.flush()
    while True:
        slot = await free_slot(db, s)
        if slot is None:
            break
        queue = await waitlist(db, s.id)
        if not queue:
            break
        head = queue[0]
        reason = await still_eligible(db, s, head)
        head.waitlist_pos = None
        if reason is not None:  # A1: skip, cancel with the reason, look at the next one
            head.status = "cancelled"
            head.cancelled_at = now
            head.cancel_fee_waived = True
            head.cancel_reason = reason
            await db.flush()
            publish(
                db,
                "session.waitlist_skipped",
                "session",
                s.id,
                {"registration_id": str(head.id), "user_id": str(head.user_id), "reason": reason},
            )
            continue
        head.status = "registered"
        head.slot_no = slot
        head.promoted_at = now
        await db.flush()
        promoted.append(head)
        publish(
            db,
            "session.waitlist_promoted",
            "session",
            s.id,
            {"registration_id": str(head.id), "user_id": str(head.user_id), "slot_no": slot},
        )
    await compact_waitlist(db, s.id)
    await refresh_status(db, s)
    return promoted
