"""RegistrationService (F05 UC-05-05…08, UC-05-12): slots, waitlist, approvals, roster and
check-in. Every write locks the session row first (I-04, ARCHITECTURE §7)."""

import hashlib
import hmac
import time as _time
import uuid
from collections.abc import Mapping
from dataclasses import dataclass
from datetime import UTC, datetime, time, timedelta
from typing import Literal

from geoalchemy2 import Geography
from sqlalchemy import Float, cast, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import (
    ClubMember,
    Fund,
    GracePeriod,
    Invite,
    Session,
    SessionRegistration,
    User,
    Venue,
)
from app.schemas.session import CheckInQrOut, RegistrationOut
from app.services.rating.service import RatingService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import permission_denied
from app.services.sessions import slots
from app.services.sessions.rules import (
    CHECKIN_OPENS_BEFORE,
    PROMOTED_GRACE,
    VN_TZ,
    local_date,
)
from app.services.sessions.service import SessionService, club_id_of, eff_status
from app.services.sessions.views import registration_outs

QR_ROTATE_S = 30  # BR-05-25
GEO_RADIUS_M = 200
GEO_MAX_ACCURACY_M = 100

Order = Literal["session", "invite"]


CHANGED_GRACE = timedelta(hours=24)
GRACE_WEEKLY_SESSIONS = 2  # F08 BR-08-38: during a debt grace, 2 sessions per ISO week


@dataclass
class RegisterResult:
    registration: SessionRegistration
    created: bool


def registration_not_found() -> AppError:
    return AppError(404, "REGISTRATION_NOT_FOUND", "Không tìm thấy lượt đăng ký.")


def not_registered() -> AppError:
    return AppError(404, "NOT_REGISTERED", "Bạn chưa đăng ký buổi này.")


# ------------------------------------------------------------------- QR check-in tokens
def _qr_key() -> bytes:
    return hashlib.sha256(b"checkin-qr:" + settings.jwt_secret.encode()).digest()


def qr_token(session_id: uuid.UUID, bucket: int) -> str:
    """HMAC(session_id, floor(now / 30 s)), shortened for a dense QR (BR-05-25)."""
    msg = f"{session_id}:{bucket}".encode()
    return hmac.new(_qr_key(), msg, hashlib.sha256).hexdigest()[:20]


