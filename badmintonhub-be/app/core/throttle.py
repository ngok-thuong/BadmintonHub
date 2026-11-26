"""Global request rate limit on ``/api/v1`` (SECURITY_REVIEW O-2, OWASP API4).

A router-level dependency: one fixed-window counter per minute, keyed by the user of a valid
access token (signature + expiry checked, no DB round trip) or, without one, by the client IP
(``app.core.client_ip``, so it works behind trusted proxies). Over the limit answers the
standard envelope ``RATE_LIMITED`` (429) with ``Retry-After``. The feature limits (OTP, login,
invite lookup, reminders, top-ups) still apply on top. WebSockets have their own caps
(``app.core.ws_guard``).
"""

from typing import Annotated

import jwt
from fastapi import Depends
from redis.asyncio import Redis
from starlette.requests import HTTPConnection

from app.core import security
from app.core.client_ip import client_ip
from app.core.config import settings
from app.core.errors import AppError
from app.core.redis import Limit, RateLimiter, get_redis

WINDOW_S = 60


def rate_limited(retry_after_s: int) -> AppError:
    return AppError(
        429,
        "RATE_LIMITED",
        "Bạn thao tác quá nhiều lần. Vui lòng thử lại sau.",
        {"retry_after_s": retry_after_s},
        headers={"Retry-After": str(retry_after_s)},
    )


def _token_subject(conn: HTTPConnection) -> str | None:
    scheme, _, token = conn.headers.get("authorization", "").partition(" ")
    if scheme.lower() != "bearer" or not token:
        return None
    try:
        return security.decode_access_token(token.strip())["sub"]
    except (jwt.InvalidTokenError, AppError, KeyError):
        return None  # the endpoint answers 401; until then the request counts per IP


def request_limit(conn: HTTPConnection) -> Limit | None:
    """The bucket this request counts against, or None when that limit is off."""
    user = _token_subject(conn)
    if user is not None:
        per_user = settings.rate_limit_user_per_minute
        return Limit(f"g:u:{user}", per_user, WINDOW_S) if per_user > 0 else None
    per_ip = settings.rate_limit_ip_per_minute
    ip = client_ip(conn)
    if per_ip <= 0 or ip is None:
        return None
    return Limit(f"g:ip:{ip}", per_ip, WINDOW_S)


async def global_rate_limit(
    conn: HTTPConnection, redis: Annotated[Redis, Depends(get_redis)]
) -> None:
    if conn.scope["type"] != "http":
        return  # WebSocket: connection / frame caps in ws_guard
    limit = request_limit(conn)
    if limit is None:
        return
    res = await RateLimiter(redis).fixed_window(limit)
    if not res.allowed:
        raise rate_limited(res.retry_after_s)
