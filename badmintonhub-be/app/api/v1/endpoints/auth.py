"""/auth/* (F01 §7). Routers stay thin: parse, call one service method, commit."""

import dataclasses
import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Header, Request, Response, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.config import settings
from app.core.deps import (
    Current,
    DbSession,
    RedisDep,
    client_meta,
    get_current_auth,
    installation_id_header,
)
from app.core.errors import AppError
from app.integrations.attestation import (
    AppCheckVerifier,
    CaptchaVerifier,
    get_app_check_verifier,
    get_captcha_verifier,
)
from app.integrations.sms import OtpSender, get_otp_senders
from app.schemas.auth import (
    AuthResponse,
    DeviceIn,
    LinkConfirmIn,
    OtpRequestIn,
    OtpRequestOut,
    OtpResendIn,
    OtpStatusOut,
    OtpVerifyIn,
    PasswordLoginIn,
    PasswordResetIn,
    RefreshRequest,
    SocialLoginRequest,
    UserOut,
)
from app.services.identity.auth import AuthService, user_out
from app.services.identity.devices import DeviceInfo
from app.services.identity.email_delivery import EmailDispatcher, get_email_dispatcher
from app.services.identity.otp import OtpSent, OtpService, login_method_disabled
from app.services.identity.phone import normalize_vn_phone
from app.services.identity.social import SocialProfile, SocialVerifier, get_social_verifiers

router = APIRouter(prefix="/auth", tags=["auth"])

Senders = Annotated[dict[str, OtpSender], Depends(get_otp_senders)]
Verifiers = Annotated[dict[str, SocialVerifier], Depends(get_social_verifiers)]
InstallationId = Annotated[str | None, Depends(installation_id_header)]
EmailDispatcherDep = Annotated[EmailDispatcher, Depends(get_email_dispatcher)]
AppCheckDep = Annotated[AppCheckVerifier | None, Depends(get_app_check_verifier)]
CaptchaDep = Annotated[CaptchaVerifier, Depends(get_captcha_verifier)]
_optional_bearer = HTTPBearer(auto_error=False)


def _device(d: DeviceIn | None) -> DeviceInfo | None:
    return DeviceInfo(**d.model_dump()) if d else None


def _auth(
    db: DbSession, redis: RedisDep, request: Request, device: DeviceIn | None = None
) -> AuthService:
    ip, ua = client_meta(request)
    return AuthService(db, redis, ip=ip, user_agent=ua, device=_device(device))


def _otp(
    db: DbSession,
    redis: RedisDep,
    senders: Senders,
    email: EmailDispatcherDep,
    app_check: AppCheckDep,
    captcha: CaptchaDep,
    request: Request,
    inst: InstallationId,
) -> OtpService:
    ip, _ = client_meta(request)
    return OtpService(
        db,
        redis,
        senders,
        ip=ip,
        installation_id=inst,
        email=email,
        app_check=app_check,
        captcha=captcha,
    )


Otp = Annotated[OtpService, Depends(_otp)]


def _otp_out(sent: OtpSent) -> OtpRequestOut:
    return OtpRequestOut(
        challenge_id=sent.challenge.id,
        expires_at=sent.challenge.expires_at,
        resend_after_s=sent.resend_after_s,
        masked=sent.masked,
        masked_email=sent.masked if sent.challenge.channel == "email" else None,
        channel=sent.challenge.channel,
        debug_code=sent.debug_code,
    )


def _ensure_method(method: str) -> None:
    if not settings.login_enabled(method):
        raise login_method_disabled(method)


