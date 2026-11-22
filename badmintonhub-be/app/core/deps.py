import uuid
from dataclasses import dataclass
from datetime import UTC, datetime
from typing import Annotated

import jwt
from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import security
from app.core.db import get_db
from app.core.errors import AppError, auth_required
from app.models import AuthSession, User

DbSession = Annotated[AsyncSession, Depends(get_db)]
_bearer = HTTPBearer(auto_error=False)


@dataclass
class CurrentAuth:
    user: User
    session_id: uuid.UUID


async def get_current_auth(
    db: DbSession,
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
) -> CurrentAuth:
    if creds is None:
        raise auth_required()
    try:
        payload = security.decode_access_token(creds.credentials)
    except jwt.ExpiredSignatureError:
        raise auth_required("Access token đã hết hạn.", "TOKEN_EXPIRED") from None
    except jwt.InvalidTokenError:
        raise auth_required("Token không hợp lệ.", "TOKEN_INVALID") from None
    session = await db.get(AuthSession, uuid.UUID(payload["sid"]))
    if session is None or session.revoked_at is not None or session.expires_at <= datetime.now(UTC):
        raise auth_required("Phiên đăng nhập đã kết thúc.", "TOKEN_INVALID")
    user = await db.get(User, session.user_id)
    if user is None or user.status != "active" or user.deleted_at is not None:
        raise AppError(403, "ACCOUNT_SUSPENDED", "Tài khoản đang bị đình chỉ.")
    return CurrentAuth(user=user, session_id=session.id)


def client_meta(request: Request) -> tuple[str | None, str | None]:
    return (request.client.host if request.client else None, request.headers.get("user-agent"))
