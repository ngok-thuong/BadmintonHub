"""Confirmation QR token (UC-06-04 step 2 ``qr``, E3): ``<exp>.<hmac>`` bound to one match,
valid 5 minutes. Stateless: nothing to store or clean up."""

import hashlib
import hmac
import uuid
from datetime import UTC, datetime

from app.core.config import settings


def _sig(match_id: uuid.UUID, exp: int) -> str:
    key = (settings.jwt_secret or "dev").encode()
    msg = f"match-confirm:{match_id}:{exp}".encode()
    return hmac.new(key, msg, hashlib.sha256).hexdigest()[:32]


def make_token(match_id: uuid.UUID, expires_at: datetime) -> str:
    exp = int(expires_at.timestamp())
    return f"{exp}.{_sig(match_id, exp)}"


def check_token(match_id: uuid.UUID, token: str | None, now: datetime) -> bool:
    if not token or "." not in token:
        return False
    raw, sig = token.split(".", 1)
    if not raw.isdigit():
        return False
    exp = int(raw)
    if datetime.fromtimestamp(exp, UTC) < now:
        return False
    return hmac.compare_digest(sig, _sig(match_id, exp))
