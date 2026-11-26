"""Async engine, session factory, declarative base (docs/backend/DATABASE.md §2)."""

import uuid
from collections.abc import AsyncGenerator
from datetime import UTC, datetime
from typing import Any, cast

import uuid_utils
from sqlalchemy import DateTime, MetaData, func
from sqlalchemy.engine import Dialect
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column
from sqlalchemy.types import TypeDecorator

from app.core import permission_cache
from app.core.config import settings
from app.core.errors import AppError


class AppSession(AsyncSession):
    """AsyncSession that invalidates the permission cache around COMMIT, inside the caller's
    request (app/core/permission_cache.py): tokens are bumped before and right after it."""

    def __init__(self, *args: Any, **kwargs: Any) -> None:
        super().__init__(*args, **kwargs)
        permission_cache.mark_app_session(self.sync_session)

    async def commit(self) -> None:
        await self.flush()  # surface every pending change before the first bump
        await permission_cache.before_commit(self.sync_session)
        await super().commit()
        await permission_cache.after_commit(self.sync_session)

    async def close(self) -> None:
        # Commits that bypassed ``commit()`` (e.g. ``async with session.begin()``) still bump
        # here; leftovers of a rolled-back transaction only cost a few cache misses.
        await super().close()
        await permission_cache.after_commit(self.sync_session)


engine = create_async_engine(settings.database_url, echo=False, pool_pre_ping=True)
# Typed as the base class: jobs and services take ``async_sessionmaker[AsyncSession]``.
SessionLocal = cast(
    "async_sessionmaker[AsyncSession]",
    async_sessionmaker(engine, class_=AppSession, expire_on_commit=False),
)


def new_id() -> uuid.UUID:
    """UUIDv7 (time-ordered) generated app-side (ERD §0)."""
    return uuid.UUID(bytes=uuid_utils.uuid7().bytes)


def utcnow() -> datetime:
    return datetime.now(UTC)


class UTCDateTime(TypeDecorator[datetime]):
    """timestamptz that always round-trips as an aware UTC datetime."""

    impl = DateTime(timezone=True)
    cache_ok = True

    def process_bind_param(self, value: datetime | None, dialect: Dialect) -> datetime | None:
        if value is not None and value.tzinfo is None:
            raise ValueError("naive datetime not allowed")
        return value.astimezone(UTC) if value is not None else None

    def process_result_value(self, value: datetime | None, dialect: Dialect) -> datetime | None:
        if value is None:
            return None
        return value.replace(tzinfo=UTC) if value.tzinfo is None else value.astimezone(UTC)


NAMING = {
    "ix": "ix_%(column_0_label)s",
    "uq": "uq_%(table_name)s_%(column_0_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "pk": "pk_%(table_name)s",
}


class Base(DeclarativeBase):
    """Base class for all ORM models."""

    metadata = MetaData(naming_convention=NAMING)


class Timestamped:
    """created_at / updated_at (ERD §0; DB trigger set_updated_at keeps updated_at honest)."""

    created_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, server_default=func.now()
    )
    updated_at: Mapped[datetime] = mapped_column(
        UTCDateTime, default=utcnow, onupdate=utcnow, server_default=func.now()
    )


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """One session per request. Routers commit on success; an AppError raised with
    ``persist=True`` (e.g. a wrong OTP that must count as an attempt) is committed too."""
    async with SessionLocal() as session:
        try:
            yield session
        except AppError as e:
            if e.persist:
                await session.commit()
            raise
