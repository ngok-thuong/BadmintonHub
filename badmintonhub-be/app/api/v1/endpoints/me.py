"""/me/* (F01 UC-01-04…07, F02 core): profile, onboarding, settings, devices, sessions,
identities, step-up, account deletion."""

import unicodedata
import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Request, Response, status

from app.api.v1.endpoints.auth import Otp, Verifiers, verify_social
from app.core.deps import Current, DbSession, Onboarded, RedisDep, StepUpToken, client_meta
from app.core.errors import AppError
from app.integrations.email import mask_email
from app.schemas.auth import (
    AuthSessionOut,
    IdentityOut,
    LinkIdentityIn,
    SetPasswordIn,
    StepUpCompleteIn,
    StepUpStartIn,
    StepUpStartOut,
    StepUpTokenOut,
    UserOut,
)
from app.schemas.me import (
    DeleteMeIn,
    DeletionCheckOut,
    DeviceOut,
    DevicePut,
    MeOut,
    NotifyPrefs,
    OnboardingCompleteIn,
    OnboardingProfileIn,
    ProfileOut,
    ProfilePatch,
    RatingOut,
    SettingsOut,
    SettingsPatch,
)
from app.services.clubs.membership import MembershipService
from app.services.identity.auth import PASSWORD_STEP_UP_PURPOSE, AuthService, user_out
from app.services.identity.devices import DeviceInfo, DeviceService
from app.services.identity.phone import mask_phone
from app.services.profile.service import ProfileService
from app.services.rating.service import RatingService, tier_for
from app.services.rbac.step_up import StepUpService, step_up_channel

router = APIRouter(prefix="/me", tags=["me"])


def _auth_svc(db: DbSession, redis: RedisDep, request: Request) -> AuthService:
    ip, ua = client_meta(request)
    return AuthService(db, redis, ip=ip, user_agent=ua)


Auth = Annotated[AuthService, Depends(_auth_svc)]


async def build_me(db: DbSession, auth: Current) -> MeOut:
    profiles = ProfileService(db)
    p = await profiles.profile(auth.user.id)
    s = await profiles.settings(auth.user.id)
    pr = await RatingService(db).current_rating(auth.user.id)
    rating = None
    if pr is not None:
        t = tier_for(pr.rating)
        rating = RatingOut(
            season_id=pr.season_id,
            rating=pr.rating,
            peak_rating=pr.peak_rating,
            games_played=pr.games_played,
            wins=pr.wins,
            provisional=pr.provisional_left > 0,
            provisional_left=pr.provisional_left,
            tier_code=t.code,
            tier_name=t.name,
            tier_progress_pct=t.progress_pct,
            next_tier_name=t.next_name,
            to_next_tier=t.to_next,
        )
    return MeOut(
        user=user_out(auth.user),
        profile=ProfileOut.model_validate(p),
        rating=rating,
        settings=_settings_out(s),
        onboarding_step="done" if p.onboarded_at else "profile",
    )


def _settings_out(s: object) -> SettingsOut:
    out = SettingsOut.model_validate(s, from_attributes=True)
    out.notify = NotifyPrefs(**(getattr(s, "notify", None) or {}))
    return out


# ---------------------------------------------------------------- profile
@router.get("", response_model=MeOut)
async def get_me(auth: Current, db: DbSession) -> MeOut:
    res = await build_me(db, auth)
    await db.commit()  # lazily-created rows for legacy users
    return res


@router.patch("/profile", response_model=MeOut)
async def patch_profile(body: ProfilePatch, auth: Onboarded, db: DbSession) -> MeOut:
    await ProfileService(db).update_profile(auth.user.id, body.model_dump(exclude_unset=True))
    res = await build_me(db, auth)
    await db.commit()
    return res


@router.get("/settings", response_model=SettingsOut)
async def get_settings(auth: Current, db: DbSession) -> SettingsOut:
    s = await ProfileService(db).settings(auth.user.id)
    await db.commit()
    return _settings_out(s)


@router.patch("/settings", response_model=SettingsOut)
async def patch_settings(body: SettingsPatch, auth: Current, db: DbSession) -> SettingsOut:
    changes = body.model_dump(exclude_unset=True)
    if body.notify is not None:
        changes["notify"] = body.notify.model_dump(exclude_none=True)
    s = await ProfileService(db).update_settings(auth.user.id, changes)
    await db.commit()
    return _settings_out(s)


