"""Auth business logic (module M1, F01): phone OTP login, social login + identity merge
(BR-01-10), email/password (out-of-scope extra, kept), refresh rotation (BR-01-22/23),
sessions (BR-01-25), logout (BR-01-24/26), identities (UC-01-07), account deletion T0 (F02)."""

import json
import secrets
import uuid
from dataclasses import dataclass
from datetime import timedelta

from redis.asyncio import Redis
from sqlalchemy import delete, func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import security
from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError, auth_required
from app.core.events import publish
from app.models import AuthSession, Device, OtpChallenge, User, UserIdentity
from app.schemas.auth import AuthResponse, UserOut
from app.services.identity.devices import DeviceInfo, DeviceService
from app.services.identity.phone import mask_phone
from app.services.identity.social import SocialProfile
from app.services.profile.service import ProfileService

LINK_TOKEN_TTL_S = 600
APPLE_RELAY = "privaterelay.appleid.com"


def normalize_email(email: str) -> str:
    return email.strip().lower()


def user_out(user: User) -> UserOut:
    return UserOut(
        id=user.id,
        email=user.email,
        email_verified=user.email_verified_at is not None,
        phone_masked=mask_phone(user.phone_e164) if user.phone_e164 else None,
        full_name=user.full_name,
        avatar_url=user.avatar_url,
        has_password=user.password_hash is not None,
        providers=sorted({i.provider for i in user.identities}),
        created_at=user.created_at,
    )


@dataclass
class PendingLink:
    user_id: uuid.UUID
    provider: str
    uid: str
    email: str | None
    email_verified: bool
    name: str | None
    picture: str | None


