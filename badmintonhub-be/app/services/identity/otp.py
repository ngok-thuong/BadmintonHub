"""OTP challenges over SMS / Zalo (F01 UC-01-01, UC-01-03; BR-01-01 … BR-01-08, BR-01-14).

Counters that must survive across challenges (rate limits, consecutive exhausted
challenges, phone locks) live in Redis; per-challenge state lives in ``otp_challenges``.
"""

import hashlib
import hmac
import secrets
import uuid
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta

from redis.asyncio import Redis
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import new_id, utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.redis import Limit, RateLimiter
from app.integrations.sms import ChannelUnavailable, DeliveryError, OtpSender
from app.models import OtpChallenge
from app.services.identity.phone import mask_phone


@dataclass
class OtpSent:
    challenge: OtpChallenge
    masked: str
    resend_after_s: int
    debug_code: str | None = None


def _pepper() -> bytes:
    p = settings.otp_pepper or (settings.jwt_secret if settings.is_dev else "")
    if not p:
        raise AppError(500, "SERVER_MISCONFIGURED", "OTP_PEPPER chưa được cấu hình.")
    return p.encode()


def code_hash(challenge_id: uuid.UUID, code: str) -> str:
    """BR-01-08: HMAC-SHA256(pepper, challenge_id ‖ code)."""
    return hmac.new(_pepper(), f"{challenge_id}|{code}".encode(), hashlib.sha256).hexdigest()


def _rate_limited(retry_after_s: int) -> AppError:
    return AppError(
        429,
        "OTP_RATE_LIMITED",
        "Bạn đã yêu cầu mã quá nhiều lần. Vui lòng thử lại sau.",
        {"retry_after_s": retry_after_s},
        headers={"Retry-After": str(retry_after_s)},
    )


def _not_found() -> AppError:
    return AppError(
        404, "OTP_CHALLENGE_NOT_FOUND", "Mã xác thực không còn hiệu lực. Vui lòng yêu cầu mã mới."
    )


