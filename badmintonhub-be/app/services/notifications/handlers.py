"""Outbox handlers: event -> notifications (+ push) and event -> realtime channels.

Registered at import (``app.workers.jobs.platform`` imports this module). Both run inside the
relay's SAVEPOINT; push and WebSocket delivery wait for the commit (``after_commit``).
"""

import uuid
from typing import Any

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import realtime
from app.core.events import after_commit, subscribe_db
from app.core.redis import redis_client
from app.integrations.fcm import get_push_sender
from app.models import Fund, OutboxEvent, SessionRegistration
from app.schemas.notification import NotificationOut
from app.services.notifications.mapping import Ctx, drafts_for
from app.services.notifications.push import dispatch_due
from app.services.notifications.service import NotificationService
from app.services.notifications.unread import invalidate_unread

Frame = tuple[str, str, dict[str, Any], list[uuid.UUID] | None]


@subscribe_db("*")
async def on_event_notify(ev: OutboxEvent, db: AsyncSession) -> None:
    drafts = await drafts_for(db, ev)
    if not drafts:
        return
    svc = NotificationService(db)
    created = await svc.create(ev.id, drafts)
    if not created:
        return
    frames: list[Frame] = []
    users = {n.user_id for n in created}
    for user_id in users:
        counts = await svc.unread_count(user_id)
        for n in (x for x in created if x.user_id == user_id):
            body = NotificationOut.model_validate(n).model_dump(mode="json")
            ch = realtime.user_channel(user_id)
            if n.id in svc.collapsed:  # BR-11-04: the card is replaced, not added
                data = {"ids": [str(n.id)], "notification": body, "collapsed": True}
                frames.append((ch, "notification.updated", data, None))
            else:
                frames.append((ch, "notification.created", body, None))
        frames.append((realtime.user_channel(user_id), "unread_count", counts.model_dump(), None))
    ids = [n.id for n in created]
    sm = db.info.get("sessionmaker")

    async def _after() -> None:
        await invalidate_unread(users)
        for ch, event, data, only in frames:
            await realtime.publish(ch, event, data, only=only)
        if sm is not None:
            await dispatch_due(sm, get_push_sender(), redis_client(), ids=ids)

    after_commit(db, _after)


# ----------------------------------------------------------------------------- realtime
async def _slots(db: AsyncSession, session_id: uuid.UUID) -> dict[str, Any]:
    from app.models import Session

    s = await db.get(Session, session_id)
    rows = (
        await db.execute(
            select(SessionRegistration.status, func.count())
            .where(SessionRegistration.session_id == session_id)
            .group_by(SessionRegistration.status)
        )
    ).all()
    by = {st: int(n) for st, n in rows}
    return {
        "session_id": str(session_id),
        "status": s.status if s else None,
        "capacity": s.capacity if s else None,
        "registered": by.get("registered", 0) + by.get("checked_in", 0),
        "waitlisted": by.get("waitlisted", 0),
    }


EXPENSE_STATUS = {
    "expense.submitted": "pending",
    "expense.step_approved": "pending",
    "expense.approved": "approved",
    "expense.rejected": "rejected",
    "expense.paid": "paid",
}
SESSION_SLOT_EVENTS = {
    "session.registration.changed",
    "session.waitlist_promoted",
    "session.changed",
    "session.cancelled",
    "session.status_changed",
    "session.created",
}


async def realtime_frames(db: AsyncSession, ev: OutboxEvent) -> list[Frame]:
    t, p = ev.event_type, ev.payload
    if t in SESSION_SLOT_EVENTS:
        return [
            (
                realtime.session_channel(ev.aggregate_id),
                "slots",
                await _slots(db, ev.aggregate_id),
                None,
            )
        ]
    if t.startswith("booking."):  # F07 §7.2
        frames: list[Frame] = []
        for it in p.get("items") or []:
            data = {
                "venue_id": p.get("venue_id"),
                "court_id": it["court_id"],
                "start_at": it["start_at"],
                "end_at": it["end_at"],
                "status": it["status"],
            }
            ch = realtime.venue_availability_channel(p["venue_id"], it["date"])
            frames.append((ch, "availability.changed", data, None))
        return frames
    if t == "session.checked_in":
        data = {"session_id": str(ev.aggregate_id), "user_id": p.get("user_id")}
        return [(realtime.session_channel(ev.aggregate_id), "checkin", data, None)]
    if t == "match.created" and p.get("session_id"):
        data = {"session_id": p["session_id"], "match_id": str(ev.aggregate_id)}
        return [(realtime.session_channel(uuid.UUID(p["session_id"])), "pairing", data, None)]
    if t.startswith("match."):
        ch = realtime.match_channel(ev.aggregate_id)
        base = {"match_id": str(ev.aggregate_id)}
        if t == "match.score_updated":
            return [(ch, "score", {**base, **p}, None)]
        if t == "match.finished":
            return [(ch, "match_end", {**base, "winner_team": p.get("winner_team")}, None)]
        if t == "match.confirmed":
            return [(ch, "confirmed", {**base, "winner_team": p.get("winner_team")}, None)]
        return []
    if t == "payment_intent.updated":
        data = {
            "intent_id": str(ev.aggregate_id),
            "status": p.get("status"),
            "fund_id": p.get("fund_id"),
        }
        return [(realtime.user_channel(p["user_id"]), "payment_intent.updated", data, None)]
    if t.startswith(("fund.", "expense.")):
        club_id = await db.scalar(select(Fund.club_id).where(Fund.id == ev.aggregate_id))
        if club_id is None:
            return []
        ch = realtime.fund_channel(club_id)
        base = {"club_id": str(club_id), "fund_id": str(ev.aggregate_id)}
        if t == "fund.balance_changed":
            return [(ch, "balance_changed", base, None)]
        if t == "fund.topup_matched":
            data = {**base, "intent_id": p.get("intent_id"), "user_id": p.get("user_id")}
            return [(ch, "topup_received", data, None)]
        if t in EXPENSE_STATUS or t == "expense.updated":
            status = EXPENSE_STATUS.get(t) or p.get("status")
            ctx = Ctx(db)
            audience = {*await ctx.users_with(club_id, "fund.expense.approve")}
            for k in ("requested_by", "approver_id"):
                if p.get(k):
                    audience.add(uuid.UUID(p[k]))
            audience.update(uuid.UUID(a) for a in p.get("approver_ids", []))
            data = {**base, "expense_request_id": p.get("expense_request_id"), "status": status}
            return [(ch, "expense_status", data, sorted(audience, key=str))]
    return []


@subscribe_db("*")
async def on_event_realtime(ev: OutboxEvent, db: AsyncSession) -> None:
    frames = await realtime_frames(db, ev)
    if not frames:
        return

    async def _after() -> None:
        for ch, event, data, only in frames:
            await realtime.publish(ch, event, data, only=only)

    after_commit(db, _after)
