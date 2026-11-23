"""Server-side verification of provider tokens. Each verifier returns a SocialProfile
or raises AppError. They are injected through `get_social_verifiers` so tests can mock them."""

import asyncio
import hashlib
import hmac
from dataclasses import dataclass
from typing import Protocol

import httpx
import jwt
from google.auth.exceptions import GoogleAuthError
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token

from app.core.config import settings
from app.core.errors import AppError


@dataclass(frozen=True)
class SocialProfile:
    provider: str
    uid: str
    email: str | None
    email_verified: bool
    name: str | None
    picture: str | None


class SocialVerifier(Protocol):
    async def verify(self, token: str, nonce: str | None = None) -> SocialProfile: ...


def nonce_matches(claim: object, nonce: str | None) -> bool:
    """App sends sha256(nonce) to the SDK and the raw nonce to us (F01 UC-01-02 step 1);
    older clients pass the raw nonce through. Accept both."""
    if nonce is None:
        return True
    if not isinstance(claim, str):
        return False
    hashed = hashlib.sha256(nonce.encode()).hexdigest()
    return hmac.compare_digest(claim, nonce) or hmac.compare_digest(claim, hashed)


def _not_configured(what: str) -> AppError:
    return AppError(
        503,
        "PROVIDER_NOT_CONFIGURED",
        f"Đăng nhập {what} chưa được cấu hình trên máy chủ.",
    )


def _invalid(msg: str = "Token đăng nhập không hợp lệ hoặc đã hết hạn.") -> AppError:
    return AppError(401, "SOCIAL_TOKEN_INVALID", msg)


class GoogleVerifier:
    ISSUERS = {"accounts.google.com", "https://accounts.google.com"}

    async def verify(self, token: str, nonce: str | None = None) -> SocialProfile:
        audiences = settings.google_client_ids
        if not audiences:
            raise _not_configured("Google")
        try:
            # Blocking HTTP (JWKS fetch, cached by google-auth) -> keep off the event loop.
            claims = await asyncio.to_thread(
                google_id_token.verify_oauth2_token,
                token,
                google_requests.Request(),
                audiences,
            )
        except (ValueError, GoogleAuthError):
            raise _invalid() from None
        if claims.get("iss") not in self.ISSUERS:
            raise _invalid()
        if not nonce_matches(claims.get("nonce"), nonce):
            raise _invalid("Nonce không khớp.")
        return SocialProfile(
            provider="google",
            uid=str(claims["sub"]),
            email=claims.get("email"),
            email_verified=bool(claims.get("email_verified")),
            name=claims.get("name"),
            picture=claims.get("picture"),
        )


class FacebookVerifier:
    """Two token shapes (F01 UC-01-02):

    - **Android / classic login:** a user ``access_token``. Checked with Graph ``debug_token``
      (valid AND issued for our app) then ``/me`` with ``appsecret_proof``.
    - **iOS Limited Login** (default on iOS 17+ with ATT off): an OIDC ``authentication_token``
      (JWT). Verified offline against Facebook's JWKS: iss, aud = our app id, exp, nonce.
    """

    LIMITED_ISSUERS = ["https://www.facebook.com", "https://facebook.com"]
    _jwks = jwt.PyJWKClient(
        "https://limited.facebook.com/.well-known/oauth/openid/jwks/",
        cache_keys=True,
        lifespan=3600,
    )

    async def verify(self, token: str, nonce: str | None = None) -> SocialProfile:
        if token.count(".") == 2:
            return await self._limited(token, nonce)
        return await self._graph(token)

    async def _limited(self, token: str, nonce: str | None) -> SocialProfile:
        app_id = settings.facebook_app_id
        if not app_id:
            raise _not_configured("Facebook")
        try:
            key = await asyncio.to_thread(self._jwks.get_signing_key_from_jwt, token)
            claims = jwt.decode(
                token,
                key.key,
                algorithms=["RS256"],
                audience=app_id,
                issuer=self.LIMITED_ISSUERS,
                options={"require": ["exp", "iat", "sub", "aud", "iss"]},
            )
        except (jwt.PyJWTError, jwt.PyJWKClientError):
            raise _invalid() from None
        # Limited Login always carries the nonce the app generated; require it.
        if nonce is None or not nonce_matches(claims.get("nonce"), nonce):
            raise _invalid("Nonce không khớp.")
        return SocialProfile(
            provider="facebook",
            uid=str(claims["sub"]),
            email=claims.get("email"),
            # Facebook does not state that this email is confirmed: never use it to match an
            # existing account (BR-01-10 row 5).
            email_verified=False,
            name=claims.get("name"),
            picture=claims.get("picture"),
        )

    async def _graph(self, token: str) -> SocialProfile:
        app_id, secret = settings.facebook_app_id, settings.facebook_app_secret
        if not app_id or not secret:
            raise _not_configured("Facebook")
        base = f"https://graph.facebook.com/{settings.facebook_graph_version}"
        try:
            async with httpx.AsyncClient(timeout=10) as client:
                dbg = await client.get(
                    f"{base}/debug_token",
                    params={"input_token": token, "access_token": f"{app_id}|{secret}"},
                )
                data = dbg.json().get("data", {}) if dbg.status_code == 200 else {}
                # Token must be valid AND issued for OUR app (prevents token substitution).
                if not data.get("is_valid") or str(data.get("app_id")) != app_id:
                    raise _invalid()
                proof = hmac.new(secret.encode(), token.encode(), hashlib.sha256).hexdigest()
                me = await client.get(
                    f"{base}/me",
                    params={
                        "fields": "id,name,email,picture.type(large)",
                        "access_token": token,
                        "appsecret_proof": proof,
                    },
                )
        except httpx.HTTPError:
            raise AppError(502, "PROVIDER_UNAVAILABLE", "Không kết nối được Facebook.") from None
        if me.status_code != 200:
            raise _invalid()
        info = me.json()
        if str(info.get("id")) != str(data.get("user_id")):
            raise _invalid()
        picture = ((info.get("picture") or {}).get("data") or {}).get("url")
        email = info.get("email")
        # Graph only returns an email Facebook has confirmed for the account.
        return SocialProfile(
            provider="facebook",
            uid=str(info["id"]),
            email=email,
            email_verified=bool(email),
            name=info.get("name"),
            picture=picture,
        )


def get_social_verifiers() -> dict[str, SocialVerifier]:
    return {"google": GoogleVerifier(), "facebook": FacebookVerifier()}