def qr_bucket(at: float | None = None) -> int:
    return int((at if at is not None else _time.time()) // QR_ROTATE_S)


def qr_valid(session_id: uuid.UUID, token: str, at: float | None = None) -> bool:
    """Accepts the current and the previous window (UC-05-08)."""
    b = qr_bucket(at)
    return any(hmac.compare_digest(qr_token(session_id, x), token) for x in (b, b - 1))


class RegistrationService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.sessions = SessionService(db)

    # -------------------------------------------------------------- helpers
    async def _lock(self, session_id: uuid.UUID) -> Session:
        return await self.sessions.get(session_id, lock=True)

    async def _member(self, s: Session, user_id: uuid.UUID) -> ClubMember | None:
        return await self.db.scalar(
            select(ClubMember).where(
                ClubMember.club_id == club_id_of(s), ClubMember.user_id == user_id
            )
        )

    async def _reg(self, s: Session, rid: uuid.UUID) -> SessionRegistration:
        r = await self.db.get(SessionRegistration, rid)
        if r is None or r.session_id != s.id:
            raise registration_not_found()
        return r

    async def outs(
        self, regs: list[SessionRegistration], *, show_full: bool = True
    ) -> list[RegistrationOut]:
        return await registration_outs(self.db, regs, show_full=show_full)

    # ------------------------------------------------------------- register
    async def register(
        self,
        session_id: uuid.UUID,
        actor_id: uuid.UUID,
        audit_actor: AuditActor,
        *,
        user_id: uuid.UUID | None = None,
        guest_name: str | None = None,
        override_reason: str | None = None,
        invite: Invite | None = None,
        order: Order = "session",
    ) -> RegisterResult:
        """BR-05-10 check order (or BR-10-08 when ``order='invite'``), all under
        ``SELECT … FOR UPDATE`` on the session (I-04)."""
        s = await self._lock(session_id)
        ctx = await self.sessions.context(s, actor_id)
        target = user_id if user_id is not None else (None if guest_name else actor_id)
        admin = guest_name is not None or (target is not None and target != actor_id)
        if admin:
            ctx.require("session.roster.manage")
            if target is not None and await self.db.get(User, target) is None:
                raise AppError(404, "USER_NOT_FOUND", "Không tìm thấy người dùng.")
        elif ctx.is_member and not ctx.restricted and not ctx.can("session.register"):
            raise permission_denied("session.register")
        now = utcnow()
        held = await slots.holders(self.db, s.id)
        eff = eff_status(s, held, now)
        # (1) status, (2) registration deadline — BCM may still add late-comers (UC-05-12 A1)
        if admin:
            if eff not in ("open", "full", "closed", "ongoing"):
                raise AppError(409, "SESSION_NOT_OPEN", "Buổi không còn nhận đăng ký.")
        elif eff == "closed":
            raise AppError(
                409,
                "REGISTRATION_CLOSED",
                "Đã hết hạn đăng ký buổi này.",
                {"registration_closes_at": (s.registration_closes_at or s.start_at).isoformat()},
            )
        elif eff not in ("open", "full"):
            raise AppError(409, "SESSION_NOT_OPEN", "Buổi không còn nhận đăng ký.")
        member = await self._member(s, target) if target is not None else None
        if member is not None and member.status == "banned":
            raise AppError(403, "MEMBER_BANNED", "Bạn không thể tham gia CLB này.")
        is_guest = member is None or member.status != "active"
        restricted = not is_guest and member is not None and member.standing == "restricted"
        # (3) audience
        if not admin and is_guest and s.audience == "club_members":
            raise AppError(
                403,
                "SESSION_MEMBERS_ONLY",
                "Buổi này chỉ dành cho thành viên CLB.",
                {"club_id": str(s.club_id)},
            )

        async def check_elo() -> None:  # BR-05-11: guests only, BCM may override
            if admin or not is_guest or target is None:
                return
            if s.elo_min is None and s.elo_max is None:
                return
            pr = await RatingService(self.db).current_rating(target)
            rating = pr.rating if pr else None
            if rating is None or not (
                (s.elo_min is None or rating >= s.elo_min)
                and (s.elo_max is None or rating <= s.elo_max)
            ):
                raise AppError(
                    422,
                    "ELO_OUT_OF_RANGE",
                    f"Elo của bạn {rating or '—'}, buổi nhận {s.elo_min or '…'}–"
                    f"{s.elo_max or '…'}.",
                    {"rating": rating, "min": s.elo_min, "max": s.elo_max},
                )

        def check_standing() -> None:  # BR-05-12
            if not restricted:
                return
            if admin and override_reason:
                return
            if order == "invite":
                raise AppError(
                    409,
                    "MEMBER_HAS_DEBT",
                    "Bạn đang nợ quỹ CLB. Hãy thanh toán để giữ slot.",
                    {"club_id": str(s.club_id)},
                )
            raise AppError(
                403,
                "MEMBER_RESTRICTED",
                "Bạn đang bị hạn chế do còn nợ quỹ. Hãy thanh toán để mở lại quyền.",
                {"club_id": str(s.club_id), "override_reason_required": admin},
            )

        if order == "invite":  # BR-10-08: debt before Elo
            check_standing()
            await check_elo()
        else:
            await check_elo()
            check_standing()
        if not admin and not is_guest and target is not None:
            await self._check_grace_week(s, target)
        # (6) duplicates
        if target is not None:
            dup = await self.db.scalar(
                select(SessionRegistration).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.user_id == target,
                    SessionRegistration.status != "cancelled",
                )
            )
            if dup is not None:
                if order == "invite":
                    return RegisterResult(dup, False)  # F10 A3: idempotent
                raise AppError(
                    409,
                    "ALREADY_REGISTERED",
                    "Đã có trong danh sách buổi này.",
                    {"registration_id": str(dup.id), "status": dup.status},
                )
        reg = SessionRegistration(
            session_id=s.id,
            user_id=target,
            guest_name=guest_name if target is None else None,
            is_guest=is_guest,
            source="admin" if admin else ("invite" if invite is not None else "manual"),
            invite_id=invite.id if invite is not None else None,
            decided_by=actor_id if admin else None,
            cancel_fee_waived=False,
        )
        # (7) guests needing approval do not take a slot yet (UC-05-05 A2)
        if not admin and is_guest and s.guests_need_approval:
            reg.status = "pending_approval"
        else:
            slot = await slots.free_slot(self.db, s)
            if slot is not None:
                reg.status, reg.slot_no = "registered", slot
            elif admin:
                raise self._full(s, waitlist=False)
            else:
                reg.status, reg.waitlist_pos = "waitlisted", await self._next_waitlist_pos(s)
        self.db.add(reg)
        await self.db.flush()
        await slots.refresh_status(self.db, s)
        if admin:
            await AuditService(self.db).record(
                club_id_of(s),
                audit_actor,
                "session.roster.add",
                "session_registration",
                reg.id,
                None,
                {
                    "session_id": s.id,
                    "user_id": target,
                    "guest_name": reg.guest_name,
                    "slot_no": reg.slot_no,
                    "override_reason": override_reason,
                    "standing_override": restricted,
                },
            )
        publish(
            self.db,
            "session.registration.changed",
            "session",
            s.id,
            {
                "registration_id": str(reg.id),
                "user_id": str(target) if target else None,
                "status": reg.status,
                "slot_no": reg.slot_no,
                "source": reg.source,
            },
        )
        return RegisterResult(reg, True)

    async def _check_grace_week(self, s: Session, user_id: uuid.UUID) -> None:
        """F08 BR-08-38: a member on an active grace registers for at most 2 sessions of the
        club per ISO week (Monday–Sunday, VN time) of the session's start."""
        if s.club_id is None:
            return
        grace = await self.db.scalar(
            select(GracePeriod.id)
            .join(Fund, Fund.id == GracePeriod.fund_id)
            .where(
                Fund.club_id == s.club_id,
                GracePeriod.user_id == user_id,
                GracePeriod.status == "active",
            )
        )
        if grace is None:
            return
        day = local_date(s.start_at)
        start = datetime.combine(day - timedelta(days=day.weekday()), time(0), VN_TZ)
        n = await self.db.scalar(
            select(func.count())
            .select_from(SessionRegistration)
            .join(Session, Session.id == SessionRegistration.session_id)
            .where(
                Session.club_id == s.club_id,
                Session.id != s.id,
                Session.status != "cancelled",
                Session.start_at >= start,
                Session.start_at < start + timedelta(days=7),
                SessionRegistration.user_id == user_id,
                SessionRegistration.status != "cancelled",
            )
        )
        if (n or 0) >= GRACE_WEEKLY_SESSIONS:
            raise AppError(
                409,
                "GRACE_WEEKLY_LIMIT",
                "Trong thời gian ân hạn, bạn chỉ đăng ký tối đa 2 buổi mỗi tuần.",
                {"limit": GRACE_WEEKLY_SESSIONS, "grace_id": str(grace)},
            )

    @staticmethod
    def _full(s: Session, *, waitlist: bool) -> AppError:
        return AppError(
            409,
            "SESSION_FULL",
            f"Buổi đã đủ {s.capacity}/{s.capacity} người.",
            {"capacity": s.capacity, "waitlist_available": waitlist},
        )

    async def _next_waitlist_pos(self, s: Session) -> int:
        if not s.allow_waitlist or s.waitlist_max <= 0:
            raise self._full(s, waitlist=False)
        queue = await slots.waitlist(self.db, s.id)
        if len(queue) >= s.waitlist_max:
            raise AppError(
                409,
                "WAITLIST_FULL",
                f"Hàng chờ đã đủ {s.waitlist_max}/{s.waitlist_max} người.",
                {"waitlist_max": s.waitlist_max},
            )
        return max((r.waitlist_pos or 0 for r in queue), default=0) + 1

    # ---------------------------------------------------------------- cancel
    async def cancel_mine(self, session_id: uuid.UUID, user_id: uuid.UUID) -> SessionRegistration:
        """UC-05-07: free before ``start − cancel_free_hours`` (BR-05-15), within 30′ after a
        late promotion (BR-05-17) or when someone from the waitlist takes the slot (BR-05-16)."""
        s = await self._lock(session_id)
        reg = await self.db.scalar(
            select(SessionRegistration).where(
                SessionRegistration.session_id == s.id,
                SessionRegistration.user_id == user_id,
                SessionRegistration.status.in_(("registered", "waitlisted", "pending_approval")),
            )
        )
        if reg is None:
            raise not_registered()
        now = utcnow()
        if now >= s.start_at:
            raise AppError(
                409,
                "CANCEL_TOO_LATE",
                "Buổi đã bắt đầu, hãy liên hệ Ban chuyên môn.",
            )
        held_slot = reg.status == "registered"
        free = True
        if held_slot:
            hours = await self.sessions.cancel_free_hours(s)
            free_until = s.start_at - timedelta(hours=hours)
            free = now <= free_until
            if not free and reg.promoted_at is not None and reg.promoted_at > free_until:
                free = now <= reg.promoted_at + PROMOTED_GRACE
            if not free and s.changed_at is not None:
                free = now <= s.changed_at + CHANGED_GRACE  # BR-05-15: time/venue changed
        reg.status, reg.cancelled_at, reg.cancelled_by = "cancelled", now, user_id
        reg.cancel_fee_waived, reg.waitlist_pos = free, None
        await self.db.flush()
        if held_slot:
            promoted = await slots.promote(self.db, s, now)
            if promoted and not free:
                reg.cancel_fee_waived = True
        else:
            await slots.compact_waitlist(self.db, s.id)
        await slots.refresh_status(self.db, s)
        publish(
            self.db,
            "session.registration.changed",
            "session",
            s.id,
            {"registration_id": str(reg.id), "user_id": str(user_id), "status": "cancelled"},
        )
        return reg

    async def cancel_future_in_club(
        self, club_id: uuid.UUID, user_id: uuid.UUID, reason: str
    ) -> int:
        """Leaving / being removed from a club drops the member's upcoming registrations in
        that club (F03 UC-03-09). Not the member's choice → never charged
        (``cancel_fee_waived``); freed slots go to the waitlist."""
        now = utcnow()
        session_ids = list(
            (
                await self.db.scalars(
                    select(Session.id)
                    .join(SessionRegistration, SessionRegistration.session_id == Session.id)
                    .where(
                        Session.club_id == club_id,
                        Session.start_at > now,
                        Session.status.in_(("draft", "open", "full", "closed")),
                        SessionRegistration.user_id == user_id,
                        SessionRegistration.status.in_(
                            ("registered", "waitlisted", "pending_approval")
                        ),
                    )
                    .order_by(Session.start_at)
                )
            ).all()
        )
        for sid in session_ids:
            s = await self._lock(sid)
            reg = await self.db.scalar(
                select(SessionRegistration).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.user_id == user_id,
                    SessionRegistration.status.in_(
                        ("registered", "waitlisted", "pending_approval")
                    ),
                )
            )
            if reg is None:
                continue
            held = reg.status == "registered"
            reg.status, reg.cancelled_at, reg.cancel_reason = "cancelled", now, reason
            reg.cancel_fee_waived, reg.waitlist_pos = True, None
            await self.db.flush()
            if held:
                await slots.promote(self.db, s, now)
            else:
                await slots.compact_waitlist(self.db, s.id)
            await slots.refresh_status(self.db, s)
            publish(
                self.db,
                "session.registration.changed",
                "session",
                s.id,
                {"registration_id": str(reg.id), "user_id": str(user_id), "status": "cancelled"},
            )
        return len(session_ids)

    # ------------------------------------------------------------ BCM roster
    async def _admin(self, session_id: uuid.UUID, user_id: uuid.UUID, key: str) -> Session:
        s = await self._lock(session_id)
        ctx = await self.sessions.context(s, user_id)
        ctx.require(key)
        if s.status == "settled":
            raise AppError(409, "SESSION_ALREADY_SETTLED", "Buổi đã tất toán.")
        return s

    async def approve(
        self, session_id: uuid.UUID, rid: uuid.UUID, user_id: uuid.UUID, actor: AuditActor
    ) -> SessionRegistration:
        s = await self._admin(session_id, user_id, "session.roster.manage")
        if s.status == "cancelled":
            raise AppError(409, "SESSION_NOT_OPEN", "Buổi đã huỷ.")
        r = await self._reg(s, rid)
        if r.status != "pending_approval":
            raise AppError(409, "REGISTRATION_NOT_PENDING", "Lượt đăng ký không ở trạng thái chờ.")
        slot = await slots.free_slot(self.db, s)
        if slot is not None:
            r.status, r.slot_no = "registered", slot
        else:
            r.status, r.waitlist_pos = "waitlisted", await self._next_waitlist_pos(s)
        r.decided_by = user_id
        await self.db.flush()
        await slots.refresh_status(self.db, s)
        await self._audit(s, actor, "session.guest.approve", r, {"status": r.status})
        return r

    async def reject(
        self,
        session_id: uuid.UUID,
        rid: uuid.UUID,
        user_id: uuid.UUID,
        actor: AuditActor,
        reason: str | None = None,
    ) -> SessionRegistration:
        s = await self._admin(session_id, user_id, "session.roster.manage")
        r = await self._reg(s, rid)
        if r.status != "pending_approval":
            raise AppError(409, "REGISTRATION_NOT_PENDING", "Lượt đăng ký không ở trạng thái chờ.")
        now = utcnow()
        r.status, r.cancelled_at, r.cancel_fee_waived = "cancelled", now, True
        r.decided_by, r.cancelled_by, r.cancel_reason = user_id, user_id, reason
        await self.db.flush()
        await self._audit(s, actor, "session.guest.reject", r, {"reason": reason})
        return r

    async def remove(
        self,
        session_id: uuid.UUID,
        rid: uuid.UUID,
        user_id: uuid.UUID,
        actor: AuditActor,
        reason: str | None = None,
    ) -> SessionRegistration:
        """UC-05-12 step 4: BCM removes someone, no fee, then the waitlist moves up."""
        s = await self._admin(session_id, user_id, "session.roster.manage")
        r = await self._reg(s, rid)
        if r.status == "cancelled":
            raise registration_not_found()
        before = {"status": r.status, "slot_no": r.slot_no}
        held = r.status in ("registered", "checked_in")
        now = utcnow()
        r.status, r.cancelled_at, r.cancel_fee_waived = "cancelled", now, True
        r.cancelled_by, r.cancel_reason, r.waitlist_pos = user_id, reason, None
        await self.db.flush()
        if held:
            await slots.promote(self.db, s, now)
        else:
            await slots.compact_waitlist(self.db, s.id)
        await slots.refresh_status(self.db, s)
        await self._audit(s, actor, "session.roster.remove", r, {"reason": reason}, before)
        return r

    async def patch(
        self,
        session_id: uuid.UUID,
        rid: uuid.UUID,
        user_id: uuid.UUID,
        actor: AuditActor,
        *,
        status: Literal["checked_in", "no_show"] | None,
        cancel_fee_waived: bool | None,
    ) -> SessionRegistration:
        """BCM fixes attendance until settlement (BR-05-26) or waives a late-cancel fee."""
        s = await self._admin(session_id, user_id, "session.checkin.manage")
        r = await self._reg(s, rid)
        before = {"status": r.status, "cancel_fee_waived": r.cancel_fee_waived}
        if status is not None:
            if r.status not in ("registered", "checked_in", "no_show"):
                raise AppError(
                    409,
                    "REGISTRATION_NOT_HOLDING",
                    "Chỉ đổi điểm danh cho người đang giữ slot.",
                )
            if status == "checked_in" and r.status != "checked_in":
                r.checked_in_at, r.check_in_method = utcnow(), "manual"
            r.status = status
        if cancel_fee_waived is not None:
            if r.status != "cancelled":
                raise AppError(
                    409, "REGISTRATION_NOT_CANCELLED", "Chỉ miễn phí huỷ cho lượt đã huỷ."
                )
            r.cancel_fee_waived = cancel_fee_waived
        await self.db.flush()
        await self._audit(
            s,
            actor,
            "session.roster.mark",
            r,
            {"status": r.status, "cancel_fee_waived": r.cancel_fee_waived},
            before,
        )
        return r

    async def _audit(
        self,
        s: Session,
        actor: AuditActor,
        action: str,
        r: SessionRegistration,
        after: Mapping[str, object],
        before: Mapping[str, object] | None = None,
    ) -> None:
        """BR-05-29: every BCM roster action is audited."""
        await AuditService(self.db).record(
            club_id_of(s),
            actor,
            action,
            "session_registration",
            r.id,
            dict(before) if before is not None else None,
            {"session_id": s.id, "user_id": r.user_id, "guest_name": r.guest_name, **after},
        )
        publish(
            self.db,
            "session.registration.changed",
            "session",
            s.id,
            {"registration_id": str(r.id), "status": r.status, "action": action},
        )

    # ------------------------------------------------------------- check-in
    @staticmethod
    def _window(s: Session, now: datetime, *, allow_after_end: bool = False) -> None:
        if s.status == "cancelled":
            raise AppError(409, "SESSION_NOT_OPEN", "Buổi đã huỷ.")
        if now < s.start_at - CHECKIN_OPENS_BEFORE:
            raise AppError(
                409,
                "CHECKIN_TOO_EARLY",
                "Chưa tới giờ check-in (mở trước giờ chơi 60 phút).",
                {"opens_at": (s.start_at - CHECKIN_OPENS_BEFORE).isoformat()},
            )
        if not allow_after_end and now > s.end_at:
            raise AppError(409, "CHECKIN_CLOSED", "Buổi đã kết thúc, không thể check-in.")

    async def check_in_self(
        self,
        session_id: uuid.UUID,
        user_id: uuid.UUID,
        *,
        method: Literal["manual", "qr", "geo"],
        token: str | None = None,
        lat: float | None = None,
        lng: float | None = None,
        accuracy_m: float | None = None,
    ) -> tuple[SessionRegistration, bool, int | None]:
        """UC-05-08. Returns (registration, already_checked_in, distance_m). No coordinates
        are stored (NFR-06)."""
        s = await self._lock(session_id)
        reg = await self.db.scalar(
            select(SessionRegistration).where(
                SessionRegistration.session_id == s.id,
                SessionRegistration.user_id == user_id,
                SessionRegistration.status.in_(("registered", "checked_in")),
            )
        )
        if reg is None:
            raise not_registered()
        if reg.status == "checked_in":  # E5: idempotent
            return reg, True, None
        now = utcnow()
        self._window(s, now)
        distance: int | None = None
        if method == "qr":
            if not token or not qr_valid(s.id, token):
                raise AppError(422, "CHECKIN_QR_INVALID", "Mã QR check-in sai hoặc đã hết hạn.")
        elif method == "geo":
            distance = await self._distance(s, lat, lng, accuracy_m)
        reg.status, reg.checked_in_at, reg.check_in_method = "checked_in", now, method
        await self.db.flush()
        publish(
            self.db,
            "session.checked_in",
            "session",
            s.id,
            {"user_id": str(user_id), "at": now.isoformat(), "method": method},
        )
        return reg, False, distance

    async def _distance(
        self, s: Session, lat: float | None, lng: float | None, accuracy_m: float | None
    ) -> int:
        if lat is None or lng is None:
            raise AppError(422, "VALIDATION_ERROR", "Thiếu toạ độ.", {"fields": ["lat", "lng"]})
        if accuracy_m is None or accuracy_m > GEO_MAX_ACCURACY_M:
            raise AppError(
                422,
                "CHECKIN_LOW_ACCURACY",
                "Vị trí chưa đủ chính xác, hãy dùng QR check-in.",
                {"max_accuracy_m": GEO_MAX_ACCURACY_M},
            )
        if s.venue_id is None:
            raise AppError(422, "CHECKIN_OUT_OF_RANGE", "Buổi chưa có sân.", {"distance_m": None})
        pt = cast(func.ST_SetSRID(func.ST_MakePoint(lng, lat), 4326), Geography(srid=4326))
        d = await self.db.scalar(
            select(cast(func.ST_Distance(Venue.location, pt), Float)).where(Venue.id == s.venue_id)
        )
        dist = int(round(d or 0))
        if dist > GEO_RADIUS_M:
            raise AppError(
                422,
                "CHECKIN_OUT_OF_RANGE",
                f"Bạn đang cách sân {dist} m, hãy dùng QR check-in.",
                {"distance_m": dist, "radius_m": GEO_RADIUS_M},
            )
        return dist

    async def check_in_by_admin(
        self, session_id: uuid.UUID, rid: uuid.UUID, user_id: uuid.UUID, actor: AuditActor
    ) -> tuple[SessionRegistration, bool]:
        """UC-05-08 A1/A2: BCM checks someone in (guests without the app too), audited."""
        s = await self._admin(session_id, user_id, "session.checkin.manage")
        r = await self._reg(s, rid)
        if r.status == "checked_in":
            return r, True
        if r.status not in ("registered", "no_show"):
            raise AppError(
                409, "REGISTRATION_NOT_HOLDING", "Chỉ điểm danh cho người đang giữ slot."
            )
        now = utcnow()
        self._window(s, now, allow_after_end=True)
        before = {"status": r.status}
        r.status, r.checked_in_at, r.check_in_method = "checked_in", now, "manual"
        await self.db.flush()
        await self._audit(s, actor, "session.checkin.manual", r, {"status": r.status}, before)
        return r, False

    async def check_in_qr(self, session_id: uuid.UUID, user_id: uuid.UUID) -> CheckInQrOut:
        s = await self.sessions.get(session_id)
        ctx = await self.sessions.context(s, user_id)
        ctx.require("session.checkin.manage")
        b = qr_bucket()
        tok = qr_token(s.id, b)
        return CheckInQrOut(
            token=tok,
            payload=f"smashclub://checkin/{s.id}?t={tok}",
            rotate_s=QR_ROTATE_S,
            expires_at=datetime.fromtimestamp((b + 1) * QR_ROTATE_S, UTC),
        )

    # ----------------------------------------------------------------- read
    async def list(
        self, session_id: uuid.UUID, user_id: uuid.UUID, status: str | None
    ) -> list[RegistrationOut]:
        s, ctx = await self.sessions.viewable(session_id, user_id)
        q = select(SessionRegistration).where(SessionRegistration.session_id == s.id)
        if status:
            q = q.where(SessionRegistration.status == status)
        else:
            q = q.where(SessionRegistration.status != "cancelled")
        regs = list(
            (
                await self.db.scalars(
                    q.order_by(
                        SessionRegistration.slot_no.nulls_last(),
                        SessionRegistration.waitlist_pos.nulls_last(),
                        SessionRegistration.created_at,
                    )
                )
            ).all()
        )
        return await registration_outs(self.db, regs, show_full=ctx.is_member)
