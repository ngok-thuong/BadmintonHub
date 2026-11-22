"""Auth business logic: register/login, social find-or-create, refresh rotation, logout."""

import uuid
from datetime import UTC, datetime, timedelta

from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import security
from app.core.config import settings
from app.core.errors import AppError, auth_required
from app.models import AuthSession, User, UserIdentity
from app.schemas.auth import AuthResponse, UserOut
from app.services.social import SocialProfile


def normalize_email(email: str) -> str:
    return email.strip().lower()


def user_out(user: User) -> UserOut:
    return UserOut(
        id=user.id,
        email=user.email,
        email_verified=user.email_verified_at is not None,
        full_name=user.full_name,
        avatar_url=user.avatar_url,
        has_password=user.password_hash is not None,
        providers=sorted({i.provider for i in user.identities}),
        created_at=user.created_at,
    )


class AuthService:
    def __init__(self, db: AsyncSession, ip: str | None = None, user_agent: str | None = None):
        self.db = db
        self.ip = ip
        self.ua = user_agent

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
        await self.db.refresh(user, ["identities"])
        return await self._issue(user, is_new=True)

    async def login(self, email: str, password: str) -> AuthResponse:
        user = await self._user_by_email(normalize_email(email))
        ok = security.verify_password(password, user.password_hash if user else None)
        if not user or not ok:
            raise AppError(401, "INVALID_CREDENTIALS", "Email hoặc mật khẩu không đúng.")
        self._ensure_active(user)
        if user.password_hash and security.needs_rehash(user.password_hash):
            user.password_hash = security.hash_password(password)
        return await self._issue(user)

    # ------------------------------------------------------------------- social
    async def social_login(self, profile: SocialProfile) -> AuthResponse:
        identity = await self.db.scalar(
            select(UserIdentity).where(
                UserIdentity.provider == profile.provider, UserIdentity.provider_uid == profile.uid
            )
        )
        is_new = False
        if identity:
            user = await self.db.get(User, identity.user_id)
            assert user is not None
        else:
            user = None
            email = normalize_email(profile.email) if profile.email else None
            if email and profile.email_verified:
                user = await self._user_by_email(email)
            if user:
                self._ensure_active(user)
                if user.email_verified_at is None:
                    # The email was never proven by whoever registered it with a password.
                    # Proven now by the provider -> drop that password (no squatter access).
                    user.password_hash = None
                    user.email_verified_at = datetime.now(UTC)
            else:
                is_new = True
                user = User(
                    # Unverified provider email is not trusted/claimed as the account email.
                    email=email if (email and profile.email_verified) else None,
                    email_verified_at=datetime.now(UTC)
                    if (email and profile.email_verified)
                    else None,
                    full_name=profile.name,
                    avatar_url=profile.picture,
                )
                self.db.add(user)
                await self.db.flush()
            self.db.add(
                UserIdentity(
                    user_id=user.id,
                    provider=profile.provider,
                    provider_uid=profile.uid,
                    provider_email=email,
                    email_verified=profile.email_verified,
                )
            )
            await self.db.flush()
            await self.db.refresh(user, ["identities"])
        self._ensure_active(user)
        if not user.full_name and profile.name:
            user.full_name = profile.name
        if not user.avatar_url and profile.picture:
            user.avatar_url = profile.picture
        return await self._issue(user, is_new=is_new)

    # ------------------------------------------------------------ refresh/logout
    async def refresh(self, refresh_token: str) -> AuthResponse:
        h = security.hash_refresh_token(refresh_token)
        now = datetime.now(UTC)
        session = await self.db.scalar(
            select(AuthSession).where(
                (AuthSession.refresh_token_hash == h) | (AuthSession.prev_refresh_token_hash == h)
            )
        )
        if session is None:
            raise auth_required("Phiên đăng nhập không hợp lệ.", "TOKEN_INVALID")
        if session.revoked_at is not None or session.expires_at <= now:
            raise auth_required("Phiên đăng nhập đã hết hạn.", "TOKEN_EXPIRED")
        if session.refresh_token_hash != h:
            # An already-rotated token came back: assume theft, kill the whole session.
            session.revoked_at = now
            await self.db.commit()
            raise auth_required("Phiên đăng nhập bị thu hồi do dùng lại token cũ.", "TOKEN_REUSED")
        user = await self.db.get(User, session.user_id)
        if user is None:
            raise auth_required("Phiên đăng nhập không hợp lệ.", "TOKEN_INVALID")
        self._ensure_active(user)
        new_token = security.new_refresh_token()
        session.prev_refresh_token_hash = session.refresh_token_hash
        session.refresh_token_hash = security.hash_refresh_token(new_token)
        session.rotated_at = now
        session.last_active_at = now
        session.expires_at = now + timedelta(days=settings.refresh_token_expire_days)
        return self._response(user, session, new_token, is_new=False)

    async def logout(self, session_id: uuid.UUID) -> None:
        await self.db.execute(
            update(AuthSession)
            .where(AuthSession.id == session_id, AuthSession.revoked_at.is_(None))
            .values(revoked_at=datetime.now(UTC))
        )

    async def logout_all(self, user_id: uuid.UUID) -> None:
        await self.db.execute(
            update(AuthSession)
            .where(AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None))
            .values(revoked_at=datetime.now(UTC))
        )

    # ---------------------------------------------------------------- internals
    async def _user_by_email(self, email: str) -> User | None:
        return await self.db.scalar(
            select(User).where(User.email == email, User.deleted_at.is_(None))
        )

    @staticmethod
    def _ensure_active(user: User) -> None:
        if user.status != "active" or user.deleted_at is not None:
            raise AppError(403, "ACCOUNT_SUSPENDED", "Tài khoản đang bị đình chỉ.")

    async def _issue(self, user: User, is_new: bool = False) -> AuthResponse:
        now = datetime.now(UTC)
        token = security.new_refresh_token()
        session = AuthSession(
            user_id=user.id,
            refresh_token_hash=security.hash_refresh_token(token),
            expires_at=now + timedelta(days=settings.refresh_token_expire_days),
            ip=self.ip,
            user_agent=self.ua,
        )
        self.db.add(session)
        user.last_seen_at = now
        await self.db.flush()
        return self._response(user, session, token, is_new)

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
