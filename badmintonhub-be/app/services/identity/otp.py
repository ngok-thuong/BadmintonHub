"""OTP challenges over SMS / Zalo (F01 UC-01-01, UC-01-03; BR-01-01 … BR-01-08, BR-01-14) and
over email (UC-01-08; BR-01-31 … BR-01-37; forgot password UC-01-11, BR-01-48).

Counters that must survive across challenges (rate limits, exhausted challenges, phone / email
locks, the daily email quota) live in Redis; per-challenge state lives in ``otp_challenges``.
Only the HMAC of a code is stored. An email code leaves this module only encrypted, inside the
job handed to the email dispatcher after the caller has committed (``dispatch_pending``).
"""

import hashlib
import hmac
import secrets
import uuid
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta

import structlog
from redis.asyncio import Redis
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import new_id, utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.redis import Limit, RateLimiter
from app.integrations.attestation import AppCheckVerifier, CaptchaVerifier
from app.integrations.email import mask_email
from app.integrations.sms import ChannelUnavailable, DeliveryError, OtpSender
from app.models import OtpChallenge
from app.services.identity.email import check_syntax, normalize_email, validate_login_email
from app.services.identity.email_delivery import (
    EmailDispatcher,
    EmailJob,
    count_issued,
    make_job,
    quota_used,
    seconds_to_next_day,
)
from app.services.identity.phone import mask_phone

log = structlog.get_logger("otp")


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


def _too_soon(wait: int) -> AppError:
    return AppError(
        429,
        "OTP_RESEND_TOO_SOON",
        f"Vui lòng đợi {wait} giây trước khi gửi lại mã.",
        {"retry_after_s": wait},
        headers={"Retry-After": str(wait)},
    )


def _not_found() -> AppError:
    return AppError(
        404, "OTP_CHALLENGE_NOT_FOUND", "Mã xác thực không còn hiệu lực. Vui lòng yêu cầu mã mới."
    )


def _invalid(left: int = 0, persist: bool = False) -> AppError:
    return AppError(
        400,
        "OTP_INVALID",
        "Mã không đúng, vui lòng thử lại.",
        {"attempts_left": left},
        persist=persist,
    )


def _too_many(ch: OtpChallenge, persist: bool = False) -> AppError:
    # UC-01-08 step 20 answers 429 for email; the phone flow keeps its 400 (UC-01-01 E4).
    return AppError(
        429 if ch.email else 400,
        "OTP_TOO_MANY_ATTEMPTS",
        "Bạn đã nhập sai quá số lần cho phép. Hãy yêu cầu mã mới.",
        persist=persist,
    )


def login_method_disabled(method: str) -> AppError:
    return AppError(
        422,
        "LOGIN_METHOD_DISABLED",
        "Phương thức đăng nhập này đang tắt. Hãy dùng email, Google hoặc Facebook.",
        {"method": method},
    )


def _wait_s(last_sent_at: datetime, now: datetime) -> int:
    return int(
        (last_sent_at + timedelta(seconds=settings.otp_resend_after_seconds) - now).total_seconds()
        + 0.999
    )


def _email_tag(email: str) -> str:
    """Stable, non-reversible Redis member for an address (no plaintext emails in Redis sets)."""
    return hashlib.sha256(email.encode()).hexdigest()[:24]


