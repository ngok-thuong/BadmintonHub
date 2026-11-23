"""Passwords (F01 UC-01-10, UC-01-11; BR-01-43 … BR-01-48): policy, argon2id hashing and the
Redis brute-force guard.

Passwords are NFC-normalised before hashing and verifying, so the same Vietnamese text typed
on iOS and Android (composed vs. decomposed accents) always matches. A password never leaves
this module except as an argon2 hash and is never logged.
"""

import asyncio
import hashlib
import secrets
import unicodedata
from datetime import timedelta
from functools import lru_cache
from pathlib import Path

import structlog
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError
from redis.asyncio import Redis

from app.core.config import settings
from app.core.errors import AppError
from app.core.redis import Limit, RateLimiter
from app.integrations.email import mask_email

log = structlog.get_logger("password")

_COMMON_FILE = Path(__file__).resolve().parents[2] / "data" / "common_passwords.txt"
# argon2-cffi defaults = RFC 9106 "low memory" profile: argon2id, t=3, m=64 MiB, p=4.
_hasher = PasswordHasher()


# ------------------------------------------------------------------------- errors
def invalid_credentials(persist: bool = False) -> AppError:
    """Same answer for unknown email, wrong password and account without a password."""
    return AppError(401, "INVALID_CREDENTIALS", "Email hoặc mật khẩu không đúng.", persist=persist)


def invalid_password(persist: bool = False) -> AppError:
    return AppError(400, "INVALID_PASSWORD", "Mật khẩu hiện tại không đúng.", persist=persist)


def weak_password(reason: str) -> AppError:
    messages = {
        "too_short": f"Mật khẩu cần ít nhất {settings.password_min_length} ký tự.",
        "too_long": f"Mật khẩu tối đa {settings.password_max_length} ký tự.",
        "common": "Mật khẩu này quá phổ biến, hãy chọn mật khẩu khác.",
        "contains_email": "Mật khẩu không được chứa phần tên trong email của bạn.",
    }
    return AppError(422, "WEAK_PASSWORD", messages[reason], {"reason": reason})


def _locked(retry_after_s: int) -> AppError:
    minutes = max(1, (retry_after_s + 59) // 60)
    return AppError(
        429,
        "PASSWORD_LOCKED",
        f"Bạn đã nhập sai mật khẩu quá nhiều lần. Vui lòng thử lại sau {minutes} phút "
        "hoặc đăng nhập bằng mã email.",
        {"retry_after_s": retry_after_s},
        headers={"Retry-After": str(retry_after_s)},
    )


def _ip_limited(retry_after_s: int) -> AppError:
    return AppError(
        429,
        "RATE_LIMITED",
        "Bạn thao tác quá nhiều lần. Vui lòng thử lại sau.",
        {"retry_after_s": retry_after_s},
        headers={"Retry-After": str(retry_after_s)},
    )


# ------------------------------------------------------------------------- policy
def normalize_password(password: str) -> str:
    return unicodedata.normalize("NFC", password)


@lru_cache(maxsize=1)
def common_passwords() -> frozenset[str]:
    try:
        lines = _COMMON_FILE.read_text(encoding="utf-8").splitlines()
    except OSError:
        log.warning("common_password_list_missing")
        return frozenset()
    return frozenset(ln.strip().lower() for ln in lines if ln.strip() and not ln.startswith("#"))


def check_policy(password: str, email: str | None) -> None:
    """BR-01-44 (NIST SP 800-63B): 8–128 Unicode code points, spaces allowed, no composition
    rules; not in the common list (case-insensitive); does not contain the email local part
    when that part has ≥ 4 characters. Raises WEAK_PASSWORD with ``details.reason``."""
    pw = normalize_password(password)
    if len(pw) < settings.password_min_length:
        raise weak_password("too_short")
    if len(pw) > settings.password_max_length:
        raise weak_password("too_long")
    folded = pw.casefold()
    if folded in common_passwords() or pw.lower() in common_passwords():
        raise weak_password("common")
    if email:
        local = email.split("@", 1)[0].casefold()
        if len(local) >= 4 and local in folded:
            raise weak_password("contains_email")


# ------------------------------------------------------------------------ hashing
@lru_cache(maxsize=1)
def _dummy_hash() -> str:
    return _hasher.hash(secrets.token_urlsafe(16))


def _verify_sync(stored: str | None, password: str) -> bool:
    try:
        return _hasher.verify(stored or _dummy_hash(), normalize_password(password)) and (
            stored is not None
        )
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False


async def hash_password(password: str) -> str:
    return await asyncio.to_thread(_hasher.hash, normalize_password(password))


async def verify_password(stored: str | None, password: str) -> bool:
    """Constant work whether or not a hash exists: without one we verify against a dummy hash
    so response time does not reveal which emails have a password (BR-01-46)."""
    return await asyncio.to_thread(_verify_sync, stored, password)


def needs_rehash(stored: str) -> bool:
    try:
        return _hasher.check_needs_rehash(stored)
    except InvalidHashError:
        return True


# -------------------------------------------------------------------------- guard
def _tag(email: str) -> str:
    return hashlib.sha256(email.encode()).hexdigest()[:24]


class PasswordGuard:
    """BR-01-46: 5 failures for one email within 15 min lock that email for 15 min
    (PASSWORD_LOCKED); 30 failures from one IP within 15 min answer RATE_LIMITED."""

    def __init__(self, redis: Redis, ip: str | None = None) -> None:
        self.redis = redis
        self.limiter = RateLimiter(redis)
        self.ip = ip

    @staticmethod
    def _window_s() -> int:
        return settings.password_lock_minutes * 60

    def _email_limit(self, email: str) -> Limit:
        return Limit(f"pw:email:{_tag(email)}", settings.password_max_failures, self._window_s())

    def _ip_limit(self) -> Limit | None:
        if not self.ip:
            return None
        return Limit(f"pw:ip:{self.ip}", settings.password_ip_max_failures, self._window_s())

    @staticmethod
    def _lock_key(email: str) -> str:
        return f"pw:lock:{_tag(email)}"

    async def ensure_allowed(self, email: str) -> None:
        ttl = int(await self.redis.ttl(self._lock_key(email)))
        if ttl > 0:
            raise _locked(ttl)
        ip_limit = self._ip_limit()
        if ip_limit is not None:
            res = await self.limiter.check(ip_limit)
            if not res.allowed:
                raise _ip_limited(res.retry_after_s)

    async def record_failure(self, email: str) -> None:
        email_limit = self._email_limit(email)
        limits = [email_limit]
        if (ip_limit := self._ip_limit()) is not None:
            limits.append(ip_limit)
        await self.limiter.hit(*limits)
        res = await self.limiter.check(email_limit)
        if not res.allowed:
            seconds = self._window_s()
            await self.redis.set(self._lock_key(email), "1", ex=seconds)
            await self.redis.delete(f"rl:{email_limit.key}")
            log.warning(
                "password_locked",
                to=mask_email(email),
                minutes=int(timedelta(seconds=seconds).total_seconds() // 60),
            )

    async def clear(self, email: str) -> None:
        """Successful login clears the failure counter; a reset also lifts the lock."""
        await self.redis.delete(f"rl:{self._email_limit(email).key}")

    async def unlock(self, email: str) -> None:
        await self.redis.delete(self._lock_key(email), f"rl:{self._email_limit(email).key}")
