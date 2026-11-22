"""Password hashing (argon2id), JWT access tokens and opaque refresh tokens."""

import hashlib
import secrets
import uuid
from datetime import UTC, datetime, timedelta
from typing import TYPE_CHECKING

import jwt

if TYPE_CHECKING:
    from cryptography.fernet import Fernet
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError

from app.core.config import JWT_SECRET_PLACEHOLDERS, settings
from app.core.errors import AppError

_hasher = PasswordHasher()
# Verified against when the account does not exist, to keep login timing uniform.
_DUMMY_HASH = _hasher.hash("dummy-password-for-timing")


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password: str, hashed: str | None) -> bool:
    try:
        return _hasher.verify(hashed or _DUMMY_HASH, password) and hashed is not None
    except (VerificationError, InvalidHashError):
        return False


def needs_rehash(hashed: str) -> bool:
    return _hasher.check_needs_rehash(hashed)


def _secret() -> str:
    s = settings.jwt_secret
    if s in JWT_SECRET_PLACEHOLDERS and (s == "" or settings.environment != "development"):
        raise AppError(
            500,
            "SERVER_MISCONFIGURED",
            "JWT_SECRET chưa được cấu hình (đặt giá trị ngẫu nhiên dài trong .env).",
        )
    return s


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
    return jwt.encode(payload, _secret(), algorithm=settings.jwt_algorithm), int(
        ttl.total_seconds()
    )


def decode_access_token(token: str) -> dict[str, str]:
    """Raises jwt.ExpiredSignatureError / jwt.InvalidTokenError."""
    payload: dict[str, str] = jwt.decode(
        token,
        _secret(),
        algorithms=[settings.jwt_algorithm],
        options={"require": ["exp", "sub", "sid"]},
    )
    if payload.get("typ") != "access":
        raise jwt.InvalidTokenError("wrong token type")
    return payload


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
