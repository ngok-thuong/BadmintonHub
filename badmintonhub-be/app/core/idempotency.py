"""``Idempotency-Key`` support (API-CONVENTIONS §4, DATABASE §4).

Usage inside a router (after authentication)::

    idem = await Idempotency.begin(db, user_id, key, request, body)
    if idem.replay is not None:
        return idem.replay
    result = await svc.do_something(...)
    await idem.store(201, result)          # same transaction as the business write
    await db.commit()
"""

import hashlib
import json
import uuid
from dataclasses import dataclass
from typing import Any

from fastapi import Request
from fastapi.encoders import jsonable_encoder
from fastapi.responses import JSONResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.models.infra import IdempotencyKey


def request_hash(body: Any) -> bytes:
    canonical = json.dumps(jsonable_encoder(body), sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode()).digest()


@dataclass
class Idempotency:
    db: AsyncSession
    row: IdempotencyKey | None
    replay: JSONResponse | None = None

    @classmethod
    async def begin(
        cls,
        db: AsyncSession,
        user_id: uuid.UUID,
        key: str | None,
        request: Request,
        body: Any,
        *,
        required: bool = True,
    ) -> "Idempotency":
        if not key:
            if required:
                raise AppError(422, "IDEMPOTENCY_KEY_REQUIRED", "Thiếu header Idempotency-Key.")
            return cls(db, None)
        if len(key) > 64:
            raise AppError(422, "VALIDATION_ERROR", "Idempotency-Key quá dài.")
        h = request_hash(body)
        existing = await db.scalar(
            select(IdempotencyKey)
            .where(IdempotencyKey.user_id == user_id, IdempotencyKey.key == key)
            .with_for_update()
        )
        if existing is not None and existing.expires_at > utcnow():
            if existing.request_hash != h or existing.path != request.url.path:
                raise AppError(
                    422,
                    "IDEMPOTENCY_MISMATCH",
                    "Idempotency-Key đã được dùng cho một yêu cầu khác.",
                )
            if existing.status_code is not None:
                return cls(
                    db,
                    existing,
                    JSONResponse(existing.response, status_code=existing.status_code),
                )
            raise AppError(409, "IDEMPOTENCY_IN_PROGRESS", "Yêu cầu đang được xử lý.")
        if existing is not None:
            await db.delete(existing)
            await db.flush()
        row = IdempotencyKey(
            user_id=user_id,
            key=key,
            method=request.method,
            path=request.url.path,
            request_hash=h,
        )
        db.add(row)
        await db.flush()
        return cls(db, row)

    async def store(self, status_code: int, response: Any) -> None:
        if self.row is None:
            return
        self.row.status_code = status_code
        self.row.response = jsonable_encoder(response)
        await self.db.flush()
