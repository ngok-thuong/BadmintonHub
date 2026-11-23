"""Login email addresses (F01 BR-01-31): normalise, validate syntax, MX, disposable list and the
bounce / complaint suppression list.

Normalisation is deliberately minimal: strip + lower-case. Gmail dots and ``+tags`` are NOT
folded, so ``k.iet+abc@gmail.com`` is a different account from ``kiet@gmail.com``.
"""

import re
from functools import lru_cache
from pathlib import Path

import structlog
from redis.asyncio import Redis
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.models import EmailSuppression

log = structlog.get_logger("email")

MAX_LEN = 254
_LOCAL = re.compile(r"^[a-z0-9!#$%&'*+/=?^_`{|}~-]+(\.[a-z0-9!#$%&'*+/=?^_`{|}~-]+)*$")
_LABEL = re.compile(r"^(?!-)[a-z0-9-]{1,63}(?<!-)$")
_TLD = re.compile(r"^(?:[a-z]{2,63}|xn--[a-z0-9-]{1,59})$")
_DISPOSABLE_FILE = Path(__file__).resolve().parents[2] / "data" / "disposable_domains.txt"
MX_CACHE_S = 86400


def email_invalid() -> AppError:
    return AppError(422, "EMAIL_INVALID", "Email không hợp lệ.", {"field": "email"})


def normalize_email(raw: str) -> str:
    return (raw or "").strip().lower()


def check_syntax(email: str) -> str:
    """Reduced RFC 5321 check on an already normalised address. Returns the domain."""
    if not email or len(email) > MAX_LEN or email.count("@") != 1:
        raise email_invalid()
    local, domain = email.split("@")
    if not (1 <= len(local) <= 64) or not _LOCAL.match(local):
        raise email_invalid()
    labels = domain.split(".")
    if len(labels) < 2 or not all(_LABEL.match(lb) for lb in labels) or not _TLD.match(labels[-1]):
        raise email_invalid()
    return domain


@lru_cache(maxsize=1)
def disposable_domains() -> frozenset[str]:
    try:
        lines = _DISPOSABLE_FILE.read_text(encoding="utf-8").splitlines()
    except OSError:
        log.warning("disposable_list_missing")
        return frozenset()
    return frozenset(
        ln.strip().lower() for ln in lines if ln.strip() and not ln.lstrip().startswith("#")
    )


def is_disposable(domain: str) -> bool:
    parts = domain.split(".")
    blocked = disposable_domains()
    return any(".".join(parts[i:]) in blocked for i in range(len(parts) - 1))


async def _resolve_mx(domain: str) -> bool | None:
    """True = has a usable MX, False = definitely none (NXDOMAIN / no MX / null MX),
    None = could not tell (timeout, resolver error): fail open."""
    import dns.asyncresolver
    import dns.exception
    import dns.resolver

    try:
        answer = await dns.asyncresolver.resolve(
            domain, "MX", lifetime=settings.email_mx_timeout_seconds
        )
    except (dns.resolver.NXDOMAIN, dns.resolver.NoAnswer):
        return False
    except (dns.exception.DNSException, OSError) as e:
        log.info("mx_lookup_unknown", domain=domain, error=type(e).__name__)
        return None
    hosts = [str(r.exchange).rstrip(".") for r in answer]
    return any(hosts)  # RFC 7505 null MX is a single "." exchange


async def has_mx(redis: Redis, domain: str) -> bool:
    key = f"email:mx:{domain}"
    cached = await redis.get(key)
    if cached is not None:
        return bool(cached == "1")
    found = await _resolve_mx(domain)
    if found is None:
        return True
    await redis.set(key, "1" if found else "0", ex=MX_CACHE_S)
    return found


async def validate_login_email(db: AsyncSession, redis: Redis, raw: str) -> str:
    """Full BR-01-31 check. Returns the normalised address."""
    email = normalize_email(raw)
    domain = check_syntax(email)
    if is_disposable(domain):
        raise AppError(
            422,
            "EMAIL_DISPOSABLE",
            "Không dùng được email tạm thời. Vui lòng dùng email thật của bạn.",
            {"field": "email"},
        )
    if settings.email_mx_check and not await has_mx(redis, domain):
        raise email_invalid()
    await ensure_not_suppressed(db, email)
    return email


async def ensure_not_suppressed(db: AsyncSession, email: str) -> None:
    row = await db.get(EmailSuppression, email)
    if row is not None and row.until > utcnow():
        raise AppError(
            422,
            "EMAIL_UNDELIVERABLE",
            "Không gửi được email tới địa chỉ này. Hãy dùng email khác hoặc đăng nhập bằng "
            "Google/Facebook.",
            {"field": "email"},
        )