class OtpService:
    def __init__(
        self,
        db: AsyncSession,
        redis: Redis,
        senders: dict[str, OtpSender],
        ip: str | None = None,
        installation_id: str | None = None,
        *,
        email: EmailDispatcher | None = None,
        app_check: AppCheckVerifier | None = None,
        captcha: CaptchaVerifier | None = None,
    ) -> None:
        self.db = db
        self.redis = redis
        self.limiter = RateLimiter(redis)
        self.senders = senders
        self.ip = ip
        self.installation_id = installation_id
        self.email = email
        self.app_check = app_check
        self.captcha = captcha
        self._outgoing: list[EmailJob] = []

    # ----------------------------------------------------------------- helpers
    def _is_review(self, phone: str) -> bool:
        return bool(
            settings.review_mode
            and settings.review_phone
            and settings.review_code
            and phone == settings.review_phone
        )

    def _is_review_email(self, email: str) -> bool:
        return bool(
            settings.review_mode
            and settings.review_email
            and settings.review_code
            and email == normalize_email(settings.review_email)
        )

    def _new_code(self, phone: str) -> str:
        if self._is_review(phone):
            return settings.review_code
        return f"{secrets.randbelow(10**6):06d}"

    def _new_email_code(self, email: str) -> str:
        if self._is_review_email(email):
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

    def _email_limits(self, email: str) -> list[Limit]:
        """BR-01-32 (separate buckets from the phone flow)."""
        tag = _email_tag(email)
        limits = [
            Limit(f"otp:email:1h:{tag}", settings.email_otp_per_hour, 3600),
            Limit(f"otp:email:24h:{tag}", settings.email_otp_per_day, 86400),
        ]
        if self.ip:
            limits.append(Limit(f"otp:email:ip:{self.ip}", settings.email_otp_per_ip_hour, 3600))
        if self.installation_id:
            limits.append(
                Limit(
                    f"otp:email:dev:{self.installation_id}",
                    settings.email_otp_per_device_hour,
                    3600,
                )
            )
        return limits

    @staticmethod
    def _ensure_phone_enabled() -> None:
        if not settings.login_enabled("phone"):
            raise login_method_disabled("phone")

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

    async def _ensure_email_not_locked(self, email: str) -> None:
        until = await self.redis.get(f"otp:email_lock:{_email_tag(email)}")
        if until is None:
            return
        locked_until = datetime.fromtimestamp(float(until), UTC)
        raise AppError(
            423,
            "EMAIL_LOCKED",
            "Email tạm bị khoá do nhập sai mã nhiều lần. Vui lòng thử lại sau.",
            {"locked_until": locked_until.isoformat()},
        )

    async def _ensure_target_not_locked(self, ch: OtpChallenge) -> None:
        if ch.email:
            await self._ensure_email_not_locked(ch.email)
        elif ch.phone_e164:
            await self._ensure_not_locked(ch.phone_e164)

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

    # ---------------------------------------------------------- email guards
    async def _client_checks(
        self, email: str, app_check_token: str | None, captcha_token: str | None
    ) -> None:
        """UC-01-08 step 4 + BR-01-33: App Check, then the CAPTCHA triggers."""
        reasons: list[str] = []
        if self.app_check is not None:
            if not await self.app_check.verify(app_check_token):
                if settings.app_check_required:
                    raise AppError(
                        401,
                        "CLIENT_ATTESTATION_FAILED",
                        "Ứng dụng chưa được xác thực. Hãy cập nhật ứng dụng rồi thử lại.",
                    )
                reasons.append("app_check")
        elif settings.app_check_required:
            log.error("app_check_required_but_unconfigured")
            raise AppError(
                500, "SERVER_MISCONFIGURED", "APP_CHECK_REQUIRED cần FIREBASE_PROJECT_NUMBER."
            )
        if self.ip:
            k = f"otp:ipemails:{self.ip}"
            await self.redis.zremrangebyscore(k, 0, utcnow().timestamp() - 3600)
            if int(await self.redis.zcard(k)) >= settings.email_captcha_ip_distinct:
                reasons.append("ip_many_emails")
        captcha_at = settings.email_daily_quota * settings.email_captcha_quota_pct // 100
        if await quota_used(self.redis) >= captcha_at:
            reasons.append("quota")
        if not reasons:
            return
        if captcha_token and self.captcha is not None:
            if await self.captcha.verify(captcha_token, self.ip):
                return
            log.info("captcha_rejected", reasons=reasons)
        raise AppError(
            428,
            "CAPTCHA_REQUIRED",
            "Vui lòng xác nhận bạn không phải robot.",
            {"captcha": "turnstile"},
        )

    async def _note_ip_email(self, email: str) -> None:
        if not self.ip:
            return
        k = f"otp:ipemails:{self.ip}"
        await self.redis.zadd(k, {_email_tag(email): utcnow().timestamp()})
        await self.redis.expire(k, 3600)

    async def _consume_email_quota(self, email: str, *, sends: bool = True) -> None:
        """Per email / IP / device sliding windows, then the global daily cap (BR-01-32).
        ``sends=False`` (decoy reset challenge, nothing is mailed) applies every check but does
        not count against the provider's daily quota."""
        limits = self._email_limits(email)
        res = await self.limiter.check(*limits)
        if not res.allowed:
            raise _rate_limited(res.retry_after_s)
        used = await quota_used(self.redis)
        if used >= settings.email_daily_cap:
            # UC-01-08 E2: stop before the free quota runs out and alert the admins.
            log.error("email_quota_exhausted", used=used, cap=settings.email_daily_cap)
            raise _rate_limited(seconds_to_next_day())
        await self.limiter.hit(*limits)
        if sends:
            await count_issued(self.redis)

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
        self._ensure_phone_enabled()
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
            status="pending",
            attempts=0,
            send_count=1,
            last_sent_at=now,
            expires_at=now + timedelta(seconds=settings.otp_ttl_seconds),
            user_id=user_id,
            ip=self.ip,
            delivery_status="sent",
        )
        self.db.add(ch)
        await self.db.flush()
        await self._deliver(channel, phone, code)
        return OtpSent(ch, mask_phone(phone), settings.otp_resend_after_seconds, self._echo(code))

    async def request_email(
        self,
        raw_email: str,
        purpose: str = "login",
        user_id: uuid.UUID | None = None,
        *,
        guest: bool = True,
        app_check_token: str | None = None,
        captcha_token: str | None = None,
        deliver: bool = True,
    ) -> OtpSent:
        """UC-01-08 steps 4–10. The response never depends on whether the address has an
        account (BR-01-37): nothing here looks at ``users``.

        ``deliver=False`` (UC-01-11, forgot password for an address without an account): the
        same checks, limits and response, but a decoy challenge whose code is never mailed."""
        if self.email is None:
            raise AppError(500, "SERVER_MISCONFIGURED", "Chưa cấu hình gửi email.")
        email = normalize_email(raw_email)
        review = self._is_review_email(email)
        if review:
            check_syntax(email)
        else:
            if guest:
                await self._client_checks(email, app_check_token, captcha_token)
            email = await validate_login_email(self.db, self.redis, email)
            await self._ensure_email_not_locked(email)
            if purpose != "step_up":
                await self._ensure_request_gap(email, purpose)
            await self._consume_email_quota(email, sends=deliver)
            if guest:
                await self._note_ip_email(email)
        # Step 7: only the newest code for this email + purpose is valid.
        await self.db.execute(
            update(OtpChallenge)
            .where(
                OtpChallenge.email == email,
                OtpChallenge.purpose == purpose,
                OtpChallenge.status == "pending",
            )
            .values(status="cancelled")
            .execution_options(synchronize_session=False)
        )
        now = utcnow()
        cid = new_id()
        code = self._new_email_code(email)
        ch = OtpChallenge(
            id=cid,
            email=email,
            code_hash=code_hash(cid, code),
            channel="email",
            purpose=purpose,
            status="pending",
            attempts=0,
            send_count=1,
            last_sent_at=now,
            expires_at=now + timedelta(seconds=settings.otp_ttl_seconds),
            user_id=user_id,
            ip=self.ip,
            delivery_status="sent" if (review or not deliver) else "queued",
        )
        self.db.add(ch)
        await self.db.flush()
        if deliver and not review:
            self._outgoing.append(make_job(cid, code, 1))
        log.info(
            "email_otp_issued",
            purpose=purpose,
            to=mask_email(email),
            review=review,
            decoy=not deliver,
        )
        return OtpSent(ch, mask_email(email), settings.otp_resend_after_seconds, self._echo(code))

    async def _ensure_request_gap(self, email: str, purpose: str) -> None:
        """BR-01-32: 60 s between two codes for the same address; the pending one stays valid."""
        last = await self.db.scalar(
            select(OtpChallenge.last_sent_at)
            .where(
                OtpChallenge.email == email,
                OtpChallenge.purpose == purpose,
                OtpChallenge.status == "pending",
            )
            .order_by(OtpChallenge.last_sent_at.desc())
            .limit(1)
        )
        if last is not None and (wait := _wait_s(last, utcnow())) > 0:
            raise _too_soon(wait)

    async def dispatch_pending(self) -> None:
        """Hands queued email jobs to the dispatcher. Call AFTER the challenge is committed so
        the worker can read it."""
        jobs, self._outgoing = self._outgoing, []
        if not jobs or self.email is None:
            return
        for job in jobs:
            try:
                await self.email.dispatch(job)
            except Exception as e:  # noqa: BLE001 - the challenge stays "queued"; app polls
                log.error(
                    "email_otp_enqueue_failed",
                    challenge_id=str(job.challenge_id),
                    error=type(e).__name__,
                )
                await self.db.execute(
                    update(OtpChallenge)
                    .where(
                        OtpChallenge.id == job.challenge_id,
                        OtpChallenge.send_count == job.send_count,
                    )
                    .values(delivery_status="delivery_failed")
                    .execution_options(synchronize_session=False)
                )
                await self.db.commit()

    async def status(self, challenge_id: uuid.UUID) -> OtpChallenge:
        ch = await self.db.get(OtpChallenge, challenge_id)
        if ch is None:
            raise _not_found()
        return ch

    # ------------------------------------------------------------------ resend
    async def resend(self, challenge_id: uuid.UUID, channel: str) -> OtpSent:
        ch = await self.db.scalar(
            select(OtpChallenge).where(OtpChallenge.id == challenge_id).with_for_update()
        )
        now = utcnow()
        if (
            ch is None
            or ch.consumed_at is not None
            or ch.status in ("verified", "cancelled")
            or ch.purpose == "step_up"
        ):
            raise _not_found()
        if ch.email is None:
            self._ensure_phone_enabled()
            if channel == "email":
                raise AppError(
                    422, "CHANNEL_UNAVAILABLE", "Kênh gửi mã không khả dụng.", {"fallback": "sms"}
                )
        if now > ch.expires_at + timedelta(seconds=settings.otp_resend_window_seconds):
            raise _not_found()
        if ch.status == "failed" or ch.attempts >= settings.otp_max_attempts:
            raise _too_many(ch)
        await self._ensure_target_not_locked(ch)
        if (wait := _wait_s(ch.last_sent_at, now)) > 0:
            raise _too_soon(wait)
        if ch.send_count - 1 >= settings.otp_max_resends:
            raise _rate_limited(settings.otp_resend_window_seconds)
        if ch.email is not None:
            return await self._resend_email(ch, now)
        assert ch.phone_e164 is not None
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

    async def _resend_email(self, ch: OtpChallenge, now: datetime) -> OtpSent:
        """UC-01-08 A1: new code in the same challenge, attempts kept, 5 more minutes; counts
        against the email quotas."""
        assert ch.email is not None
        review = self._is_review_email(ch.email)
        # Decoy forgot-password challenge (no account behind it): never mail anything.
        decoy = ch.purpose == "reset_password" and ch.user_id is None
        if not review:
            await self._consume_email_quota(ch.email, sends=not decoy)
        code = self._new_email_code(ch.email)
        ch.code_hash = code_hash(ch.id, code)
        ch.send_count += 1
        ch.last_sent_at = now
        ch.expires_at = now + timedelta(seconds=settings.otp_ttl_seconds)
        ch.delivery_status = "sent" if (review or decoy) else "queued"
        ch.provider = None
        ch.provider_message_id = None
        await self.db.flush()
        if not (review or decoy):
            self._outgoing.append(make_job(ch.id, code, ch.send_count))
        return OtpSent(
            ch, mask_email(ch.email), settings.otp_resend_after_seconds, self._echo(code)
        )

    # ------------------------------------------------------------------ verify
    async def verify(
        self, challenge_id: uuid.UUID, code: str, purposes: tuple[str, ...] = ("login",)
    ) -> OtpChallenge:
        """Consumes the challenge or raises (UC-01-08 steps 19–21). The attempt counter is
        incremented BEFORE comparing; wrong-code errors carry ``persist=True`` so the counter is
        committed even though the request fails."""
        ch = await self.db.scalar(
            select(OtpChallenge).where(OtpChallenge.id == challenge_id).with_for_update()
        )
        if ch is None or ch.purpose not in purposes:
            raise _not_found()
        if ch.email is None:
            self._ensure_phone_enabled()
        await self._ensure_target_not_locked(ch)
        if ch.consumed_at is not None or ch.status in ("verified", "cancelled"):
            raise _invalid()
        if ch.status == "failed" or ch.attempts >= settings.otp_max_attempts:
            raise _too_many(ch)
        now = utcnow()
        if now >= ch.expires_at:
            raise AppError(400, "OTP_EXPIRED", "Mã đã hết hạn. Hãy bấm Gửi lại để nhận mã mới.")

        ch.attempts += 1
        if not hmac.compare_digest(ch.code_hash, code_hash(ch.id, code)):
            left = settings.otp_max_attempts - ch.attempts
            publish(
                self.db,
                "auth.otp_failed",
                "user",
                ch.user_id or ch.id,
                {"attempts": ch.attempts, "channel": ch.channel},
            )
            if left <= 0:
                ch.status = "failed"
                if ch.email:
                    await self._on_email_exhausted(ch.email)
                elif ch.phone_e164:
                    await self._on_exhausted(ch.phone_e164)
                raise _too_many(ch, persist=True)
            raise _invalid(left, persist=True)

        # Concurrency (F01 §9): only one verify can flip consumed_at.
        res = await self.db.execute(
            update(OtpChallenge)
            .where(
                OtpChallenge.id == ch.id,
                OtpChallenge.consumed_at.is_(None),
                OtpChallenge.status == "pending",
            )
            .values(consumed_at=now, status="verified", attempts=ch.attempts)
            .execution_options(synchronize_session=False)
        )
        if res.rowcount != 1:  # type: ignore[attr-defined]
            raise _invalid()
        ch.consumed_at = now
        ch.status = "verified"
        if ch.phone_e164:
            await self.redis.delete(f"otp:exhausted:{ch.phone_e164}")
        return ch

    async def _on_email_exhausted(self, email: str) -> None:
        """BR-01-35: 3 exhausted challenges within 24 h lock the address for 30 minutes."""
        tag = _email_tag(email)
        k = f"otp:email_exhausted:{tag}"
        n = int(await self.redis.incr(k))
        if n == 1:
            await self.redis.expire(k, 86400)
        if n < settings.email_lock_after_exhausted:
            return
        await self.redis.delete(k)
        seconds = settings.email_lock_minutes * 60
        until = utcnow() + timedelta(seconds=seconds)
        await self.redis.set(f"otp:email_lock:{tag}", str(until.timestamp()), ex=seconds)
        log.warning("email_locked", to=mask_email(email), until=until.isoformat())
        publish(
            self.db,
            "auth.email_locked",
            "email",
            new_id(),
            {"email_masked": mask_email(email), "until": until.isoformat()},
        )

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