class AuthService:
    def __init__(
        self,
        db: AsyncSession,
        redis: Redis | None = None,
        ip: str | None = None,
        user_agent: str | None = None,
        device: DeviceInfo | None = None,
    ) -> None:
        self.db = db
        self.redis = redis
        self.ip = ip
        self.ua = user_agent
        self.device = device

    # ------------------------------------------------------------- phone / OTP
    async def phone_login(self, challenge: OtpChallenge) -> AuthResponse:
        """UC-01-01 step 7: the challenge is already consumed by OtpService.verify."""
        phone = challenge.phone_e164
        user = await self._user_by_phone(phone)
        is_new = False
        if user is None:
            is_new = True
            try:
                async with self.db.begin_nested():
                    user = User(phone_e164=phone)
                    self.db.add(user)
                    await self.db.flush()
                    self.db.add(UserIdentity(user_id=user.id, provider="phone", provider_uid=phone))
                    await self.db.flush()
            except IntegrityError:
                # Concurrent first login with the same phone: the other request won.
                is_new = False
                user = await self._user_by_phone(phone)
                if user is None:
                    raise
            if is_new:
                await ProfileService(self.db).init_user(user.id)
                await self.db.refresh(user, ["identities"])
                publish(self.db, "user.registered", "user", user.id, {"method": "phone"})
        else:
            self._ensure_active(user)
            if not any(i.provider == "phone" for i in user.identities):
                self.db.add(UserIdentity(user_id=user.id, provider="phone", provider_uid=phone))
                await self.db.flush()
                await self.db.refresh(user, ["identities"])
        return await self._issue(user, is_new=is_new, method="phone")

    # ------------------------------------------------------------ email/password
    async def register(self, email: str, password: str, full_name: str) -> AuthResponse:
        email = normalize_email(email)
        if await self._user_by_email(email):
            raise AppError(409, "EMAIL_TAKEN", "Email này đã được đăng ký.")
        user = User(
            email=email, password_hash=security.hash_password(password), full_name=full_name
        )
        self.db.add(user)
        try:
            await self.db.flush()
        except IntegrityError:
            await self.db.rollback()
            raise AppError(409, "EMAIL_TAKEN", "Email này đã được đăng ký.") from None
        await ProfileService(self.db).init_user(user.id, full_name)
        await self.db.refresh(user, ["identities"])
        publish(self.db, "user.registered", "user", user.id, {"method": "email"})
        return await self._issue(user, is_new=True, method="email")

    async def login(self, email: str, password: str) -> AuthResponse:
        user = await self._user_by_email(normalize_email(email))
        ok = security.verify_password(password, user.password_hash if user else None)
        if not user or not ok:
            raise AppError(401, "INVALID_CREDENTIALS", "Email hoặc mật khẩu không đúng.")
        self._ensure_active(user)
        if user.password_hash and security.needs_rehash(user.password_hash):
            user.password_hash = security.hash_password(password)
        return await self._issue(user, method="email")

    # ------------------------------------------------------------------- social
    async def social_login(self, profile: SocialProfile) -> AuthResponse:
        identity = await self._identity(profile.provider, profile.uid)
        is_new = False
        if identity:
            user = await self.db.get(User, identity.user_id)
            assert user is not None
        else:
            user = None
            email = normalize_email(profile.email) if profile.email else None
            # BR-01-10 (5): Apple relay / unverified emails never match an account.
            matchable = bool(email and profile.email_verified and not email.endswith(APPLE_RELAY))
            if matchable and email:
                user = await self._user_by_email(email)
            if user:
                self._ensure_active(user)
                if user.phone_e164:
                    # BR-01-10 (4): never merge silently into a phone account.
                    await self._start_link(user, profile, email)
                if user.email_verified_at is None:
                    # The email was never proven by whoever registered it with a password.
                    # Proven now by the provider -> drop that password (no squatter access).
                    user.password_hash = None
                    user.email_verified_at = utcnow()
            else:
                is_new = True
                user = User(
                    # Unverified provider email is not trusted/claimed as the account email.
                    email=email if (email and profile.email_verified) else None,
                    email_verified_at=utcnow() if (email and profile.email_verified) else None,
                    full_name=profile.name,
                    avatar_url=profile.picture,
                )
                self.db.add(user)
                try:
                    await self.db.flush()
                except IntegrityError:
                    await self.db.rollback()
                    raise AppError(
                        409, "IDENTITY_IN_USE", "Email này đã thuộc tài khoản khác."
                    ) from None
                await ProfileService(self.db).init_user(user.id, profile.name)
                publish(self.db, "user.registered", "user", user.id, {"method": profile.provider})
            await self._attach_identity(user, profile, email)
        self._ensure_active(user)
        if not user.full_name and profile.name:
            user.full_name = profile.name
        if not user.avatar_url and profile.picture:
            user.avatar_url = profile.picture
        return await self._issue(user, is_new=is_new, method=profile.provider)

    async def _attach_identity(self, user: User, profile: SocialProfile, email: str | None) -> None:
        self.db.add(
            UserIdentity(
                user_id=user.id,
                provider=profile.provider,
                provider_uid=profile.uid,
                provider_email=email,
                email_verified=profile.email_verified,
                provider_refresh_token_enc=profile.refresh_token_enc,
            )
        )
        try:
            async with self.db.begin_nested():
                await self.db.flush()
        except IntegrityError:
            raise AppError(
                409,
                "IDENTITY_IN_USE",
                "Tài khoản đã liên kết một danh tính khác của nhà cung cấp này.",
            ) from None
        await self.db.refresh(user, ["identities"])
        publish(self.db, "identity.linked", "user", user.id, {"provider": profile.provider})

    async def _start_link(self, user: User, profile: SocialProfile, email: str | None) -> None:
        if self.redis is None:
            raise AppError(500, "SERVER_MISCONFIGURED", "Redis chưa sẵn sàng.")
        token = secrets.token_urlsafe(24)
        pending = {
            "user_id": str(user.id),
            "provider": profile.provider,
            "uid": profile.uid,
            "email": email,
            "email_verified": profile.email_verified,
            "name": profile.name,
            "picture": profile.picture,
            "refresh_token_enc": profile.refresh_token_enc,
        }
        await self.redis.set(f"link:{token}", json.dumps(pending), ex=LINK_TOKEN_TTL_S)
        assert user.phone_e164
        raise AppError(
            409,
            "ACCOUNT_LINK_REQUIRED",
            "Email này đã thuộc một tài khoản dùng số điện thoại. Xác thực số đó để liên kết.",
            {"link_token": token, "masked_phone": mask_phone(user.phone_e164)},
        )

    async def pending_link(self, link_token: str) -> tuple[User, dict[str, object]]:
        if self.redis is None:
            raise AppError(500, "SERVER_MISCONFIGURED", "Redis chưa sẵn sàng.")
        raw = await self.redis.get(f"link:{link_token}")
        if raw is None:
            raise AppError(
                410, "LINK_TOKEN_EXPIRED", "Phiên liên kết đã hết hạn. Hãy đăng nhập lại."
            )
        data: dict[str, object] = json.loads(raw)
        user = await self.db.get(User, uuid.UUID(str(data["user_id"])))
        if user is None or not user.phone_e164:
            raise AppError(
                410, "LINK_TOKEN_EXPIRED", "Phiên liên kết đã hết hạn. Hãy đăng nhập lại."
            )
        self._ensure_active(user)
        return user, data

    async def confirm_link(self, link_token: str, challenge: OtpChallenge) -> AuthResponse:
        user, data = await self.pending_link(link_token)
        if challenge.phone_e164 != user.phone_e164 or challenge.purpose != "link_account":
            raise AppError(400, "OTP_INVALID", "Mã không đúng, vui lòng thử lại.")
        assert self.redis is not None
        await self.redis.delete(f"link:{link_token}")
        profile = SocialProfile(
            provider=str(data["provider"]),
            uid=str(data["uid"]),
            email=data["email"] if isinstance(data["email"], str) else None,
            email_verified=bool(data["email_verified"]),
            name=data["name"] if isinstance(data["name"], str) else None,
            picture=data["picture"] if isinstance(data["picture"], str) else None,
            refresh_token_enc=data.get("refresh_token_enc")
            if isinstance(data.get("refresh_token_enc"), str)
            else None,  # type: ignore[arg-type]
        )
        if await self._identity(profile.provider, profile.uid) is None:
            await self._attach_identity(user, profile, profile.email)
        if user.email_verified_at is None and profile.email_verified and profile.email:
            user.email_verified_at = utcnow()
        return await self._issue(user, method=profile.provider)

    # ------------------------------------------------------------- identities
    async def link_social(self, user: User, profile: SocialProfile) -> User:
        existing = await self._identity(profile.provider, profile.uid)
        if existing is not None:
            if existing.user_id == user.id:
                return user
            raise AppError(409, "IDENTITY_IN_USE", "Danh tính này đã thuộc tài khoản khác.")
        email = normalize_email(profile.email) if profile.email else None
        await self._attach_identity(user, profile, email)
        return user

    async def link_phone(self, user: User, challenge: OtpChallenge) -> User:
        phone = challenge.phone_e164
        other = await self._user_by_phone(phone)
        if other is not None and other.id != user.id:
            raise AppError(409, "IDENTITY_IN_USE", "Số điện thoại này đã thuộc tài khoản khác.")
        old = next((i for i in user.identities if i.provider == "phone"), None)
        if old is not None:
            await self.db.delete(old)  # A1 đổi SĐT: new phone replaces the old one
            await self.db.flush()
        user.phone_e164 = phone
        self.db.add(UserIdentity(user_id=user.id, provider="phone", provider_uid=phone))
        await self.db.flush()
        await self.db.refresh(user, ["identities"])
        publish(self.db, "identity.linked", "user", user.id, {"provider": "phone"})
        return user

    async def unlink(self, user: User, identity_id: uuid.UUID) -> User:
        ident = next((i for i in user.identities if i.id == identity_id), None)
        if ident is None:
            raise AppError(404, "IDENTITY_NOT_FOUND", "Không tìm thấy phương thức đăng nhập.")
        remaining = [i for i in user.identities if i.id != identity_id]
        if not remaining and user.password_hash is None:
            raise AppError(409, "LAST_IDENTITY", "Không thể gỡ phương thức đăng nhập cuối cùng.")
        if ident.provider == "phone":
            user.phone_e164 = None
        await self.db.delete(ident)
        await self.db.flush()
        await self.db.refresh(user, ["identities"])
        publish(self.db, "identity.unlinked", "user", user.id, {"provider": ident.provider})
        return user

    # ------------------------------------------------------------ refresh/logout
    async def refresh(self, refresh_token: str) -> AuthResponse:
        h = security.hash_refresh_token(refresh_token)
        now = utcnow()
        session = await self.db.scalar(
            select(AuthSession)
            .where(
                (AuthSession.refresh_token_hash == h) | (AuthSession.prev_refresh_token_hash == h)
            )
            .with_for_update()
        )
        invalid = auth_required("Phiên đăng nhập không hợp lệ.", "REFRESH_TOKEN_INVALID")
        if session is None:
            raise invalid
        if (
            session.revoked_at is not None
            or session.expires_at <= now
            or session.created_at + timedelta(days=settings.refresh_token_max_age_days) <= now
        ):
            raise auth_required("Phiên đăng nhập đã hết hạn.", "REFRESH_TOKEN_INVALID")
        user = await self.db.get(User, session.user_id)
        if user is None:
            raise invalid
        self._ensure_active(user)
        if session.refresh_token_hash != h:
            # BR-01-23: a concurrent request with the token we just rotated gets the same
            # successor within the grace window; later reuse = theft.
            nxt = await self.redis.get(f"rt:next:{h}") if self.redis is not None else None
            if nxt is not None:
                return await self._with_step(self._response(user, session, nxt, is_new=False))
            session.revoked_at = now
            await self._revoke_side_effects([session])
            publish(
                self.db,
                "auth.token_reuse_detected",
                "user",
                user.id,
                {"session_id": str(session.id)},
            )
            raise AppError(
                401,
                "REFRESH_TOKEN_REUSED",
                "Phiên đăng nhập bị thu hồi do dùng lại token cũ.",
                headers={"WWW-Authenticate": "Bearer"},
                persist=True,
            )
        new_token = security.new_refresh_token()
        session.prev_refresh_token_hash = session.refresh_token_hash
        session.refresh_token_hash = security.hash_refresh_token(new_token)
        session.rotated_at = now
        session.last_active_at = now
        session.expires_at = now + timedelta(days=settings.refresh_token_expire_days)
        if self.redis is not None:
            await self.redis.set(f"rt:next:{h}", new_token, ex=settings.refresh_reuse_grace_seconds)
        return await self._with_step(self._response(user, session, new_token, is_new=False))

    async def logout(self, session_id: uuid.UUID) -> None:
        sessions = list(
            (
                await self.db.scalars(
                    select(AuthSession).where(
                        AuthSession.id == session_id, AuthSession.revoked_at.is_(None)
                    )
                )
            ).all()
        )
        for s in sessions:
            s.revoked_at = utcnow()
        await self._revoke_side_effects(sessions)

    async def logout_all(self, user_id: uuid.UUID) -> int:
        sessions = list(
            (
                await self.db.scalars(
                    select(AuthSession).where(
                        AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None)
                    )
                )
            ).all()
        )
        now = utcnow()
        for s in sessions:
            s.revoked_at = now
        await self._revoke_side_effects(sessions)
        # Also stop push on devices whose session already expired.
        await self.db.execute(
            update(Device)
            .where(Device.user_id == user_id)
            .values(push_token=None)
            .execution_options(synchronize_session=False)
        )
        publish(self.db, "auth.logout_all", "user", user_id, {"sessions": len(sessions)})
        return len(sessions)

    async def list_sessions(self, user_id: uuid.UUID) -> list[tuple[AuthSession, Device | None]]:
        rows = await self.db.execute(
            select(AuthSession, Device)
            .outerjoin(Device, Device.id == AuthSession.device_id)
            .where(
                AuthSession.user_id == user_id,
                AuthSession.revoked_at.is_(None),
                AuthSession.expires_at > utcnow(),
            )
            .order_by(AuthSession.last_active_at.desc())
        )
        return [(s, d) for s, d in rows.all()]

    async def revoke_session(self, user_id: uuid.UUID, session_id: uuid.UUID) -> None:
        s = await self.db.get(AuthSession, session_id)
        if s is None or s.user_id != user_id or s.revoked_at is not None:
            raise AppError(404, "NOT_FOUND", "Không tìm thấy phiên đăng nhập.")
        s.revoked_at = utcnow()
        await self._revoke_side_effects([s])

    async def _revoke_side_effects(self, sessions: list[AuthSession]) -> None:
        """BR-01-26 (drop push token) + BR-01-24 (Redis deny-list for live access tokens)."""
        await DeviceService(self.db).clear_push([s.device_id for s in sessions if s.device_id])
        if self.redis is not None:
            ttl = settings.access_token_expire_minutes * 60
            for s in sessions:
                await self.redis.set(f"sid:revoked:{s.id}", "1", ex=ttl)
        for s in sessions:
            publish(self.db, "auth.session_revoked", "user", s.user_id, {"session_id": str(s.id)})

    # --------------------------------------------------------- account deletion
    async def delete_account(self, user: User) -> None:
        """F02 UC-02-08 step 6 (T0). Club/session cleanup hooks are added with those modules;
        the 72-hour anonymisation is the ``account_purge`` job."""
        if user.deletion_requested_at is not None:
            raise AppError(409, "DELETION_IN_PROGRESS", "Tài khoản đang được xoá.")
        now = utcnow()
        user.status = "deleted"
        user.deleted_at = now
        user.deletion_requested_at = now
        user.phone_e164 = None
        user.email = None
        user.password_hash = None
        await self.logout_all(user.id)
        await self.db.execute(delete(Device).where(Device.user_id == user.id))
        # A3: signing in again with the same phone / Google / Apple creates a NEW account.
        await self.db.execute(delete(UserIdentity).where(UserIdentity.user_id == user.id))
        publish(self.db, "account.deletion_requested", "user", user.id, {})
        await self.db.flush()

    # ---------------------------------------------------------------- internals
    async def _identity(self, provider: str, uid: str) -> UserIdentity | None:
        return await self.db.scalar(
            select(UserIdentity).where(
                UserIdentity.provider == provider, UserIdentity.provider_uid == uid
            )
        )

    async def _user_by_email(self, email: str) -> User | None:
        return await self.db.scalar(
            select(User).where(User.email == email, User.deleted_at.is_(None))
        )

    async def _user_by_phone(self, phone: str) -> User | None:
        return await self.db.scalar(
            select(User).where(User.phone_e164 == phone, User.deleted_at.is_(None))
        )

    @staticmethod
    def _ensure_active(user: User) -> None:
        if user.status == "deleted" or user.deleted_at is not None:
            raise AppError(403, "ACCOUNT_DELETED", "Tài khoản đã bị xoá.")
        if user.status != "active":
            raise AppError(403, "ACCOUNT_SUSPENDED", "Tài khoản đang bị đình chỉ.")

    async def _issue(self, user: User, is_new: bool = False, method: str = "phone") -> AuthResponse:
        now = utcnow()
        device_id: uuid.UUID | None = None
        if self.device is not None:
            devsvc = DeviceService(self.db)
            dev, new_for_user = await devsvc.upsert(user.id, self.device)
            device_id = dev.id
            if new_for_user and not is_new and await devsvc.has_other_devices(user.id, dev.id):
                # BR-01-27 -> F11 notification security_new_login
                publish(
                    self.db,
                    "auth.new_device_login",
                    "user",
                    user.id,
                    {"device_id": str(dev.id), "platform": dev.platform},
                )
            # One live session per installation: logging in again replaces the old one.
            await self.db.execute(
                update(AuthSession)
                .where(
                    AuthSession.device_id == dev.id,
                    AuthSession.revoked_at.is_(None),
                )
                .values(revoked_at=now)
                .execution_options(synchronize_session=False)
            )
        await self._enforce_session_cap(user.id)
        token = security.new_refresh_token()
        session = AuthSession(
            user_id=user.id,
            device_id=device_id,
            refresh_token_hash=security.hash_refresh_token(token),
            expires_at=now + timedelta(days=settings.refresh_token_expire_days),
            ip=self.ip,
            user_agent=self.ua,
        )
        self.db.add(session)
        user.last_seen_at = now
        await self.db.flush()
        publish(
            self.db,
            "user.logged_in",
            "user",
            user.id,
            {"method": method, "session_id": str(session.id)},
        )
        return await self._with_step(self._response(user, session, token, is_new))

    async def _with_step(self, res: AuthResponse) -> AuthResponse:
        step = await ProfileService(self.db).onboarding_step(res.user.id)
        res.onboarding_step = "done" if step == "done" else "profile"
        return res

    async def _enforce_session_cap(self, user_id: uuid.UUID) -> None:
        """BR-01-25: the 11th session revokes the least recently active one."""
        live = select(AuthSession).where(
            AuthSession.user_id == user_id,
            AuthSession.revoked_at.is_(None),
            AuthSession.expires_at > utcnow(),
        )
        n = await self.db.scalar(select(func.count()).select_from(live.subquery()))
        excess = int(n or 0) - (settings.max_sessions_per_user - 1)
        if excess > 0:
            oldest = list(
                (
                    await self.db.scalars(live.order_by(AuthSession.last_active_at).limit(excess))
                ).all()
            )
            for s in oldest:
                s.revoked_at = utcnow()
            await self._revoke_side_effects(oldest)

    @staticmethod
    def _response(user: User, session: AuthSession, refresh: str, is_new: bool) -> AuthResponse:
        access, ttl = security.create_access_token(user.id, session.id)
        return AuthResponse(
            access_token=access,
            refresh_token=refresh,
            expires_in=ttl,
            user=user_out(user),
            is_new_user=is_new,
        )
