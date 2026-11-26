"""PushDispatcher (MODULES M12): decides and sends the push of notifications that are due.

A notification waits for its push while ``pushed_at IS NULL AND push_due_at IS NOT NULL``. Each
pass decides per notification: skip (category off, already read, no token, rate limit),
defer (every device is in quiet hours, ``push_due_at`` moves to the end of the window) or send
to the devices that may be woken. Settings are read at send time, deferred pushes included
(BR-11-09). Several notifications of one category that piled up during quiet hours leave as one
summary push (BR-11-06). Never raises into callers: the in-app notification already exists.
"""

import uuid
from collections import defaultdict
from datetime import datetime, timedelta

import structlog
from redis.asyncio import Redis
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.db import utcnow
from app.integrations.fcm import PushMessage, PushSender
from app.models import Device, Notification, UserSettings
from app.models.profile import DEFAULT_NOTIFY
from app.services.notifications.settings import in_quiet_hours, quiet_from

log = structlog.get_logger("push")
BATCH = 200
COLLAPSE_WINDOW_S = 600  # BR-11-08: at most 1 push per collapse_key per 10 minutes
NORMAL_PER_DAY = 20  # BR-11-08
SUMMARY_AFTER = timedelta(minutes=30)  # a push this late was held back by quiet hours
PURGE_AFTER = timedelta(days=90)  # BR-11-17


def _always_push(n: Notification) -> bool:
    return n.type.startswith("security_")  # BR-11-09


def quiet_end(q_notify: dict[str, object] | None, tz: str | None, now: datetime) -> datetime:
    """First instant (15-minute grid) after ``now`` that is outside the quiet window."""
    q = quiet_from(q_notify)
    t = now.replace(second=0, microsecond=0)
    for _ in range(96):
        t += timedelta(minutes=15)
        if not in_quiet_hours(q, tz, t):
            return t
    return t


def _message(n: Notification, token: str, device: Device, badge: int) -> PushMessage:
    return PushMessage(
        token=token,
        title=n.title,
        body=n.body,
        data={
            "notification_id": str(n.id),
            "type": n.type,
            "route": str(n.data.get("route", "/notifications")),
        },
        priority="high" if n.priority == "high" else "normal",
        collapse_key=n.collapse_key,
        channel_id=n.category,
        thread_id=f"club:{n.club_id}" if n.club_id else "user",
        badge=min(badge, 99),
        time_sensitive=n.priority == "high",
    )


async def _unread(db: AsyncSession, user_id: uuid.UUID) -> int:
    from sqlalchemy import func

    return int(
        await db.scalar(
            select(func.count()).where(
                Notification.user_id == user_id, Notification.read_at.is_(None)
            )
        )
        or 0
    )


async def _send_all(
    db: AsyncSession, sender: PushSender, msgs: list[tuple[Device, PushMessage]]
) -> bool:
    ok = False
    for dev, msg in msgs:
        res = await sender.send(msg)
        if res.ok:
            ok = True
        elif res.token_dead:
            dev.push_token = None  # BR-11-14
    return ok


async def _rate_ok(redis: Redis, n: Notification, now: datetime) -> bool:
    if n.collapse_key:
        got = await redis.set(
            f"push:ck:{n.user_id}:{n.collapse_key}", "1", nx=True, ex=COLLAPSE_WINDOW_S
        )
        if not got:
            return False
    if n.priority != "high":
        k = f"push:day:{n.user_id}:{now:%Y%m%d}"
        count = int(await redis.incr(k))
        if count == 1:
            await redis.expire(k, 86400)
        if count > NORMAL_PER_DAY:
            return False
    return True


async def dispatch_due(
    sm: async_sessionmaker[AsyncSession],
    sender: PushSender,
    redis: Redis,
    *,
    ids: list[uuid.UUID] | None = None,
    now: datetime | None = None,
) -> dict[str, int]:
    now = now or utcnow()
    out = {"sent": 0, "deferred": 0, "skipped": 0}
    async with sm() as db:
        q = (
            select(Notification)
            .where(
                Notification.pushed_at.is_(None),
                Notification.push_due_at.is_not(None),
                Notification.push_due_at <= now,
            )
            .order_by(Notification.created_at)
            .limit(BATCH)
            .with_for_update(skip_locked=True)
        )
        if ids is not None:
            q = q.where(Notification.id.in_(ids))
        rows = list((await db.scalars(q)).all())
        by_user: dict[uuid.UUID, list[Notification]] = defaultdict(list)
        for n in rows:
            by_user[n.user_id].append(n)
        for user_id, items in by_user.items():
            settings = await db.get(UserSettings, user_id)
            notify = {**DEFAULT_NOTIFY, **(settings.notify if settings else {})}
            devices = list(
                (
                    await db.scalars(
                        select(Device).where(
                            Device.user_id == user_id, Device.push_token.is_not(None)
                        )
                    )
                ).all()
            )
            badge = await _unread(db, user_id)
            q_prefs = quiet_from(notify)
            ready: list[tuple[Notification, list[Device]]] = []
            for n in items:
                if (
                    n.read_at is not None
                    or not devices
                    or (not notify.get(n.category, True) and not _always_push(n))
                ):
                    n.push_due_at = None
                    out["skipped"] += 1
                    continue
                awake = [
                    d
                    for d in devices
                    if n.priority == "high" or not in_quiet_hours(q_prefs, d.timezone, now)
                ]
                if not awake:
                    n.push_due_at = min(quiet_end(notify, d.timezone, now) for d in devices)
                    out["deferred"] += 1
                    continue
                ready.append((n, awake))
            groups: dict[str, list[tuple[Notification, list[Device]]]] = defaultdict(list)
            for n, awake in ready:
                groups[n.category].append((n, awake))
            for cat, grp in groups.items():
                late = [g for g in grp if now - g[0].created_at > SUMMARY_AFTER]
                if len(grp) > 1 and late:
                    summary = Notification(
                        user_id=user_id,
                        category=cat,
                        type="digest",
                        priority="normal",
                        title="Bạn có thông báo mới",
                        body=f"{len(grp)} thông báo mới trong lúc yên lặng.",
                        data={"route": "/notifications"},
                        club_id=None,
                    )
                    summary.id = uuid.uuid4()
                    msgs = [(d, _message(summary, str(d.push_token), d, badge)) for d in grp[0][1]]
                    ok = await _send_all(db, sender, msgs)
                    for n, _ in grp:
                        n.push_due_at = None
                        n.pushed_at = now if ok else None
                    out["sent" if ok else "skipped"] += len(grp)
                    continue
                for n, awake in grp:
                    n.push_due_at = None
                    if not await _rate_ok(redis, n, now):
                        out["skipped"] += 1
                        continue
                    msgs = [(d, _message(n, str(d.push_token), d, badge)) for d in awake]
                    if await _send_all(db, sender, msgs):
                        n.pushed_at = now
                        out["sent"] += 1
                    else:
                        out["skipped"] += 1
        await db.commit()
    return out


async def purge_old(sm: async_sessionmaker[AsyncSession], now: datetime | None = None) -> int:
    """notification_purge (BR-11-17): hard delete after 90 days."""
    from sqlalchemy import delete

    from app.services.notifications.unread import invalidate_unread

    now = now or utcnow()
    async with sm() as db:
        res = await db.execute(
            delete(Notification)
            .where(Notification.created_at < now - PURGE_AFTER)
            .returning(Notification.user_id, Notification.read_at)
        )
        rows = res.all()
        await db.commit()
    # purged unread rows change the cached counts (F11 §6.1)
    await invalidate_unread({u for u, read_at in rows if read_at is None})
    return len(rows)
