"""Notification centre REST (F11 §7): list, unread count, read, read-all, delete, quiet hours.
Realtime (WebSocket ``user:{id}``) is pushed after each change so other devices stay in sync."""

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Response, status

from app.core import realtime
from app.core.deps import DbSession, Onboarded, RedisDep
from app.core.pagination import Page, PageParams, page_params
from app.schemas.me import QuietHours, QuietHoursPatch
from app.schemas.notification import (
    NotificationFilter,
    NotificationOut,
    ReadAllIn,
    ReadAllOut,
    UnreadCountOut,
)
from app.services.notifications.service import NotificationService
from app.services.notifications.settings import QuietHoursService

router = APIRouter(tags=["notifications"])
Paging = Annotated[PageParams, Depends(page_params)]


async def _push_unread(redis: RedisDep, svc: NotificationService, user_id: uuid.UUID) -> None:
    counts = await svc.unread_count(user_id)
    await realtime.publish(
        realtime.user_channel(user_id), "unread_count", counts.model_dump(), redis=redis
    )


@router.get("/me/notifications", response_model=Page[NotificationOut])
async def list_notifications(
    auth: Onboarded,
    db: DbSession,
    page: Paging,
    filter: NotificationFilter = "all",  # noqa: A002 - public query name (F11 §7)
    club_id: Annotated[uuid.UUID | None, Query()] = None,
) -> Page[NotificationOut]:
    return await NotificationService(db).page(auth.user.id, filter, club_id, page)


@router.get("/me/notifications/unread-count", response_model=UnreadCountOut)
async def unread_count(auth: Onboarded, db: DbSession) -> UnreadCountOut:
    return await NotificationService(db).unread_count(auth.user.id)


@router.get("/me/notifications/quiet-hours", response_model=QuietHours)
async def get_quiet_hours(auth: Onboarded, db: DbSession) -> QuietHours:
    out = await QuietHoursService(db).get(auth.user.id)
    await db.commit()  # settings row may be created lazily
    return out


@router.put("/me/notifications/quiet-hours", response_model=QuietHours)
async def put_quiet_hours(body: QuietHoursPatch, auth: Onboarded, db: DbSession) -> QuietHours:
    out = await QuietHoursService(db).update(auth.user.id, body.model_dump(exclude_none=True))
    await db.commit()
    return out


@router.post("/me/notifications:read-all", response_model=ReadAllOut)
async def read_all(body: ReadAllIn, auth: Onboarded, db: DbSession, redis: RedisDep) -> ReadAllOut:
    svc = NotificationService(db)
    ids = await svc.read_all(auth.user.id, body.filter, body.before)
    unread = await svc.unread_count(auth.user.id)
    await db.commit()
    if ids:
        await realtime.publish(
            realtime.user_channel(auth.user.id),
            "notification.updated",
            {"ids": [str(i) for i in ids], "read": True},
            redis=redis,
        )
        await realtime.publish(
            realtime.user_channel(auth.user.id), "unread_count", unread.model_dump(), redis=redis
        )
    return ReadAllOut(updated=len(ids), unread=unread)


@router.post("/me/notifications/{notification_id}:read", response_model=NotificationOut)
async def mark_read(
    notification_id: uuid.UUID, auth: Onboarded, db: DbSession, redis: RedisDep
) -> NotificationOut:
    svc = NotificationService(db)
    was_unread = (await svc.get(auth.user.id, notification_id)).read_at is None
    n = await svc.mark_read(auth.user.id, notification_id)
    out = NotificationOut.model_validate(n)
    await db.commit()
    if was_unread:
        await realtime.publish(
            realtime.user_channel(auth.user.id),
            "notification.updated",
            {"ids": [str(n.id)], "read": True},
            redis=redis,
        )
        await _push_unread(redis, svc, auth.user.id)
    return out


@router.delete("/me/notifications/{notification_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_notification(
    notification_id: uuid.UUID, auth: Onboarded, db: DbSession, redis: RedisDep
) -> Response:
    svc = NotificationService(db)
    await svc.delete(auth.user.id, notification_id)
    await db.commit()
    await _push_unread(redis, svc, auth.user.id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
