"""Opaque cursor pagination (API-CONVENTIONS §3): cursor = base64(json([sort_key, id]))."""

import base64
import json
from typing import Annotated, Any

from fastapi import Query
from pydantic import BaseModel

from app.core.errors import AppError


class Page[T](BaseModel):
    items: list[T]
    next_cursor: str | None = None


class PageParams(BaseModel):
    limit: int = 20
    cursor: str | None = None


def page_params(
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    cursor: Annotated[str | None, Query(max_length=512)] = None,
) -> PageParams:
    return PageParams(limit=limit, cursor=cursor)


def encode_cursor(sort_key: Any, id_: Any) -> str:
    raw = json.dumps([str(sort_key), str(id_)], separators=(",", ":")).encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def decode_cursor(cursor: str) -> tuple[str, str]:
    try:
        pad = "=" * (-len(cursor) % 4)
        sort_key, id_ = json.loads(base64.urlsafe_b64decode(cursor + pad))
        return str(sort_key), str(id_)
    except (ValueError, TypeError):
        raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
