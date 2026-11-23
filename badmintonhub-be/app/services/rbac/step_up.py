"""Step-up re-authentication (ARCHITECTURE §6, API-CONVENTIONS §5, F04 UC-04-05).

MVP method is an OTP: to the account's phone when phone login is enabled, otherwise to its
verified email (F01 UC-01-08, step-up over email); biometric (device key signature) plugs in
later through ``devices.public_key``. A step-up token is single use and bound to one
``purpose`` and, when given, to the exact request body (``payload_hash``, I-22).
"""

import base64
import hashlib
import json
import secrets
import uuid
from dataclasses import dataclass
from datetime import timedelta
from typing import Any

from fastapi.encoders import jsonable_encoder
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.models import User
from app.models.rbac import StepUpChallenge
from app.services.identity.otp import OtpService

STEP_UP_TTL = timedelta(minutes=5)


def payload_hash(body: Any) -> str:
    canonical = json.dumps(jsonable_encoder(body), sort_keys=True, separators=(",", ":"))
    return base64.b64encode(hashlib.sha256(canonical.encode()).digest()).decode()


def step_up_required(purpose: str) -> AppError:
    return AppError(
        403,
        "STEP_UP_REQUIRED",
        "Hành động này cần xác thực lại.",
        {"purpose": purpose},
    )


@dataclass
class StepUpStarted:
    challenge: StepUpChallenge
    channel: str  # sms | email
    masked: str
    resend_after_s: int
    debug_code: str | None


def step_up_channel(user: User) -> str | None:
    """``sms`` when the account has a phone and phone login is on, else ``email`` when it has a
    verified email, else None (STEP_UP_CHANNEL_REQUIRED)."""
    if user.phone_e164 and settings.login_enabled("phone"):
        return "sms"
    if user.email and user.email_verified_at is not None:
        return "email"
    return None


class StepUpService:
    def __init__(self, db: AsyncSession, otp: OtpService) -> None:
        self.db = db
        self.otp = otp

    async def start(
        self,
        user: User,
        purpose: str,
        payload_hash_b64: str | None,
        club_id: uuid.UUID | None = None,
    ) -> StepUpStarted:
        channel = step_up_channel(user)
        if channel is None:
            raise AppError(
                409,
                "STEP_UP_CHANNEL_REQUIRED",
                "Cần liên kết email hoặc số điện thoại đã xác minh để xác thực lại.",
                {"purpose": purpose},
            )
        if channel == "sms":
            assert user.phone_e164
            sent = await self.otp.request(user.phone_e164, "sms", "step_up", user.id)
        else:
            assert user.email
            sent = await self.otp.request_email(user.email, "step_up", user.id, guest=False)
        ph = base64.b64decode(payload_hash_b64) if payload_hash_b64 else None
        ch = StepUpChallenge(
            user_id=user.id,
            purpose=purpose,
            method="otp",
            status="pending",
            expires_at=utcnow() + STEP_UP_TTL,
            club_id=club_id,
            payload_hash=ph,
            otp_challenge_id=sent.challenge.id,
        )
        self.db.add(ch)
        await self.db.flush()
        return StepUpStarted(ch, channel, sent.masked, sent.resend_after_s, sent.debug_code)

    async def complete(self, user: User, challenge_id: uuid.UUID, otp: str) -> tuple[str, int]:
        ch = await self.db.scalar(
            select(StepUpChallenge)
            .where(StepUpChallenge.id == challenge_id, StepUpChallenge.user_id == user.id)
            .with_for_update()
        )
        if ch is None or ch.status != "pending" or ch.otp_challenge_id is None:
            raise AppError(404, "STEP_UP_NOT_FOUND", "Phiên xác thực lại không tồn tại.")
        if utcnow() >= ch.expires_at:
            ch.status = "expired"
            raise AppError(400, "STEP_UP_EXPIRED", "Phiên xác thực lại đã hết hạn.", persist=True)
        ch.attempts += 1
        try:
            await self.otp.verify(ch.otp_challenge_id, otp, ("step_up",))
        except AppError as e:
            if e.code == "OTP_TOO_MANY_ATTEMPTS":
                ch.status = "failed"
            e.persist = True
            raise
        token = secrets.token_urlsafe(32)
        ch.status = "passed"
        ch.token_hash = hashlib.sha256(token.encode()).hexdigest()
        ch.token_expires_at = utcnow() + STEP_UP_TTL
        await self.db.flush()
        return token, int(STEP_UP_TTL.total_seconds())

    async def consume(
        self, user: User, purpose: str, token: str | None, body: Any = None
    ) -> StepUpChallenge:
        """Validates and burns a step-up token for ``purpose`` (and this exact body)."""
        if not token:
            raise step_up_required(purpose)
        ch = await self.db.scalar(
            select(StepUpChallenge)
            .where(StepUpChallenge.token_hash == hashlib.sha256(token.encode()).hexdigest())
            .with_for_update()
        )
        now = utcnow()
        if (
            ch is None
            or ch.user_id != user.id
            or ch.purpose != purpose
            or ch.status != "passed"
            or ch.consumed_at is not None
            or ch.token_expires_at is None
            or now >= ch.token_expires_at
        ):
            raise step_up_required(purpose)
        if ch.payload_hash is not None and ch.payload_hash != base64.b64decode(payload_hash(body)):
            raise step_up_required(purpose)
        ch.consumed_at = now
        await self.db.flush()
        return ch
