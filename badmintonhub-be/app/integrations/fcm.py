"""Push delivery over FCM HTTP v1 (F11 BR-11-01 … BR-11-14, ASYNC-INTEGRATIONS §3).

``PushSender`` is the seam: ``FcmPushSender`` talks to Firebase (service-account JSON in
``FCM_CREDENTIALS_FILE``), ``NoopPushSender`` only logs. ``get_push_sender`` returns the no-op
whenever credentials are missing, and tests override it, so nothing reaches the network by
accident. The message is one payload for both platforms: FCM hands iOS over to APNs.
"""

import asyncio
import json
from collections.abc import Awaitable, Callable
from dataclasses import dataclass, field
from functools import lru_cache
from typing import Any, Protocol

import httpx
import structlog

from app.core.config import settings

log = structlog.get_logger("push")
FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
# BR-11-14: the token is dead, drop it and never retry.
DEAD_TOKEN_ERRORS = frozenset({"UNREGISTERED", "INVALID_ARGUMENT", "NOT_FOUND"})


@dataclass(frozen=True)
class PushMessage:
    token: str
    title: str
    body: str
    data: dict[str, str] = field(default_factory=dict)  # notification_id, type, route
    priority: str = "normal"  # high | normal (low is never pushed, BR-11-02)
    collapse_key: str | None = None
    channel_id: str = "system"  # Android notification channel = category (BR-11-03)
    thread_id: str | None = None  # iOS thread-id / Android group (BR-11-05)
    badge: int | None = None  # iOS badge = unread count (BR-11-16)
    time_sensitive: bool = False


@dataclass(frozen=True)
class PushResult:
    ok: bool
    error: str | None = None  # FCM error code, e.g. UNREGISTERED

    @property
    def token_dead(self) -> bool:
        return self.error in DEAD_TOKEN_ERRORS


class PushSender(Protocol):
    async def send(self, msg: PushMessage) -> PushResult: ...


class NoopPushSender:
    async def send(self, msg: PushMessage) -> PushResult:
        log.info("push_noop", type=msg.data.get("type"), priority=msg.priority)
        return PushResult(True)


def build_fcm_payload(msg: PushMessage) -> dict[str, Any]:
    """F11 §6.2 payload: notification{title,body}, data, android{...}, apns{...}."""
    android: dict[str, Any] = {
        "priority": "HIGH" if msg.priority == "high" else "NORMAL",
        "notification": {"channel_id": msg.channel_id},
    }
    apns_headers = {"apns-priority": "10" if msg.priority == "high" else "5"}
    aps: dict[str, Any] = {
        "interruption-level": "time-sensitive" if msg.time_sensitive else "active"
    }
    if msg.collapse_key:
        android["collapse_key"] = msg.collapse_key[:64]
        android["notification"]["tag"] = msg.collapse_key[:64]
        apns_headers["apns-collapse-id"] = msg.collapse_key.encode()[:64].decode(errors="ignore")
    if msg.thread_id:
        aps["thread-id"] = msg.thread_id
    if msg.badge is not None:
        aps["badge"] = msg.badge
    return {
        "message": {
            "token": msg.token,
            "notification": {"title": msg.title, "body": msg.body},
            "data": msg.data,
            "android": android,
            "apns": {"headers": apns_headers, "payload": {"aps": aps}},
        }
    }


Sleep = Callable[[float], Awaitable[None]]


class FcmPushSender:
    def __init__(
        self,
        credentials_file: str,
        client: httpx.AsyncClient | None = None,
        sleep: Sleep = asyncio.sleep,
        retry_delays: list[float] | None = None,
    ) -> None:
        self._file = credentials_file
        self._client = client
        self._sleep = sleep
        self._delays = settings.fcm_retry_delay_list if retry_delays is None else retry_delays
        self._creds: Any = None
        self._project_id = json.loads(open(credentials_file).read())["project_id"]  # noqa: SIM115

    def _access_token(self) -> str:
        from google.auth.transport.requests import Request
        from google.oauth2 import service_account

        if self._creds is None:
            self._creds = service_account.Credentials.from_service_account_file(  # type: ignore[no-untyped-call]
                self._file, scopes=[FCM_SCOPE]
            )
        if not self._creds.valid:
            self._creds.refresh(Request())
        return str(self._creds.token)

    async def send(self, msg: PushMessage) -> PushResult:
        url = f"https://fcm.googleapis.com/v1/projects/{self._project_id}/messages:send"
        client = self._client or httpx.AsyncClient(timeout=settings.fcm_timeout_seconds)
        try:
            token = await asyncio.to_thread(self._access_token)
            headers = {"Authorization": f"Bearer {token}"}
            attempt = 0
            while True:
                try:
                    r = await client.post(url, json=build_fcm_payload(msg), headers=headers)
                except httpx.HTTPError as e:
                    status, err = 599, type(e).__name__
                else:
                    if r.status_code == 200:
                        return PushResult(True)
                    status, err = r.status_code, _error_code(r)
                retryable = status == 429 or status >= 500
                if not retryable or attempt >= len(self._delays):
                    if status == 404:
                        err = "UNREGISTERED"
                    log.warning("push_failed", status=status, error=err)
                    return PushResult(False, err)
                await self._sleep(self._delays[attempt])
                attempt += 1
        finally:
            if self._client is None:
                await client.aclose()


def _error_code(r: httpx.Response) -> str:
    try:
        err = r.json()["error"]
        for d in err.get("details", []):
            if d.get("errorCode"):
                return str(d["errorCode"])
        return str(err.get("status", r.status_code))
    except (ValueError, KeyError, TypeError):
        return str(r.status_code)


@lru_cache(maxsize=1)
def _build() -> PushSender:
    if settings.fcm_credentials_file:
        try:
            return FcmPushSender(settings.fcm_credentials_file)
        except (OSError, KeyError, ValueError) as e:
            log.warning("fcm_credentials_unusable", error=type(e).__name__)
    return NoopPushSender()


_override: PushSender | None = None


def set_push_sender(sender: PushSender | None) -> None:
    """Test seam: replaces the sender process-wide (None restores the configured one)."""
    global _override
    _override = sender


def get_push_sender() -> PushSender:
    return _override or _build()
