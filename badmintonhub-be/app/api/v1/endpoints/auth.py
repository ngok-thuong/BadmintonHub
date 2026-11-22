"""/auth/* (F01 §7). Routers stay thin: parse, call one service method, commit."""

import dataclasses
from typing import Annotated

from fastapi import APIRouter, Depends, Request, Response, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.deps import (
    Current,
    DbSession,
    RedisDep,
    client_meta,
    get_current_auth,
    installation_id_header,
)
from app.core.errors import AppError
from app.integrations.sms import OtpSender, get_otp_senders
from app.schemas.auth import (
    AuthResponse,
    DeviceIn,
    LinkConfirmIn,
    LoginRequest,
    OtpRequestIn,
    OtpRequestOut,
    OtpResendIn,
    OtpVerifyIn,
    RefreshRequest,
    RegisterRequest,
    SocialLoginRequest,
    UserOut,
)
from app.services.identity.auth import AuthService, user_out
from app.services.identity.devices import DeviceInfo
from app.services.identity.otp import OtpSent, OtpService
from app.services.identity.phone import normalize_vn_phone
from app.services.identity.social import SocialProfile, SocialVerifier, get_social_verifiers

router = APIRouter(prefix="/auth", tags=["auth"])

Senders = Annotated[dict[str, OtpSender], Depends(get_otp_senders)]
Verifiers = Annotated[dict[str, SocialVerifier], Depends(get_social_verifiers)]
InstallationId = Annotated[str | None, Depends(installation_id_header)]
_optional_bearer = HTTPBearer(auto_error=False)


def _device(d: DeviceIn | None) -> DeviceInfo | None:
    return DeviceInfo(**d.model_dump()) if d else None


def _auth(
    db: DbSession, redis: RedisDep, request: Request, device: DeviceIn | None = None
) -> AuthService:
    ip, ua = client_meta(request)
    return AuthService(db, redis, ip=ip, user_agent=ua, device=_device(device))


def _otp(
    db: DbSession, redis: RedisDep, senders: Senders, request: Request, inst: InstallationId
) -> OtpService:
    ip, _ = client_meta(request)
    return OtpService(db, redis, senders, ip=ip, installation_id=inst)


Otp = Annotated[OtpService, Depends(_otp)]


def _otp_out(sent: OtpSent) -> OtpRequestOut:
    return OtpRequestOut(
        challenge_id=sent.challenge.id,
        expires_at=sent.challenge.expires_at,
        resend_after_s=sent.resend_after_s,
        masked=sent.masked,
        channel=sent.challenge.channel,
        debug_code=sent.debug_code,
    )


# ------------------------------------------------------------------- OTP
@router.post("/otp/request", response_model=OtpRequestOut)
async def otp_request(
    body: OtpRequestIn,
    otp: Otp,
    db: DbSession,
    redis: RedisDep,
    request: Request,
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_optional_bearer)],
) -> OtpRequestOut:
    if body.link_token:
        user, _ = await _auth(db, redis, request).pending_link(body.link_token)
        assert user.phone_e164
        sent = await otp.request(user.phone_e164, body.channel, "link_account", user.id)
    elif body.purpose == "link_phone":
        auth = await get_current_auth(db, redis, creds)
        phone = normalize_vn_phone(body.phone_e164 or "")
        sent = await otp.request(phone, body.channel, "link_phone", auth.user.id)
    else:
        phone = normalize_vn_phone(body.phone_e164 or "")
        sent = await otp.request(phone, body.channel, "login")
    await db.commit()
    return _otp_out(sent)


@router.post("/otp/resend", response_model=OtpRequestOut)
async def otp_resend(body: OtpResendIn, otp: Otp, db: DbSession) -> OtpRequestOut:
    sent = await otp.resend(body.challenge_id, body.channel)
    await db.commit()
    return _otp_out(sent)


@router.post("/otp/verify", response_model=AuthResponse)
async def otp_verify(
    body: OtpVerifyIn, otp: Otp, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    ch = await otp.verify(body.challenge_id, body.code, ("login",))
    res = await _auth(db, redis, request, body.device).phone_login(ch)
    await db.commit()
    return res


@router.post("/link/confirm", response_model=AuthResponse)
async def link_confirm(
    body: LinkConfirmIn, otp: Otp, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    svc = _auth(db, redis, request, body.device)
    await svc.pending_link(body.link_token)  # LINK_TOKEN_EXPIRED before burning the code
    ch = await otp.verify(body.challenge_id, body.code, ("link_account",))
    res = await svc.confirm_link(body.link_token, ch)
    await db.commit()
    return res


# --------------------------------------------------------------- social
async def verify_social(
    verifiers: dict[str, SocialVerifier],
    provider: str,
    token: str,
    nonce: str | None,
    authorization_code: str | None = None,
    full_name: str | None = None,
) -> SocialProfile:
    verifier = verifiers.get(provider)
    if verifier is None:
        raise AppError(422, "PROVIDER_UNSUPPORTED", "Nhà cung cấp không được hỗ trợ.")
    if hasattr(verifier, "code") and authorization_code:
        verifier.code = authorization_code
    profile = await verifier.verify(token, nonce)
    if not profile.name and full_name and full_name.strip():
        profile = dataclasses.replace(profile, name=full_name.strip())
    return profile


@router.post("/social", response_model=AuthResponse)
async def social(
    body: SocialLoginRequest, verifiers: Verifiers, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    profile = await verify_social(
        verifiers, body.provider, body.token, body.nonce, body.authorization_code, body.full_name
    )
    res = await _auth(db, redis, request, body.device).social_login(profile)
    await db.commit()
    return res


# ------------------------------------------------------- email/password
@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(
    body: RegisterRequest, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    res = await _auth(db, redis, request, body.device).register(
        body.email, body.password, body.full_name
    )
    await db.commit()
    return res


@router.post("/login", response_model=AuthResponse)
async def login(
    body: LoginRequest, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    res = await _auth(db, redis, request, body.device).login(body.email, body.password)
    await db.commit()
    return res


# --------------------------------------------------------- session
@router.post("/refresh", response_model=AuthResponse)
async def refresh(
    body: RefreshRequest, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    res = await _auth(db, redis, request).refresh(body.refresh_token)
    await db.commit()
    return res


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(auth: Current, db: DbSession, redis: RedisDep, request: Request) -> Response:
    await _auth(db, redis, request).logout(auth.session_id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/logout-all", status_code=status.HTTP_204_NO_CONTENT)
async def logout_all(auth: Current, db: DbSession, redis: RedisDep, request: Request) -> Response:
    await _auth(db, redis, request).logout_all(auth.user.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/me", response_model=UserOut)
async def me(auth: Current) -> UserOut:
    return user_out(auth.user)
