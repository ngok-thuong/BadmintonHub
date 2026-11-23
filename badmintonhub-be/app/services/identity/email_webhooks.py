"""Bounce / complaint webhooks of the email providers (F01 UC-01-08 step 16, BR-01-36).

* Resend signs with Svix: headers ``svix-id``, ``svix-timestamp``, ``svix-signature``
  (``v1,<base64>`` entries separated by spaces); the key is the base64 part of the
  ``whsec_…`` secret and the signed content is ``{id}.{timestamp}.{raw body}``.
* Brevo has no signature: the webhook URL carries a random ``?token=`` that we compare in
  constant time.

A hard bounce or a spam complaint puts the address on ``email_suppressions`` for 30 days.
"""

import base64
import hashlib
import hmac
import json
import time
from collections.abc import Mapping
from datetime import timedelta
from typing import Any

import structlog
from redis.asyncio import Redis
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.integrations.email import mask_email
from app.models import EmailSuppression
from app.services.identity.email import normalize_email
from app.services.identity.email_delivery import record_bounce

log = structlog.get_logger("email.webhook")

SVIX_TOLERANCE_S = 300


def signature_invalid() -> AppError:
    return AppError(401, "WEBHOOK_SIGNATURE_INVALID", "Chữ ký webhook không hợp lệ.")


def verify_svix(
    secret: str, headers: Mapping[str, str], body: bytes, now: float | None = None
) -> None:
    if not secret:
        raise signature_invalid()  # fail closed when not configured
    msg_id = headers.get("svix-id")
    ts = headers.get("svix-timestamp")
    sigs = headers.get("svix-signature")
    if not (msg_id and ts and sigs):
        raise signature_invalid()
    try:
        ts_i = int(ts)
        key = base64.b64decode(secret.removeprefix("whsec_"))
    except ValueError:
        raise signature_invalid() from None
    if abs((now if now is not None else time.time()) - ts_i) > SVIX_TOLERANCE_S:
        raise signature_invalid()
    signed = f"{msg_id}.{ts}.".encode() + body
    expected = base64.b64encode(hmac.new(key, signed, hashlib.sha256).digest()).decode()
    for entry in sigs.split():
        version, _, sig = entry.partition(",")
        if version == "v1" and hmac.compare_digest(sig, expected):
            return
    raise signature_invalid()


def verify_brevo_token(token: str | None) -> None:
    expected = settings.brevo_webhook_token
    if not expected or not token or not hmac.compare_digest(token, expected):
        raise signature_invalid()


def _resend_events(payload: dict[str, Any]) -> list[tuple[str, str]]:
    """-> [(email, reason)] for suppressible events."""
    kind = payload.get("type")
    data = payload.get("data") or {}
    to = data.get("to") or []
    if isinstance(to, str):
        to = [to]
    if kind == "email.complained":
        reason = "complaint"
    elif kind == "email.bounced":
        bounce = data.get("bounce") or {}
        btype = str(bounce.get("type", "")).lower() if isinstance(bounce, dict) else ""
        if btype in ("transient", "soft", "undetermined"):
            return []
        reason = "hard_bounce"
    else:
        return []
    return [(str(e), reason) for e in to if isinstance(e, str)]


def _brevo_events(payload: dict[str, Any]) -> list[tuple[str, str]]:
    kind = str(payload.get("event", "")).lower()
    email = payload.get("email")
    if not isinstance(email, str):
        return []
    if kind in ("hard_bounce", "invalid_email", "blocked"):
        return [(email, "hard_bounce")]
    if kind in ("spam", "complaint"):
        return [(email, "complaint")]
    return []


async def handle_email_webhook(
    db: AsyncSession,
    redis: Redis,
    provider: str,
    headers: Mapping[str, str],
    body: bytes,
    token: str | None,
) -> int:
    """Verifies, parses, suppresses. Returns the number of addresses suppressed."""
    if provider == "resend":
        verify_svix(settings.resend_webhook_secret, headers, body)
    elif provider == "brevo":
        verify_brevo_token(token)
    else:
        raise AppError(404, "NOT_FOUND", "Nhà cung cấp không được hỗ trợ.")
    try:
        payload = json.loads(body or b"{}")
    except ValueError:
        raise AppError(422, "VALIDATION_ERROR", "Dữ liệu webhook không hợp lệ.") from None
    items = payload if isinstance(payload, list) else [payload]
    events: list[tuple[str, str]] = []
    for item in items:
        if isinstance(item, dict):
            events += _resend_events(item) if provider == "resend" else _brevo_events(item)
    until = utcnow() + timedelta(days=settings.email_suppression_days)
    for raw, reason in events:
        email = normalize_email(raw)
        stmt = insert(EmailSuppression).values(
            email=email, reason=reason, provider=provider, until=until
        )
        await db.execute(
            stmt.on_conflict_do_update(
                index_elements=[EmailSuppression.email],
                set_={"reason": reason, "provider": provider, "until": until},
            )
        )
        log.warning("email_suppressed", provider=provider, reason=reason, to=mask_email(email))
        if reason == "hard_bounce":
            await record_bounce(redis)
    return len(events)