# ------------------------------------------------------------- onboarding
@router.put("/onboarding/profile", response_model=MeOut)
async def onboarding_profile(body: OnboardingProfileIn, auth: Current, db: DbSession) -> MeOut:
    await ProfileService(db).submit_onboarding(auth.user.id, **body.model_dump())
    res = await build_me(db, auth)
    await db.commit()
    return res


@router.post("/onboarding:complete", status_code=status.HTTP_204_NO_CONTENT)
async def onboarding_complete(body: OnboardingCompleteIn, auth: Current, db: DbSession) -> Response:
    await ProfileService(db).complete_onboarding(auth.user.id, body.club_choice)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------------------------------------------------------------- devices
@router.put("/devices/{installation_id}", response_model=DeviceOut)
async def put_device(
    installation_id: uuid.UUID, body: DevicePut, auth: Current, db: DbSession
) -> DeviceOut:
    dev, _ = await DeviceService(db).upsert(
        auth.user.id, DeviceInfo(installation_id=installation_id, **body.model_dump())
    )
    await db.commit()
    return DeviceOut(
        id=dev.id,
        installation_id=dev.installation_id,
        platform=dev.platform,
        app_version=dev.app_version,
        has_push_token=dev.push_token is not None,
        last_active_at=dev.last_active_at,
    )


# --------------------------------------------------------------- sessions
@router.get("/auth-sessions", response_model=list[AuthSessionOut])
async def list_sessions(auth: Current, svc: Auth) -> list[AuthSessionOut]:
    return [
        AuthSessionOut(
            id=s.id,
            current=s.id == auth.session_id,
            platform=d.platform if d else None,
            app_version=d.app_version if d else None,
            ip=s.ip,
            user_agent=s.user_agent,
            created_at=s.created_at,
            last_active_at=s.last_active_at,
        )
        for s, d in await svc.list_sessions(auth.user.id)
    ]


