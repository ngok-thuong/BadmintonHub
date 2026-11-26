"""JWT access tokens, opaque refresh tokens and field encryption."""

import hashlib
import secrets
import uuid
from datetime import UTC, datetime, timedelta
from typing import TYPE_CHECKING

import jwt

if TYPE_CHECKING:
    from cryptography.fernet import Fernet

from app.core.config import JWT_SECRET_PLACEHOLDERS, settings
from app.core.errors import AppError

JWT_SECRET_MIN_LENGTH = 32


def _check_key(s: str, name: str) -> str:
    # API2: a guessable HS256 key lets anyone mint access tokens (RFC 7518 §3.2: >= 256 bits).
    if not settings.is_dev and len(s) < JWT_SECRET_MIN_LENGTH:
        raise AppError(
            500,
            "SERVER_MISCONFIGURED",
            f"{name} quá ngắn (cần ít nhất {JWT_SECRET_MIN_LENGTH} ký tự ngẫu nhiên).",
        )
    return s


def _secret() -> str:
    s = settings.jwt_secret
    if s in JWT_SECRET_PLACEHOLDERS and (s == "" or settings.environment != "development"):
        raise AppError(
            500,
            "SERVER_MISCONFIGURED",
            "JWT_SECRET chưa được cấu hình (đặt giá trị ngẫu nhiên dài trong .env).",
        )
    return _check_key(s, "JWT_SECRET")


def previous_keys() -> dict[str, str]:
    """Keys accepted (never used for signing) during a rotation: ``{kid: secret}`` parsed
    from ``JWT_PREVIOUS_SECRETS`` ("kid:secret,kid:secret")."""
    keys: dict[str, str] = {}
    for item in settings.jwt_previous_secrets.split(","):
        if not item.strip():
            continue
        kid, sep, secret = item.strip().partition(":")
        if not sep or not kid or not secret or kid == settings.jwt_kid:
            raise AppError(
                500,
                "SERVER_MISCONFIGURED",
                "JWT_PREVIOUS_SECRETS sai định dạng (cần kid:secret, kid khác JWT_KID).",
            )
        if secret in JWT_SECRET_PLACEHOLDERS:
            raise AppError(
                500, "SERVER_MISCONFIGURED", "JWT_PREVIOUS_SECRETS chứa secret mặc định."
            )
        keys[kid] = _check_key(secret, "JWT_PREVIOUS_SECRETS")
    return keys


def _verification_keys(kid: str | None) -> list[str]:
    """Candidate keys for a token's ``kid``: the named key, or for a legacy token without
    ``kid`` the current key first, then the previous ones (tokens minted before the first
    rotation carry no ``kid``)."""
    current = _secret()
    previous = previous_keys()
    if kid is None:
        return [current, *previous.values()]
    if kid == settings.jwt_kid:
        return [current]
    if kid in previous:
        return [previous[kid]]
    raise jwt.InvalidTokenError("unknown kid")


def create_access_token(user_id: uuid.UUID, session_id: uuid.UUID) -> tuple[str, int]:
    """Returns (token, expires_in_seconds)."""
    ttl = timedelta(minutes=settings.access_token_expire_minutes)
    now = datetime.now(UTC)
    payload = {
        "sub": str(user_id),
        "sid": str(session_id),
        "typ": "access",
        "iat": now,
        "exp": now + ttl,
    }
    headers = {"kid": settings.jwt_kid} if settings.jwt_kid else None
    token = jwt.encode(payload, _secret(), algorithm=settings.jwt_algorithm, headers=headers)
    return token, int(ttl.total_seconds())


def decode_access_token(token: str) -> dict[str, str]:
    """Raises jwt.ExpiredSignatureError / jwt.InvalidTokenError."""
    header = jwt.get_unverified_header(token)
    kid = header.get("kid")
    if kid is not None and not isinstance(kid, str):
        raise jwt.InvalidTokenError("bad kid")
    for key in _verification_keys(kid):
        try:
            payload: dict[str, str] = jwt.decode(
                token,
                key,
                algorithms=[settings.jwt_algorithm],
                options={"require": ["exp", "sub", "sid"]},
            )
        except jwt.InvalidSignatureError:
            continue  # legacy token without kid: try the next key
        if payload.get("typ") != "access":
            raise jwt.InvalidTokenError("wrong token type")
        return payload
    raise jwt.InvalidSignatureError("Signature verification failed")


def new_refresh_token() -> str:
    return secrets.token_urlsafe(48)


def hash_refresh_token(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


# --- column encryption (provider refresh tokens, bank account numbers…) -------------
def _fernet() -> "Fernet":
    import base64

    from cryptography.fernet import Fernet

    key = settings.field_encryption_key
    if not key:
        if not settings.is_dev:
            raise AppError(500, "SERVER_MISCONFIGURED", "FIELD_ENCRYPTION_KEY chưa được cấu hình.")
        key = base64.urlsafe_b64encode(hashlib.sha256(_secret().encode()).digest()).decode()
    return Fernet(key.encode())


def encrypt_field(value: str) -> str:
    return _fernet().encrypt(value.encode()).decode()


def decrypt_field(value: str) -> str:
    return _fernet().decrypt(value.encode()).decode()
