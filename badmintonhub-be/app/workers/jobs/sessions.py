"""Session jobs (ASYNC-INTEGRATIONS §1, F05 BR-05-04/06/26, F10 BR-10-04).

Every job is idempotent: it only moves rows that are still in the "before" state, so running it
twice (or two workers at once) changes nothing the second time. ``now`` / ``today`` are
injectable for tests.
"""

from datetime import date, datetime, timedelta

from sqlalchemy import or_, select, text, update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.core.events import publish
from app.models import Invite, Session, SessionSeries
from app.services.sessions.rules import MATERIALIZE_DAYS, local_date
from app.services.sessions.service import SessionService

BATCH = 200


async def close_registration(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> int:
    """BR-05-06: open/full → closed once ``registration_closes_at`` has passed."""
    now = now or utcnow()
    async with sm() as db:
        rows = list(
            (
                await db.scalars(
                    select(Session)
                    .where(
                        Session.status.in_(("open", "full")),
                        Session.registration_closes_at <= now,
                        Session.start_at > now,
                    )
                    .limit(BATCH)
                    .with_for_update(skip_locked=True)
                )
            ).all()
        )
        for s in rows:
            s.status = "closed"
            publish(db, "session.status_changed", "session", s.id, {"status": "closed"})
        await db.commit()
        return len(rows)


async def advance_sessions(
    sm: async_sessionmaker[AsyncSession], now: datetime | None = None
) -> dict[str, int]:
    """BR-05-06: → ongoing at ``start_at``, → finished at ``end_at`` (with BR-05-26 no-shows)."""
    now = now or utcnow()
    out = {"ongoing": 0, "finished": 0, "no_show": 0}
    async with sm() as db:
        started = list(
            (
                await db.scalars(
                    select(Session)
                    .where(
                        Session.status.in_(("open", "full", "closed")),
                        Session.start_at <= now,
                        Session.end_at > now,
                    )
                    .limit(BATCH)
                    .with_for_update(skip_locked=True)
                )
            ).all()
        )
        for s in started:
            s.status = "ongoing"
            publish(db, "session.status_changed", "session", s.id, {"status": "ongoing"})
        out["ongoing"] = len(started)
        ended = list(
            (
                await db.scalars(
                    select(Session)
                    .where(
                        Session.status.in_(("open", "full", "closed", "ongoing")),
                        Session.end_at <= now,
                    )
                    .limit(BATCH)
                    .with_for_update(skip_locked=True)
                )
            ).all()
        )
        svc = SessionService(db)
        for s in ended:
            out["no_show"] += await svc.mark_finished(s, now)
        out["finished"] = len(ended)
        await db.commit()
    return out


async def mark_no_show(sm: async_sessionmaker[AsyncSession], now: datetime | None = None) -> int:
    """BR-05-26 safety net: ``registered`` rows of sessions already finished become no_show
    (e.g. a BCM re-opened someone after the end)."""
    now = now or utcnow()
    async with sm() as db:
        res = await db.execute(
            text(
                """
                UPDATE session_registrations r SET status = 'no_show'
                FROM sessions s
                WHERE r.session_id = s.id AND r.status = 'registered'
                  AND s.status = 'finished' AND s.end_at <= :now
                """
            ).bindparams(now=now)
        )
        await db.commit()
        return int(getattr(res, "rowcount", 0) or 0)


async def materialize_series(
    sm: async_sessionmaker[AsyncSession], today: date | None = None, now: datetime | None = None
) -> int:
    """BR-05-04: keep 4 weeks of occurrences ahead for every live series."""
    now = now or utcnow()
    today = today or local_date(now)
    horizon = today + timedelta(days=MATERIALIZE_DAYS - 1)
    created = 0
    async with sm() as db:
        ids = list(
            (
                await db.scalars(
                    select(SessionSeries.id).where(
                        or_(SessionSeries.until.is_(None), SessionSeries.until >= today),
                        or_(
                            SessionSeries.materialized_until.is_(None),
                            SessionSeries.materialized_until < horizon,
                        ),
                    )
                )
            ).all()
        )
    for sid in ids:
        async with sm() as db:
            # One series at a time, never twice concurrently (ASYNC-INTEGRATIONS §1).
            await db.execute(
                text("SELECT pg_advisory_xact_lock(hashtext(:k))").bindparams(k=f"series:{sid}")
            )
            series = await db.get(SessionSeries, sid, populate_existing=True)
            if series is None:
                continue
            created += len(await SessionService(db).materialize(series, horizon, now=now))
            await db.commit()
    return created


async def expire_invites(sm: async_sessionmaker[AsyncSession], now: datetime | None = None) -> int:
    """BR-10-04: codes of cancelled / finished sessions stop working right away (the status is
    otherwise derived from ``expires_at`` / ``revoked_at``, F10 §5.1)."""
    now = now or utcnow()
    async with sm() as db:
        closed = select(Session.id).where(Session.status.in_(("cancelled", "finished", "settled")))
        res = await db.execute(
            update(Invite)
            .where(
                Invite.target_type == "session",
                Invite.target_id.in_(closed),
                Invite.revoked_at.is_(None),
                or_(Invite.expires_at.is_(None), Invite.expires_at > now),
            )
            .values(expires_at=now)
            .execution_options(synchronize_session=False)
        )
        await db.commit()
        return int(getattr(res, "rowcount", 0) or 0)
