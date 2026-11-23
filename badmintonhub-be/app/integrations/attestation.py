"""Client attestation for guest OTP requests (F01 UC-01-08 step 4, BR-01-33).

* Firebase App Check: the app sends ``X-Firebase-AppCheck`` (a JWT signed by Firebase).
  Verified against the public JWKS, ``iss = https://firebaseappcheck.googleapis.com/<number>``
  and ``aud`` containing ``projects/<number>``. Only active when FIREBASE_PROJECT_NUMBER is set.
* Cloudflare Turnstile: fallback CAPTCHA, verified with the siteverify endpoint.
"""

import asyncio
from typing import Any, Protocol

import httpx
import jwt
import structlog

from app.core.config import settings

log = structlog.get_logger("attestation")

APP_CHECK_JWKS = "https://firebaseappcheck.googleapis.com/v1/jwks"
APP_CHECK_ISSUER = "https://firebaseappcheck.googleapis.com/"
TURNSTILE_VERIFY = "https://challenges.cloudflare.com/turnstile/v0/siteverify"


class _KeySource(Protocol):
    def get_signing_key_from_jwt(self, token: str) -> Any: ...


class AppCheckVerifier:
    def __init__(self, project_number: str, keys: _KeySource | None = None) -> None:
        self.project_number = project_number
        self._keys = keys

    def _source(self) -> _KeySource:
        if self._keys is None:
            self._keys = jwt.PyJWKClient(APP_CHECK_JWKS, cache_keys=True, lifespan=6 * 3600)
        return self._keys

    def _verify_sync(self, token: str) -> dict[str, Any]:
        key = self._source().get_signing_key_from_jwt(token)
        claims: dict[str, Any] = jwt.decode(
            token,
            key.key,
            algorithms=["RS256"],
            audience=f"projects/{self.project_number}",
            issuer=f"{APP_CHECK_ISSUER}{self.project_number}",
            options={"require": ["exp", "iss", "aud", "sub"]},
        )
        return claims

    async def verify(self, token: str | None) -> bool:
        if not token:
            return False
        try:
            await asyncio.to_thread(self._verify_sync, token)
            return True
        except (jwt.PyJWTError, httpx.HTTPError, ValueError, KeyError) as e:
            log.info("app_check_failed", error=type(e).__name__)
            return False


class CaptchaVerifier(Protocol):
    async def verify(self, token: str, ip: str | None) -> bool: ...


class TurnstileVerifier:
    def __init__(self, secret: str, client: httpx.AsyncClient | None = None) -> None:
        self.secret = secret
        self._client = client

    async def verify(self, token: str, ip: str | None) -> bool:
        if not self.secret:
            # No secret configured: development accepts any token so the flow can be clicked
            # through; elsewhere CAPTCHA can never pass (fail closed).
            return settings.is_dev and bool(token)
        data = {"secret": self.secret, "response": token}
        if ip:
            data["remoteip"] = ip
        try:
            if self._client is not None:
                r = await self._client.post(TURNSTILE_VERIFY, data=data, timeout=5.0)
            else:
                async with httpx.AsyncClient() as c:
                    r = await c.post(TURNSTILE_VERIFY, data=data, timeout=5.0)
            body = r.json()
        except (httpx.HTTPError, ValueError) as e:
            log.warning("turnstile_failed", error=type(e).__name__)
            return False
        return bool(isinstance(body, dict) and body.get("success") is True)


def get_app_check_verifier() -> AppCheckVerifier | None:
    if not settings.firebase_project_number:
        return None
    return _app_check_singleton()


_APP_CHECK: AppCheckVerifier | None = None


def _app_check_singleton() -> AppCheckVerifier:
    global _APP_CHECK
    if _APP_CHECK is None or _APP_CHECK.project_number != settings.firebase_project_number:
        _APP_CHECK = AppCheckVerifier(settings.firebase_project_number)
    return _APP_CHECK


def get_captcha_verifier() -> CaptchaVerifier:
    return TurnstileVerifier(settings.turnstile_secret)