@router.delete("/auth-sessions/{session_id}", status_code=status.HTTP_204_NO_CONTENT)
async def revoke_session(
    session_id: uuid.UUID, auth: Current, svc: Auth, db: DbSession
) -> Response:
    await svc.revoke_session(auth.user.id, session_id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ------------------------------------------------------------- identities
def _identities(user_out_: UserOut, auth: Current) -> list[IdentityOut]:
    return [
        IdentityOut(
            id=i.id,
            provider=i.provider,
            display=(
                mask_phone(i.provider_uid)
                if i.provider == "phone"
                else mask_email(i.provider_uid)
                if i.provider == "email"
                else i.provider_email
            ),
            linked_at=i.linked_at,
        )
        for i in sorted(auth.user.identities, key=lambda i: i.linked_at)
    ]


@router.get("/identities", response_model=list[IdentityOut])
async def list_identities(auth: Current) -> list[IdentityOut]:
    return _identities(user_out(auth.user), auth)


@router.post("/identities", response_model=list[IdentityOut], status_code=status.HTTP_201_CREATED)
async def link_identity(
    body: LinkIdentityIn, auth: Current, svc: Auth, otp: Otp, verifiers: Verifiers, db: DbSession
) -> list[IdentityOut]:
    if body.provider == "phone":
        if body.challenge_id is None or body.code is None:
            raise AppError(422, "VALIDATION_ERROR", "Thiếu challenge_id hoặc code.")
        ch = await otp.verify(body.challenge_id, body.code, ("link_phone",))
        if ch.user_id != auth.user.id:
            raise AppError(400, "OTP_INVALID", "Mã không đúng, vui lòng thử lại.")
        await svc.link_phone(auth.user, ch)
    elif body.provider == "email":
        if body.challenge_id is None or body.code is None:
            raise AppError(422, "VALIDATION_ERROR", "Thiếu challenge_id hoặc code.")
        ch = await otp.verify(body.challenge_id, body.code, ("link_email",))
        if ch.user_id != auth.user.id:
            raise AppError(400, "OTP_INVALID", "Mã không đúng, vui lòng thử lại.")
        await svc.link_email(auth.user, ch)
    else:
        if not body.token:
            raise AppError(422, "VALIDATION_ERROR", "Thiếu token của nhà cung cấp.")
        profile = await verify_social(verifiers, body.provider, body.token, body.nonce)
        await svc.link_social(auth.user, profile)
    await db.commit()
    return _identities(user_out(auth.user), auth)


@router.delete("/identities/{identity_id}", response_model=list[IdentityOut])
async def unlink_identity(
    identity_id: uuid.UUID,
    auth: Current,
    svc: Auth,
    otp: Otp,
    db: DbSession,
    step_up_token: StepUpToken = None,
) -> list[IdentityOut]:
    await StepUpService(db, otp).consume(auth.user, "identity.unlink", step_up_token)
    await svc.unlink(auth.user, identity_id)
    await db.commit()
    return _identities(user_out(auth.user), auth)


# --------------------------------------------------------------- password
@router.post("/password", status_code=status.HTTP_204_NO_CONTENT)
async def set_password(
    body: SetPasswordIn, auth: Current, svc: Auth, otp: Otp, db: DbSession
) -> Response:
    """F01 BR-01-47: set the first password or change it. Re-authentication: a fresh session
    (first password), ``current_password`` (change) or a step-up token for
    ``purpose="password.change"`` (both)."""

    async def step_up() -> object:
        return await StepUpService(db, otp).consume(
            auth.user, PASSWORD_STEP_UP_PURPOSE, body.step_up_token
        )

    await svc.set_password(
        auth.user, auth.session_id, body.password, body.current_password, step_up
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------------------------------------------------------------- step-up
@router.post("/step-up", response_model=StepUpStartOut, status_code=status.HTTP_201_CREATED)
async def step_up_start(
    body: StepUpStartIn, auth: Current, otp: Otp, db: DbSession
) -> StepUpStartOut:
    started = await StepUpService(db, otp).start(
        auth.user, body.purpose, body.payload_hash, body.club_id
    )
    await db.commit()
    await otp.dispatch_pending()
    return StepUpStartOut(
        challenge_id=started.challenge.id,
        methods=["otp"],
        channel="email" if started.channel == "email" else "sms",
        masked_phone=started.masked if started.channel == "sms" else None,
        masked_email=started.masked if started.channel == "email" else None,
        expires_at=started.challenge.expires_at,
        resend_after_s=started.resend_after_s,
        debug_code=started.debug_code,
    )


@router.post("/step-up/{challenge_id}:complete", response_model=StepUpTokenOut)
async def step_up_complete(
    challenge_id: uuid.UUID, body: StepUpCompleteIn, auth: Current, otp: Otp, db: DbSession
) -> StepUpTokenOut:
    token, ttl = await StepUpService(db, otp).complete(auth.user, challenge_id, body.otp)
    await db.commit()
    return StepUpTokenOut(step_up_token=token, expires_in=ttl)


# ------------------------------------------------------- account deletion
async def _deletion_blockers(db: DbSession, auth: Current) -> list[dict[str, str]]:
    roles = await MembershipService(db).admin_roles_of(auth.user.id)
    return [{"club_id": str(c.id), "club_name": c.name, "role": r} for c, r in roles]


@router.get("/deletion-check", response_model=DeletionCheckOut)
async def deletion_check(auth: Current, db: DbSession) -> DeletionCheckOut:
    blockers = await _deletion_blockers(db, auth)  # BR-02-23
    return DeletionCheckOut(
        can_delete=not blockers,
        blockers=blockers,
        warnings=[],
        requires_step_up=step_up_channel(auth.user) is not None,
    )


@router.delete("", status_code=status.HTTP_202_ACCEPTED)
async def delete_me(
    body: DeleteMeIn,
    auth: Current,
    svc: Auth,
    otp: Otp,
    db: DbSession,
    step_up_token: StepUpToken = None,
) -> Response:
    if unicodedata.normalize("NFC", body.confirm.strip()).upper() != "XOÁ":
        raise AppError(422, "CONFIRMATION_MISMATCH", "Gõ XOÁ để xác nhận xoá tài khoản.")
    blockers = await _deletion_blockers(db, auth)
    if blockers:
        raise AppError(
            409,
            "ROLE_TRANSFER_REQUIRED",
            "Bạn đang giữ vai trò quản trị ở CLB. Hãy chuyển giao trước khi xoá.",
            {"clubs": blockers},
        )
    if step_up_channel(auth.user) is not None:
        await StepUpService(db, otp).consume(auth.user, "account.delete", step_up_token)
    await svc.delete_account(auth.user)
    await db.commit()
    return Response(status_code=status.HTTP_202_ACCEPTED)
