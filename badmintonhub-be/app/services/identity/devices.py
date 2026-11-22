"""Devices & push tokens (BR-01-26, BR-01-27)."""

import uuid
from dataclasses import dataclass

from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.events import publish
from app.models import Device


@dataclass
class DeviceInfo:
    installation_id: uuid.UUID
    platform: str
    app_version: str | None = None
    push_token: str | None = None
    timezone: str | None = None
    locale: str | None = None


class DeviceService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def upsert(self, user_id: uuid.UUID, info: DeviceInfo) -> tuple[Device, bool]:
        """Returns (device, is_new_for_user). A push token belongs to exactly one device/user:
        it is moved off any other row first."""
        dev = await self.db.scalar(
            select(Device).where(Device.installation_id == info.installation_id).with_for_update()
        )
        new_for_user = dev is None or dev.user_id != user_id
        if info.push_token:
            await self.db.execute(
                update(Device)
                .where(
                    Device.push_token == info.push_token,
                    Device.installation_id != info.installation_id,
                )
                .values(push_token=None)
                .execution_options(synchronize_session=False)
            )
        if dev is None:
            dev = Device(installation_id=info.installation_id, platform=info.platform)
            self.db.add(dev)
        elif dev.user_id is not None and dev.user_id != user_id:
            # Another user signs in on a shared phone: the old user's token must not follow.
            dev.push_token = None
            publish(
                self.db,
                "device.push_token_changed",
                "user",
                dev.user_id,
                {"device_id": str(dev.id)},
            )
        dev.user_id = user_id
        dev.platform = info.platform
        dev.last_active_at = utcnow()
        for f in ("app_version", "timezone", "locale"):
            v = getattr(info, f)
            if v is not None:
                setattr(dev, f, v)
        if info.push_token is not None:
            if dev.push_token != info.push_token:
                publish(
                    self.db,
                    "device.push_token_changed",
                    "user",
                    user_id,
                    {"device_id": str(dev.id)},
                )
            dev.push_token = info.push_token
        await self.db.flush()
        if new_for_user:
            publish(
                self.db,
                "device.registered",
                "user",
                user_id,
                {"device_id": str(dev.id), "platform": dev.platform},
            )
        return dev, new_for_user

    async def has_other_devices(self, user_id: uuid.UUID, except_id: uuid.UUID) -> bool:
        return (
            await self.db.scalar(
                select(Device.id).where(Device.user_id == user_id, Device.id != except_id).limit(1)
            )
        ) is not None

    async def clear_push(self, device_ids: list[uuid.UUID]) -> None:
        if device_ids:
            await self.db.execute(
                update(Device)
                .where(Device.id.in_(device_ids))
                .values(push_token=None)
                .execution_options(synchronize_session=False)
            )
