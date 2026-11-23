"""Email OTP delivery adapters (F01 UC-01-08 steps 11–15, BR-01-34).

Same shape as ``app.integrations.sms``: a small protocol, a console sender for development and
real HTTP providers behind it. Resend is primary, Brevo the fallback. Errors are classified so
the worker knows whether to try the next provider (``EmailRetryable``: network, timeout, 429,
5xx, quota) or to stop (``EmailPermanent``: any other 4xx — bad address, blocked, hard bounce).

Nothing here ever logs the code or the full address (only ``mask_email``).
"""

from dataclasses import dataclass
from email.utils import parseaddr
from typing import Any, Protocol

import httpx
import structlog

from app.core.config import settings
from app.integrations.sms import DeliveryError

log = structlog.get_logger("email")


class EmailRetryable(DeliveryError):
    """Transient: try again / switch provider with the SAME code."""


class EmailPermanent(DeliveryError):
    """The provider refused this message for good: mark the challenge delivery_failed."""


def mask_email(email: str) -> str:
    """``kiet@gmail.com`` -> ``ki•••@gmail.com`` (F01 §9)."""
    local, _, domain = email.partition("@")
    keep = 2 if len(local) > 2 else 1
    return f"{local[:keep]}•••@{domain}"


@dataclass(frozen=True)
class EmailMessage:
    to: str
    subject: str
    text: str
    html: str
    idempotency_key: str  # = challenge id (BR-01-34)


class EmailSender(Protocol):
    name: str

    async def send(self, msg: EmailMessage) -> str:
        """Returns the provider message id."""
        ...


_PURPOSE_LABEL = {
    "login": "đăng nhập",
    "link_email": "liên kết email",
    "step_up": "xác thực",
}