# ------------------------------------------------------------------- OTP
@router.post("/otp/request", response_model=OtpRequestOut)
async def otp_request(
    body: OtpRequestIn,
    otp: Otp,
    db: DbSession,
    redis: RedisDep,
    request: Request,
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_optional_bearer)],
    x_firebase_appcheck: Annotated[str | None, Header(max_length=4096)] = None,
) -> OtpRequestOut:
    if otp.installation_id is None and body.device is not None:
        otp.installation_id = str(body.device.installation_id)
    if body.email:
        if body.purpose == "link_email":
            auth = await get_current_auth(db, redis, creds)
            sent = await otp.request_email(body.email, "link_email", auth.user.id, guest=False)
        elif body.purpose == "reset_password":
            # UC-01-11: same checks and answer whether or not the address has an account; for
            # an unknown one the challenge is a decoy and no email is sent (BR-01-48).
            _ensure_method("password")
            target = await _auth(db, redis, request).reset_target(body.email)
            sent = await otp.request_email(
                body.email,
                "reset_password",
                target.id if target else None,
                app_check_token=x_firebase_appcheck,
                captcha_token=body.captcha_token,
                deliver=target is not None,
            )
        else:
            _ensure_method("email")
            sent = await otp.request_email(
                body.email,
                "login",
                app_check_token=x_firebase_appcheck,
                captcha_token=body.captcha_token,
            )
    elif body.link_token:
        _ensure_method("phone")
        user, _ = await _auth(db, redis, request).pending_link(body.link_token)
        assert user.phone_e164
        sent = await otp.request(user.phone_e164, body.channel, "link_account", user.id)
    elif body.purpose == "link_phone":
        _ensure_method("phone")
        auth = await get_current_auth(db, redis, creds)
        phone = normalize_vn_phone(body.phone_e164 or "")
        sent = await otp.request(phone, body.channel, "link_phone", auth.user.id)
    else:
        _ensure_method("phone")
        phone = normalize_vn_phone(body.phone_e164 or "")
        sent = await otp.request(phone, body.channel, "login")
    await db.commit()
    await otp.dispatch_pending()
    return _otp_out(sent)


@router.post("/otp/resend", response_model=OtpRequestOut)
async def otp_resend(body: OtpResendIn, otp: Otp, db: DbSession) -> OtpRequestOut:
    sent = await otp.resend(body.challenge_id, body.channel)
    await db.commit()
    await otp.dispatch_pending()
    return _otp_out(sent)


@router.get("/otp/{challenge_id}/status", response_model=OtpStatusOut)
async def otp_status(challenge_id: uuid.UUID, otp: Otp) -> OtpStatusOut:
    ch = await otp.status(challenge_id)
    return OtpStatusOut(
        challenge_id=ch.id,
        channel=ch.channel,
        delivery_status=ch.delivery_status,
    )


@router.post("/otp/verify", response_model=AuthResponse)
async def otp_verify(
    body: OtpVerifyIn, otp: Otp, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    ch = await otp.verify(body.challenge_id, body.code, ("login",))
    svc = _auth(db, redis, request, body.device)
    res = await (svc.email_login(ch) if ch.email else svc.phone_login(ch))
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


# ------------------------------------------------------------- password
@router.post("/password/login", response_model=AuthResponse)
async def password_login(
    body: PasswordLoginIn, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    """UC-01-10: email + password, no OTP. Never creates an account (sign-up = email OTP)."""
    _ensure_method("password")
    res = await _auth(db, redis, request, body.device).password_login(body.email, body.password)
    await db.commit()
    return res


@router.post("/password/reset", response_model=AuthResponse)
async def password_reset(
    body: PasswordResetIn, otp: Otp, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    """UC-01-11: forgot-password code + new password; revokes every session, signs in."""
    _ensure_method("password")
    svc = _auth(db, redis, request, body.device)
    await svc.precheck_reset(body.challenge_id, body.password)  # WEAK_PASSWORD before the code
    ch = await otp.verify(body.challenge_id, body.code, ("reset_password",))
    res = await svc.reset_password(ch, body.password)
    await db.commit()
    return res


# --------------------------------------------------------------- social
async def verify_social(
    verifiers: dict[str, SocialVerifier],
    provider: str,
    token: str,
    nonce: str | None,
    full_name: str | None = None,
) -> SocialProfile:
    verifier = verifiers.get(provider)
    if verifier is None:
        raise AppError(422, "PROVIDER_UNSUPPORTED", "Nhà cung cấp không được hỗ trợ.")
    profile = await verifier.verify(token, nonce)
    if not profile.name and full_name and full_name.strip():
        profile = dataclasses.replace(profile, name=full_name.strip())
    return profile


@router.post("/social", response_model=AuthResponse)
async def social(
    body: SocialLoginRequest, verifiers: Verifiers, db: DbSession, redis: RedisDep, request: Request
) -> AuthResponse:
    _ensure_method(body.provider)
    profile = await verify_social(verifiers, body.provider, body.token, body.nonce, body.full_name)
    res = await _auth(db, redis, request, body.device).social_login(profile)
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
