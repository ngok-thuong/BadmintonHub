"""Server-side verification of provider tokens. Each verifier returns a SocialProfile
or raises AppError. They are injected through `get_social_verifiers` so tests can mock them."""

import asyncio
import hashlib
import hmac
import time
from dataclasses import dataclass
from typing import Protocol

import httpx
import jwt
from google.auth.exceptions import GoogleAuthError
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token

from app.core import security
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
    # Apple refresh token (Fernet-encrypted) kept to revoke on account deletion (BR-01-12).
    refresh_token_enc: str | None = None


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
    async def verify(self, token: str, nonce: str | None = None) -> SocialProfile:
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


class AppleVerifier:
    """Sign in with Apple: verify the identity token against Apple's JWKS (iss, aud, exp,
    nonce). If an ``authorization_code`` is given and server keys are configured, exchange it
    for a refresh token so the grant can be revoked when the account is deleted."""

    ISSUER = "https://appleid.apple.com"
    _jwks = jwt.PyJWKClient("https://appleid.apple.com/auth/keys", cache_keys=True, lifespan=3600)

    def __init__(self, authorization_code: str | None = None, full_name: str | None = None):
        self.code = authorization_code
        self.full_name = full_name

    async def verify(self, token: str, nonce: str | None = None) -> SocialProfile:
        audiences = settings.apple_client_ids
        if not audiences:
            raise _not_configured("Apple")
        try:
            key = await asyncio.to_thread(self._jwks.get_signing_key_from_jwt, token)
            claims = jwt.decode(
                token,
                key.key,
                algorithms=["RS256"],
                audience=audiences,
                issuer=self.ISSUER,
                options={"require": ["exp", "iat", "sub", "aud", "iss"]},
            )
        except (jwt.PyJWTError, jwt.PyJWKClientError):
            raise _invalid() from None
        if not nonce_matches(claims.get("nonce"), nonce):
            raise _invalid("Nonce không khớp.")
        email = claims.get("email")
        verified = claims.get("email_verified") in (True, "true")
        refresh_enc = None
        if self.code:
            rt = await apple_exchange_code(self.code, str(claims["aud"]))
            refresh_enc = security.encrypt_field(rt) if rt else None
        return SocialProfile(
            provider="apple",
            uid=str(claims["sub"]),
            email=email,
            email_verified=bool(email and verified),
            name=(self.full_name or None),
            picture=None,
            refresh_token_enc=refresh_enc,
        )


def _apple_client_secret(client_id: str) -> str | None:
    if not (settings.apple_team_id and settings.apple_key_id and settings.apple_private_key):
        return None
    now = int(time.time())
    return jwt.encode(
        {
            "iss": settings.apple_team_id,
            "iat": now,
            "exp": now + 300,
            "aud": AppleVerifier.ISSUER,
            "sub": client_id,
        },
        settings.apple_private_key,
        algorithm="ES256",
        headers={"kid": settings.apple_key_id},
    )


async def apple_exchange_code(code: str, client_id: str) -> str | None:
    secret = _apple_client_secret(client_id)
    if secret is None:
        return None
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            r = await client.post(
                f"{AppleVerifier.ISSUER}/auth/token",
                data={
                    "client_id": client_id,
                    "client_secret": secret,
                    "code": code,
                    "grant_type": "authorization_code",
                },
            )
    except httpx.HTTPError:
        return None
    return r.json().get("refresh_token") if r.status_code == 200 else None


async def apple_revoke(refresh_token: str, client_id: str) -> bool:
    secret = _apple_client_secret(client_id)
    if secret is None:
        return False
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            r = await client.post(
                f"{AppleVerifier.ISSUER}/auth/revoke",
                data={
                    "client_id": client_id,
                    "client_secret": secret,
                    "token": refresh_token,
                    "token_type_hint": "refresh_token",
                },
            )
    except httpx.HTTPError:
        return False
    return r.status_code == 200


def get_social_verifiers() -> dict[str, SocialVerifier]:
    return {"google": GoogleVerifier(), "facebook": FacebookVerifier(), "apple": AppleVerifier()}