class OtpService:
    def __init__(
        self,
        db: AsyncSession,
        redis: Redis,
        senders: dict[str, OtpSender],
        ip: str | None = None,
        installation_id: str | None = None,
    ) -> None:
        self.db = db
        self.redis = redis
        self.limiter = RateLimiter(redis)
        self.senders = senders
        self.ip = ip
        self.installation_id = installation_id

    # ----------------------------------------------------------------- helpers
    def _is_review(self, phone: str) -> bool:
        return bool(
            settings.review_mode
            and settings.review_phone
            and settings.review_code
            and phone == settings.review_phone
        )

    def _new_code(self, phone: str) -> str:
        if self._is_review(phone):
            return settings.review_code
        return f"{secrets.randbelow(10**6):06d}"

    def _send_limits(self, phone: str) -> list[Limit]:
        limits = [
            Limit(f"otp:phone:1h:{phone}", 5, 3600),
            Limit(f"otp:phone:24h:{phone}", 10, 86400),
        ]
        if self.ip:
            limits.append(Limit(f"otp:ip:{self.ip}", 20, 3600))
        if self.installation_id:
            limits.append(Limit(f"otp:dev:{self.installation_id}", 10, 3600))
        return limits

    async def _ensure_not_locked(self, phone: str) -> None:
        until = await self.redis.get(f"otp:lock:{phone}")
        if until is None:
            return
        locked_until = datetime.fromtimestamp(float(until), UTC)
        raise AppError(
            423,
            "PHONE_LOCKED",
            "Số điện thoại tạm bị khoá do nhập sai mã nhiều lần.",
            {"locked_until": locked_until.isoformat()},
        )

    async def _deliver(self, channel: str, phone: str, code: str) -> None:
        if self._is_review(phone):
            return  # BR-01-14: reviewers get the fixed code, nothing is sent
        sender = self.senders.get(channel)
        if sender is None:
            raise AppError(
                422, "CHANNEL_UNAVAILABLE", "Kênh gửi mã không khả dụng.", {"fallback": "sms"}
            )
        try:
            await sender.send(phone, code)
        except ChannelUnavailable:
            raise AppError(
                422,
                "CHANNEL_UNAVAILABLE",
                "Số này chưa dùng được Zalo. Hãy gửi lại qua SMS.",
                {"fallback": "sms"},
            ) from None
        except DeliveryError:
            raise AppError(
                502,
                "SMS_DELIVERY_FAILED",
                "Nhà mạng chưa gửi được tin nhắn. Thử gửi lại qua Zalo.",
                {"fallback": "zalo"},
            ) from None

    def _echo(self, code: str) -> str | None:
        return code if (settings.otp_debug_echo and settings.is_dev) else None

    # ----------------------------------------------------------------- request
    async def request(
        self,
        phone: str,
        channel: str = "sms",
        purpose: str = "login",
        user_id: uuid.UUID | None = None,
    ) -> OtpSent:
        """``phone`` must already be normalised E.164. Same response shape whether or not the
        phone has an account (BR-01-07)."""
        await self._ensure_not_locked(phone)
        if not self._is_review(phone):
            res = await self.limiter.consume(*self._send_limits(phone))
            if not res.allowed:
                raise _rate_limited(res.retry_after_s)
        now = utcnow()
        cid = new_id()
        code = self._new_code(phone)
        ch = OtpChallenge(
            id=cid,
            phone_e164=phone,
            code_hash=code_hash(cid, code),
            channel=channel,
            purpose=purpose,
            attempts=0,
            send_count=1,
            last_sent_at=now,
            expires_at=now + timedelta(seconds=settings.otp_ttl_seconds),
            user_id=user_id,
            ip=self.ip,
        )
        self.db.add(ch)
        await self.db.flush()
        await self._deliver(channel, phone, code)
        return OtpSent(ch, mask_phone(phone), settings.otp_resend_after_seconds, self._echo(code))

    # ------------------------------------------------------------------ resend
    async def resend(self, challenge_id: uuid.UUID, channel: str) -> OtpSent:
        ch = await self.db.scalar(
            select(OtpChallenge).where(OtpChallenge.id == challenge_id).with_for_update()
        )
        now = utcnow()
        if ch is None or ch.consumed_at is not None or ch.purpose == "step_up":
            raise _not_found()
        if now > ch.expires_at + timedelta(seconds=settings.otp_resend_window_seconds):
            raise _not_found()
        if ch.attempts >= settings.otp_max_attempts:
            raise AppError(
                400,
                "OTP_TOO_MANY_ATTEMPTS",
                "Bạn đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.",
            )
        await self._ensure_not_locked(ch.phone_e164)
        wait = int(
            (
                ch.last_sent_at + timedelta(seconds=settings.otp_resend_after_seconds) - now
            ).total_seconds()
            + 0.999
        )
        if wait > 0:
            raise AppError(
                429,
                "OTP_RESEND_TOO_SOON",
                f"Vui lòng đợi {wait} giây trước khi gửi lại mã.",
                {"retry_after_s": wait},
                headers={"Retry-After": str(wait)},
            )
        if ch.send_count - 1 >= settings.otp_max_resends:
            raise _rate_limited(settings.otp_resend_window_seconds)
        if not self._is_review(ch.phone_e164):
            res = await self.limiter.consume(*self._send_limits(ch.phone_e164))
            if not res.allowed:
                raise _rate_limited(res.retry_after_s)
        code = self._new_code(ch.phone_e164)
        await self._deliver(channel, ch.phone_e164, code)
        # BR-01-04: new code, new expiry, attempts NOT reset; the old code dies now.
        ch.code_hash = code_hash(ch.id, code)
        ch.channel = channel
        ch.send_count += 1
        ch.last_sent_at = now
        ch.expires_at = now + timedelta(seconds=settings.otp_ttl_seconds)
        await self.db.flush()
        return OtpSent(
            ch, mask_phone(ch.phone_e164), settings.otp_resend_after_seconds, self._echo(code)
        )

    # ------------------------------------------------------------------ verify
    async def verify(
        self, challenge_id: uuid.UUID, code: str, purposes: tuple[str, ...] = ("login",)
    ) -> OtpChallenge:
        """Consumes the challenge or raises. Wrong-code errors carry ``persist=True`` so the
        attempt counter is committed even though the request fails."""
        ch = await self.db.scalar(
            select(OtpChallenge).where(OtpChallenge.id == challenge_id).with_for_update()
        )
        if ch is None or ch.purpose not in purposes:
            raise _not_found()
        await self._ensure_not_locked(ch.phone_e164)
        if ch.consumed_at is not None:
            raise AppError(
                400, "OTP_INVALID", "Mã không đúng, vui lòng thử lại.", {"attempts_left": 0}
            )
        if ch.attempts >= settings.otp_max_attempts:
            raise AppError(
                400,
                "OTP_TOO_MANY_ATTEMPTS",
                "Bạn đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.",
            )
        now = utcnow()
        if now >= ch.expires_at:
            raise AppError(400, "OTP_EXPIRED", "Mã đã hết hạn. Hãy bấm Gửi lại để nhận mã mới.")

        if not hmac.compare_digest(ch.code_hash, code_hash(ch.id, code)):
            ch.attempts += 1
            left = settings.otp_max_attempts - ch.attempts
            publish(
                self.db, "auth.otp_failed", "user", ch.user_id or ch.id, {"attempts": ch.attempts}
            )
            if left <= 0:
                await self._on_exhausted(ch.phone_e164)
                raise AppError(
                    400,
                    "OTP_TOO_MANY_ATTEMPTS",
                    "Bạn đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.",
                    persist=True,
                )
            raise AppError(
                400,
                "OTP_INVALID",
                "Mã không đúng, vui lòng thử lại.",
                {"attempts_left": left},
                persist=True,
            )

        # Concurrency (F01 §9): only one verify can flip consumed_at.
        res = await self.db.execute(
            update(OtpChallenge)
            .where(OtpChallenge.id == ch.id, OtpChallenge.consumed_at.is_(None))
            .values(consumed_at=now)
            .execution_options(synchronize_session=False)
        )
        if res.rowcount != 1:  # type: ignore[attr-defined]
            raise AppError(
                400, "OTP_INVALID", "Mã không đúng, vui lòng thử lại.", {"attempts_left": 0}
            )
        ch.consumed_at = now
        await self.redis.delete(f"otp:exhausted:{ch.phone_e164}")
        return ch

    async def _on_exhausted(self, phone: str) -> None:
        """BR-01-06: 3 consecutive exhausted challenges lock the phone 30 min; the second lock
        within 24 h lasts 24 h."""
        k = f"otp:exhausted:{phone}"
        n = int(await self.redis.incr(k))
        await self.redis.expire(k, 86400)
        if n < settings.otp_lock_after_exhausted:
            return
        await self.redis.delete(k)
        lk = f"otp:lockcount:{phone}"
        locks = int(await self.redis.incr(lk))
        await self.redis.expire(lk, settings.otp_lock_repeat_hours * 3600)
        seconds = (
            settings.otp_lock_minutes * 60 if locks == 1 else settings.otp_lock_repeat_hours * 3600
        )
        until = utcnow() + timedelta(seconds=seconds)
        await self.redis.set(f"otp:lock:{phone}", str(until.timestamp()), ex=seconds)
        publish(
            self.db,
            "auth.phone_locked",
            "phone",
            new_id(),
            {"phone_tail": phone[-3:], "until": until.isoformat()},
        )
