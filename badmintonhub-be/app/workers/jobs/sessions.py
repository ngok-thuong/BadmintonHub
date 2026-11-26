"""Session jobs (ASYNC-INTEGRATIONS §1, F05 BR-05-04/06/26, F10 BR-10-04).

Every job is idempotent: it only moves rows that are still in the "before" state, so running it
twice (or two workers at once) changes nothing the second time. ``now`` / ``today`` are
injectable for tests.
"""

import uuid
from datetime import date, datetime, timedelta
from typing import Any

from sqlalchemy import or_, select, text, update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.core.events import publish
from app.models import Device, Invite, Session, SessionRegistration, SessionSeries, UserSettings
from app.services.notifications.settings import reminder_due_at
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


REMIND_STATUSES = ("open", "full", "closed")
REMIND_HOLDING = ("registered", "checked_in")
# Longest possible lead: 240 min, or 21:00 the evening before (BR-11-07) for a session early
# the next morning. Anything starting later than this is not looked at yet.
REMIND_HORIZON = timedelta(hours=24)


async def _remind_prefs(
    db: AsyncSession, user_ids: set[uuid.UUID]
) -> tuple[dict[uuid.UUID, dict[str, Any]], dict[uuid.UUID, str | None]]:
    """notify settings and the time zone of the most recently active device, per user."""
    notify = {
        u: n
        for u, n in (
            await db.execute(
                select(UserSettings.user_id, UserSettings.notify).where(
                    UserSettings.user_id.in_(user_ids)
                )
            )
        ).all()
    }
    tz: dict[uuid.UUID, str | None] = {}
    rows = await db.execute(
        select(Device.user_id, Device.timezone)
        .where(Device.user_id.in_(user_ids))
        .order_by(Device.last_active_at.desc())
    )
    for u, z in rows.all():
        if u is not None:
            tz.setdefault(u, z)
    return notify, tz


async def send_reminders(sm: async_sessionmaker[AsyncSession], now: datetime | None = None) -> int:
    """F05 UC-05-11 / F11 ``session_reminder``: every registration holding a slot of a session
    that is still on gets one reminder at ``start_at - remind_before_min`` (the user's setting,
    F02 BR-02-19; BR-11-07 for quiet hours), never after the start.

    ``session_registrations.reminded_start_at`` records the start time reminded for, so a re-run
    sends nothing (BR-05-28) and a session that moved is reminded again for its new time. The
    job only marks the row and publishes ``session.reminder_due``; the outbox relay turns it into
    the notification (push, realtime, quiet-hour rules) after re-checking the session."""
    now = now or utcnow()
    open_regs = (
        select(SessionRegistration.id, SessionRegistration.user_id, Session.start_at)
        .join(Session, Session.id == SessionRegistration.session_id)
        .where(
            Session.status.in_(REMIND_STATUSES),
            Session.start_at > now,
            Session.start_at <= now + REMIND_HORIZON,
            SessionRegistration.status.in_(REMIND_HOLDING),
            SessionRegistration.user_id.is_not(None),
            SessionRegistration.reminded_start_at.is_distinct_from(Session.start_at),
        )
    )
    async with sm() as db:
        cands = (await db.execute(open_regs)).all()
        if not cands:
            return 0
        notify, tz = await _remind_prefs(db, {u for _, u, _ in cands if u})

        def due(user_id: uuid.UUID, start_at: datetime) -> datetime:
            return reminder_due_at(start_at, notify.get(user_id), tz.get(user_id))

        ready = [rid for rid, u, st in cands if u and due(u, st) <= now]
        if not ready:
            return 0
        rows = (
            await db.execute(
                open_regs.add_columns(SessionRegistration, Session)
                .where(SessionRegistration.id.in_(ready))
                .with_for_update(of=SessionRegistration, skip_locked=True)
            )
        ).all()
        sent = 0
        for *_, reg, s in rows:
            assert reg.user_id is not None
            due_at = due(reg.user_id, s.start_at)
            if due_at > now:
                continue  # the session moved between the two reads
            reg.reminded_start_at = s.start_at
            got_slot = max(reg.created_at, reg.promoted_at or reg.created_at)
            if got_slot > due_at:
                continue  # took the slot after the reminder time: they know, do not nag
            publish(
                db,
                "session.reminder_due",
                "session",
                s.id,
                {
                    "registration_id": str(reg.id),
                    "user_id": str(reg.user_id),
                    "start_at": s.start_at.isoformat(),
                },
            )
            sent += 1
        await db.commit()
        return sent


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