def otp_email(to: str, code: str, purpose: str, challenge_id: str) -> EmailMessage:
    """Subject starts with the code so the notification shows it (step 11). No links at all:
    nothing to phish with, nothing for corporate link scanners to "click"."""
    label = _PURPOSE_LABEL.get(purpose, "xác thực")
    minutes = max(1, settings.otp_ttl_seconds // 60)
    subject = f"{code} là mã {label} SmashClub"
    lines = [
        f"Mã {label} SmashClub của bạn là: {code}",
        "",
        f"Mã hết hạn sau {minutes} phút. Không chia sẻ mã cho ai.",
        "SmashClub không bao giờ hỏi mã này.",
        "",
        "Nếu bạn không yêu cầu mã, hãy bỏ qua email này.",
    ]
    html = (
        '<div style="font-family:Arial,Helvetica,sans-serif;font-size:15px;color:#111">'
        f"<p>Mã {label} SmashClub của bạn là:</p>"
        f'<p style="font-size:30px;font-weight:bold;letter-spacing:6px;margin:16px 0">{code}</p>'
        f"<p>Mã hết hạn sau {minutes} phút. Không chia sẻ mã cho ai.<br>"
        "SmashClub không bao giờ hỏi mã này.</p>"
        '<p style="color:#666;font-size:13px">Nếu bạn không yêu cầu mã, hãy bỏ qua email này.</p>'
        "</div>"
    )
    return EmailMessage(to, subject, "\n".join(lines), html, challenge_id)


def _sender_identity() -> tuple[str, str]:
    name, addr = parseaddr(settings.email_from)
    return name or "SmashClub", addr or settings.email_from


class ConsoleEmailSender:
    """Development: logs the masked address; prints the code only with OTP_DEBUG_ECHO in a
    dev environment (same rule as the debug echo of the SMS flow)."""

    name = "console"

    async def send(self, msg: EmailMessage) -> str:
        if settings.otp_debug_echo and settings.is_dev:
            print(f"[DEV EMAIL] to {msg.to}: {msg.subject}", flush=True)  # noqa: T201
        log.info("email_otp_console", to=mask_email(msg.to))
        return f"console-{msg.idempotency_key}"


class _HttpEmail:
    name = "http"

    def __init__(self, api_key: str, client: httpx.AsyncClient | None = None) -> None:
        self.api_key = api_key
        self._client = client

    async def _post(self, url: str, headers: dict[str, str], body: dict[str, Any]) -> Any:
        timeout = settings.email_timeout_seconds
        try:
            if self._client is not None:
                r = await self._client.post(url, json=body, headers=headers, timeout=timeout)
            else:
                async with httpx.AsyncClient() as c:
                    r = await c.post(url, json=body, headers=headers, timeout=timeout)
        except httpx.HTTPError as e:  # network error / timeout (5 s)
            log.warning("email_http_failed", provider=self.name, error=type(e).__name__)
            raise EmailRetryable(f"{self.name}:{type(e).__name__}") from None
        if r.status_code in (402, 429) or r.status_code >= 500:  # quota / rate limit / outage
            log.warning("email_provider_retryable", provider=self.name, status=r.status_code)
            raise EmailRetryable(f"{self.name}:{r.status_code}")
        if r.status_code >= 400:
            log.warning("email_provider_rejected", provider=self.name, status=r.status_code)
            raise EmailPermanent(f"{self.name}:{r.status_code}")
        try:
            return r.json()
        except ValueError:
            return {}


class ResendSender(_HttpEmail):
    """https://resend.com/docs/api-reference/emails/send-email"""

    name = "resend"
    url = "https://api.resend.com/emails"

    async def send(self, msg: EmailMessage) -> str:
        name, addr = _sender_identity()
        data = await self._post(
            self.url,
            {
                "Authorization": f"Bearer {self.api_key}",
                "Idempotency-Key": msg.idempotency_key,
            },
            {
                "from": f"{name} <{addr}>",
                "to": [msg.to],
                "subject": msg.subject,
                "text": msg.text,
                "html": msg.html,
            },
        )
        return str(data.get("id", "")) if isinstance(data, dict) else ""


class BrevoSender(_HttpEmail):
    """https://developers.brevo.com/reference/sendtransacemail (no idempotency header; the
    challenge id travels as a custom header for tracing)."""

    name = "brevo"
    url = "https://api.brevo.com/v3/smtp/email"

    async def send(self, msg: EmailMessage) -> str:
        name, addr = _sender_identity()
        data = await self._post(
            self.url,
            {"api-key": self.api_key, "accept": "application/json"},
            {
                "sender": {"name": name, "email": addr},
                "to": [{"email": msg.to}],
                "subject": msg.subject,
                "textContent": msg.text,
                "htmlContent": msg.html,
                "headers": {"X-Smashclub-Challenge": msg.idempotency_key},
            },
        )
        return str(data.get("messageId", "")) if isinstance(data, dict) else ""


def build_email_senders() -> list[EmailSender]:
    """Providers in EMAIL_PROVIDER_ORDER that have an API key; ``console`` in development."""
    if settings.email_sender == "console":
        if not settings.is_dev:
            log.error("email_sender_console_outside_dev", environment=settings.environment)
        return [ConsoleEmailSender()]
    if settings.email_sender != "real":
        raise RuntimeError(f"EMAIL_SENDER={settings.email_sender} không hợp lệ (console|real)")
    out: list[EmailSender] = []
    for p in settings.email_provider_list:
        if p == "resend" and settings.resend_api_key:
            out.append(ResendSender(settings.resend_api_key))
        elif p == "brevo" and settings.brevo_api_key:
            out.append(BrevoSender(settings.brevo_api_key))
        elif p not in ("resend", "brevo"):
            raise RuntimeError(f"EMAIL_PROVIDER_ORDER chứa nhà cung cấp lạ: {p}")
    if not out:
        raise RuntimeError("EMAIL_SENDER=real cần RESEND_API_KEY hoặc BREVO_API_KEY")
    return out
