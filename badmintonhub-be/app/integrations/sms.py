"""OTP delivery adapters (SMS, Zalo ZNS). ``console`` prints the code to the API log in dev
(ARCHITECTURE §9: SMS_PROVIDER=console). Real providers plug in behind the same protocol."""

from typing import Any, Protocol

import httpx
import structlog

from app.core.config import settings

log = structlog.get_logger("otp")


class DeliveryError(Exception):
    """Provider rejected / failed to deliver (-> SMS_DELIVERY_FAILED)."""


class ChannelUnavailable(Exception):
    """Phone has no account on that channel (-> CHANNEL_UNAVAILABLE, fallback sms)."""


class OtpSender(Protocol):
    async def send(self, phone_e164: str, code: str) -> None: ...


def sms_text(code: str) -> str:
    # Android SMS Retriever needs the <#> prefix + app hash at the end (F01 §9).
    return f"<#> Ma SmashClub: {code}. Hieu luc 5 phut. Khong chia se ma nay."


class ConsoleSms:
    async def send(self, phone_e164: str, code: str) -> None:
        # Dev only: this is the one place an OTP is ever written to a log.
        print(f"[DEV SMS] to {phone_e164}: {sms_text(code)}", flush=True)  # noqa: T201
        log.info("otp_sent_console", channel="sms", phone_tail=phone_e164[-3:])


class ConsoleZalo:
    async def send(self, phone_e164: str, code: str) -> None:
        print(f"[DEV ZALO] to {phone_e164}: ma OTP {code}", flush=True)  # noqa: T201
        log.info("otp_sent_console", channel="zalo", phone_tail=phone_e164[-3:])


class DisabledChannel:
    async def send(self, phone_e164: str, code: str) -> None:
        raise ChannelUnavailable()


def _local_84(phone_e164: str) -> str:
    """``+84901234567`` -> ``84901234567`` (format both VN providers accept)."""
    return phone_e164.lstrip("+")


class _HttpSms:
    """Shared HTTP plumbing. Never logs the code or the full phone number."""

    timeout_s = 10.0

    def __init__(self, client: httpx.AsyncClient | None = None) -> None:
        self._client = client

    async def _post(self, url: str, **kw: Any) -> dict[str, Any]:
        try:
            if self._client is not None:
                r = await self._client.post(url, timeout=self.timeout_s, **kw)
            else:
                async with httpx.AsyncClient() as c:
                    r = await c.post(url, timeout=self.timeout_s, **kw)
            r.raise_for_status()
            data = r.json()
        except (httpx.HTTPError, ValueError) as e:
            log.warning("sms_http_failed", provider=type(self).__name__, error=type(e).__name__)
            raise DeliveryError(type(e).__name__) from None
        if not isinstance(data, dict):
            raise DeliveryError("bad_response")
        return data


class SpeedSms(_HttpSms):
    """speedsms.vn REST v1: ``POST /index.php/sms/send``, HTTP Basic (access token, "x").
    ``sms_type``: 2 = CSKH (fixed number), 3 = brandname, 4 = random mobile, 5 = Zalo OA."""

    url = "https://api.speedsms.vn/index.php/sms/send"

    def __init__(
        self,
        access_token: str,
        sender: str = "",
        sms_type: int = 2,
        client: httpx.AsyncClient | None = None,
    ) -> None:
        super().__init__(client)
        self.access_token = access_token
        self.sender = sender
        self.sms_type = sms_type

    async def send(self, phone_e164: str, code: str) -> None:
        body: dict[str, Any] = {
            "to": [_local_84(phone_e164)],
            "content": sms_text(code),
            "sms_type": self.sms_type,
        }
        if self.sender:
            body["sender"] = self.sender
        data = await self._post(self.url, json=body, auth=(self.access_token, "x"))
        if data.get("status") != "success":
            log.warning("sms_rejected", provider="speedsms", code=data.get("code"))
            raise DeliveryError(f"speedsms:{data.get('code')}")
        log.info("otp_sent", provider="speedsms", phone_tail=phone_e164[-3:])


class EsmsVn(_HttpSms):
    """esms.vn REST: ``SendMultipleMessage_V4_post_json``; ``CodeResult == "100"`` = accepted.
    ``sms_type``: 2 = brandname CSKH (needs ``brandname``), 8 = fixed-number notification."""

    url = "https://rest.esms.vn/MainService.svc/json/SendMultipleMessage_V4_post_json/"

    def __init__(
        self,
        api_key: str,
        secret_key: str,
        brandname: str = "",
        sms_type: str = "8",
        client: httpx.AsyncClient | None = None,
    ) -> None:
        super().__init__(client)
        self.api_key = api_key
        self.secret_key = secret_key
        self.brandname = brandname
        self.sms_type = sms_type

    async def send(self, phone_e164: str, code: str) -> None:
        body = {
            "ApiKey": self.api_key,
            "SecretKey": self.secret_key,
            "Phone": _local_84(phone_e164),
            "Content": sms_text(code),
            "SmsType": self.sms_type,
            "IsUnicode": "0",
        }
        if self.brandname:
            body["Brandname"] = self.brandname
        data = await self._post(self.url, json=body)
        if str(data.get("CodeResult")) != "100":
            log.warning("sms_rejected", provider="esms", code=data.get("CodeResult"))
            raise DeliveryError(f"esms:{data.get('CodeResult')}")
        log.info("otp_sent", provider="esms", phone_tail=phone_e164[-3:])


def build_sms_sender(provider: str | None = None) -> OtpSender:
    provider = (provider or settings.sms_provider).lower()
    if provider == "console":
        return ConsoleSms()
    if provider == "speedsms":
        if not settings.speedsms_access_token:
            raise RuntimeError("SMS_PROVIDER=speedsms cần SPEEDSMS_ACCESS_TOKEN")
        return SpeedSms(
            settings.speedsms_access_token, settings.speedsms_sender, settings.speedsms_sms_type
        )
    if provider == "esms":
        if not (settings.esms_api_key and settings.esms_secret_key):
            raise RuntimeError("SMS_PROVIDER=esms cần ESMS_API_KEY và ESMS_SECRET_KEY")
        return EsmsVn(
            settings.esms_api_key,
            settings.esms_secret_key,
            settings.esms_brandname,
            settings.esms_sms_type,
        )
    raise RuntimeError(f"SMS_PROVIDER={provider} không được hỗ trợ (console|esms|speedsms)")


def get_otp_senders() -> dict[str, OtpSender]:
    zalo: OtpSender = ConsoleZalo() if settings.zalo_provider == "console" else DisabledChannel()
    return {"sms": build_sms_sender(), "zalo": zalo}
