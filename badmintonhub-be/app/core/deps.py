import uuid
from dataclasses import dataclass
from typing import Annotated

import jwt
from fastapi import Depends, Header, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from redis.asyncio import Redis
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import security
from app.core.client_ip import client_ip
from app.core.db import get_db, utcnow
from app.core.errors import AppError, auth_required
from app.core.redis import get_redis
from app.models import AuthSession, PlayerProfile, User

DbSession = Annotated[AsyncSession, Depends(get_db)]
RedisDep = Annotated[Redis, Depends(get_redis)]
_bearer = HTTPBearer(auto_error=False)


@dataclass
class CurrentAuth:
    user: User
    session_id: uuid.UUID


async def authenticate_token(db: AsyncSession, redis: Redis, token: str) -> CurrentAuth:
    """Access token -> user + session (shared by HTTP ``get_current_auth`` and the WebSocket)."""
    try:
        payload = security.decode_access_token(token)
        sid = uuid.UUID(payload["sid"])
    except jwt.ExpiredSignatureError:
        raise auth_required("Access token đã hết hạn.", "TOKEN_EXPIRED") from None
    except (jwt.InvalidTokenError, ValueError):
        raise auth_required("Token không hợp lệ.", "TOKEN_INVALID") from None
    revoked = auth_required("Phiên đăng nhập đã kết thúc.", "SESSION_REVOKED")
    # BR-01-24: logout-all takes effect immediately even for unexpired access tokens.
    if await redis.exists(f"sid:revoked:{sid}"):
        raise revoked
    session = await db.get(AuthSession, sid)
    if session is None or session.revoked_at is not None or session.expires_at <= utcnow():
        raise revoked
    user = await db.get(User, session.user_id)
    if user is None or user.status == "deleted" or user.deleted_at is not None:
        raise AppError(403, "ACCOUNT_DELETED", "Tài khoản đã bị xoá.")
    if user.status != "active":
        raise AppError(403, "ACCOUNT_SUSPENDED", "Tài khoản đang bị đình chỉ.")
    return CurrentAuth(user=user, session_id=session.id)


async def get_current_auth(
    db: DbSession,
    redis: RedisDep,
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
) -> CurrentAuth:
    if creds is None:
        raise auth_required()
    return await authenticate_token(db, redis, creds.credentials)


Current = Annotated[CurrentAuth, Depends(get_current_auth)]


async def require_onboarded(auth: Current, db: DbSession) -> CurrentAuth:
    """BR-01-15: every API except /auth/*, /me/devices, /invites/{code}, /me/onboarding/*
    answers ONBOARDING_REQUIRED until the profile step is done."""
    p = await db.get(PlayerProfile, auth.user.id)
    if p is None or p.onboarded_at is None:
        raise AppError(403, "ONBOARDING_REQUIRED", "Vui lòng hoàn tất hồ sơ chơi cầu trước.")
    return auth


Onboarded = Annotated[CurrentAuth, Depends(require_onboarded)]


def client_meta(request: Request) -> tuple[str | None, str | None]:
    """(client IP behind trusted proxies, user agent) for limits and audit (O-1)."""
    return (client_ip(request), request.headers.get("user-agent"))


async def installation_id_header(
    x_installation_id: Annotated[str | None, Header(max_length=64)] = None,
) -> str | None:
    return x_installation_id


StepUpToken = Annotated[str | None, Header(alias="X-Step-Up-Token", max_length=128)]
