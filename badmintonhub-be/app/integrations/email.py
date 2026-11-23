"""Email OTP delivery adapters (F01 UC-01-08 steps 11–15, BR-01-34).

Same shape as ``app.integrations.sms``: a small protocol, a console sender for development and
real HTTP providers behind it. Resend is primary, Brevo the fallback. Errors are classified so
the worker knows whether to try the next provider (``EmailRetryable``: network, timeout, 429,
5xx, quota) or to stop (``EmailPermanent``: any other 4xx — bad address, blocked, hard bounce).

Nothing here ever logs the code or the full address (only ``mask_email``).
"""

import asyncio
import smtplib
import ssl
from dataclasses import dataclass
from email.message import EmailMessage as MimeMessage
from email.utils import formataddr, formatdate, make_msgid, parseaddr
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
    "reset_password": "đặt lại mật khẩu",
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


class SmtpSender:
    """Plain SMTP: Gmail with an App Password by default (no own domain needed, ~500/day), or
    any SMTP server (Zoho, Mailgun / SES SMTP…). smtplib runs in a worker thread.

    Error classes for the fallback rule (BR-01-34):
    - connection errors, timeouts, disconnects, 4xx replies (421 / 451 / 454 throttling) and
      Gmail's ``550 5.4.5`` daily quota → ``EmailRetryable`` (next provider, same code);
    - authentication failure → ``EmailPermanent`` + an error log (misconfiguration);
    - any other 5xx (recipient refused, policy) → ``EmailPermanent``.
    """

    name = "smtp"

    def __init__(
        self,
        host: str,
        port: int,
        username: str,
        password: str,
        *,
        security: str = "ssl",  # ssl (465) | starttls (587) | none (local test servers)
        from_addr: str | None = None,
        smtp_factory: Any = None,
    ) -> None:
        self.host, self.port = host, port
        self.username, self.password = username, password
        self.security = security
        self.from_addr = from_addr or username
        self._factory = smtp_factory

    def _mime(self, msg: EmailMessage) -> MimeMessage:
        display, _ = _sender_identity()
        m = MimeMessage()
        m["From"] = formataddr((display, self.from_addr))
        m["To"] = msg.to
        m["Subject"] = msg.subject
        m["Date"] = formatdate(localtime=False)  # missing Date is a spam signal
        domain = self.from_addr.partition("@")[2] or None
        m["Message-ID"] = make_msgid(idstring=msg.idempotency_key[:32], domain=domain)
        m["X-SmashClub-Challenge"] = msg.idempotency_key
        m.set_content(msg.text)
        m.add_alternative(msg.html, subtype="html")
        return m

    def _connect(self) -> smtplib.SMTP:
        timeout = settings.email_timeout_seconds
        if self._factory is not None:
            return self._factory(self.host, self.port, timeout=timeout)  # type: ignore[no-any-return]
        if self.security == "ssl":
            ctx = ssl.create_default_context()
            return smtplib.SMTP_SSL(self.host, self.port, timeout=timeout, context=ctx)
        return smtplib.SMTP(self.host, self.port, timeout=timeout)

    def _send_sync(self, mime: MimeMessage) -> None:
        with self._connect() as smtp:
            if self.security == "starttls":
                smtp.starttls(context=ssl.create_default_context())
            if self.username:
                smtp.login(self.username, self.password)
            smtp.send_message(mime)

    async def send(self, msg: EmailMessage) -> str:
        mime = self._mime(msg)
        try:
            await asyncio.to_thread(self._send_sync, mime)
        except smtplib.SMTPAuthenticationError as e:
            log.error("email_smtp_auth_failed", host=self.host, code=e.smtp_code)
            raise EmailPermanent(f"smtp:auth:{e.smtp_code}") from None
        except smtplib.SMTPRecipientsRefused as e:
            codes = [c for c, _ in e.recipients.values()]
            log.warning("email_provider_rejected", provider=self.name, status=codes)
            if all(400 <= c < 500 for c in codes):
                raise EmailRetryable(f"smtp:{codes}") from None
            raise EmailPermanent(f"smtp:{codes}") from None
        except smtplib.SMTPResponseException as e:
            text = (
                (e.smtp_error or b"").decode(errors="replace")
                if isinstance(e.smtp_error, bytes)
                else str(e.smtp_error)
            )
            quota = e.smtp_code == 550 and "5.4.5" in text
            if 400 <= e.smtp_code < 500 or quota:
                log.warning("email_provider_retryable", provider=self.name, status=e.smtp_code)
                raise EmailRetryable(f"smtp:{e.smtp_code}") from None
            log.warning("email_provider_rejected", provider=self.name, status=e.smtp_code)
            raise EmailPermanent(f"smtp:{e.smtp_code}") from None
        except (smtplib.SMTPException, OSError, TimeoutError) as e:
            # SMTPServerDisconnected, SMTPConnectError, socket errors, timeouts, TLS errors
            log.warning("email_http_failed", provider=self.name, error=type(e).__name__)
            raise EmailRetryable(f"smtp:{type(e).__name__}") from None
        return str(mime["Message-ID"]).strip("<>")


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
        elif p == "smtp" and settings.smtp_username and settings.smtp_password:
            out.append(
                SmtpSender(
                    settings.smtp_host,
                    settings.smtp_port,
                    settings.smtp_username,
                    settings.smtp_password,
                    security=settings.smtp_security,
                    from_addr=settings.smtp_from or None,
                )
            )
        elif p not in ("resend", "brevo", "smtp"):
            raise RuntimeError(f"EMAIL_PROVIDER_ORDER chứa nhà cung cấp lạ: {p}")
    if not out:
        raise RuntimeError(
            "EMAIL_SENDER=real cần RESEND_API_KEY, BREVO_API_KEY hoặc SMTP_USERNAME + SMTP_PASSWORD"
        )
    return out
