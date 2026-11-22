"""InviteService (F10, module M11): session / club codes, settings, regenerate / revoke, the
public preview (rate-limited) and redemption."""

import hashlib
import uuid
from datetime import datetime, timedelta
from typing import Any

from redis.asyncio import Redis
from sqlalchemy import func, or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm.attributes import set_committed_value

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.core.redis import Limit, RateLimiter
from app.models import (
    Club,
    ClubJoinRequest,
    ClubMember,
    Court,
    Invite,
    InviteRedemption,
    PlayerProfile,
    Session,
    SessionCourt,
    User,
    Venue,
)
from app.schemas.invite import (
    ClubInviteCreate,
    ClubPreview,
    InviteAcceptIn,
    InviteAcceptOut,
    InviteOut,
    InvitePatch,
    InvitePreviewOut,
    InviterOut,
    MeInvite,
    SessionPreview,
)
from app.services.clubs.membership import MembershipService
from app.services.invites.codes import (
    create_invite,
    create_session_invite,
    is_valid_code,
    normalize_code,
    session_invite_expiry,
)
from app.services.rating.service import RatingService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService
from app.services.sessions import slots
from app.services.sessions.registrations import RegistrationService
from app.services.sessions.service import SessionService, eff_status, require_own
from app.services.sessions.views import ratings_of, registration_out

# TODO(config): move to ``settings.public_link_base`` (BR-10-02: domain is a placeholder).
PUBLIC_LINK_BASE = "https://smashclub.app"
EXPIRES_IN = {"24h": timedelta(hours=24), "7d": timedelta(days=7), "30d": timedelta(days=30)}
PRO_MAX_ACTIVE_CLUB_CODES = 10  # BR-10-17
SCAN_DEDUPE_S = 600  # BR-10-15
LOOKUP_PER_IP = Limit("", 10, 60)  # BR-10-13
LOOKUP_PER_USER = Limit("", 30, 3600)
MISSES_BEFORE_LOCK = 20
LOCK_S = 3600
_CLOSED_SESSION = ("cancelled", "finished", "settled", "ongoing", "closed")
_SUCCESS = {"registered": "registered", "waitlisted": "waitlisted", "pending_approval": "requested"}
_REJECTED = {
    "ELO_OUT_OF_RANGE": "rejected_elo",
    "MEMBER_HAS_DEBT": "rejected_debt",
    "SESSION_FULL": "rejected_full",
    "WAITLIST_FULL": "rejected_full",
    "ALREADY_MEMBER": "already_member",
}


def invite_not_found() -> AppError:
    return AppError(404, "INVITE_NOT_FOUND", "Không tìm thấy mã. Kiểm tra lại 6 ký tự.")


def invite_gone(reason: str) -> AppError:
    msg = {
        "revoked": "Mã đã bị huỷ hoặc đã được thay bằng mã mới.",
        "closed": "Buổi đã đóng đăng ký.",
    }.get(reason, "Mã đã hết hạn.")
    return AppError(410, "INVITE_EXPIRED", msg, {"reason": reason})


def link_for(inv: Invite) -> str:
    return f"{PUBLIC_LINK_BASE}/{'s' if inv.target_type == 'session' else 'c'}/{inv.code}"


def invite_state(inv: Invite, now: datetime, session_status: str | None = None) -> tuple[str, str]:
    """Derived status (F10 §5.1) and the reason used by ``INVITE_EXPIRED``."""
    if inv.revoked_at is not None:
        return "revoked", "revoked"
    if session_status in _CLOSED_SESSION:
        return "expired", "closed"
    if inv.expires_at is not None and inv.expires_at <= now:
        return "expired", "expired"
    if inv.max_uses is not None and inv.uses >= inv.max_uses:
        return "exhausted", "max_uses"
    return "active", ""


class InviteService:
    def __init__(self, db: AsyncSession, redis: Redis | None = None) -> None:
        self.db = db
        self.redis = redis
        self.perms = PermissionService(db)
        self.sessions = SessionService(db)

    # ------------------------------------------------------------------ helpers
    async def _session_status(self, s: Session, now: datetime) -> str:
        return eff_status(s, await slots.holders(self.db, s.id), now)

    async def out(self, inv: Invite) -> InviteOut:
        now = utcnow()
        extra: dict[str, Any] = {}
        sstatus = None
        if inv.target_type == "session":
            s = await self.db.get(Session, inv.target_id)
            if s is not None:
                held = await slots.holders(self.db, s.id)
                sstatus = eff_status(s, held, now)
                extra = {
                    "capacity": s.capacity,
                    "slots_left": max(0, s.capacity - held),
                    "allow_waitlist": s.allow_waitlist,
                }
        else:
            extra = {
                "member_count": await MembershipService(self.db).active_count(inv.target_id),
                "pending_requests": int(
                    await self.db.scalar(
                        select(func.count())
                        .select_from(ClubJoinRequest)
                        .where(
                            ClubJoinRequest.club_id == inv.target_id,
                            ClubJoinRequest.status == "pending",
                        )
                    )
                    or 0
                ),
            }
        status, _ = invite_state(inv, now, sstatus)
        return InviteOut(
            id=inv.id,
            code=inv.code,
            target_type=inv.target_type,
            target_id=inv.target_id,
            occurrence_date=inv.occurrence_date,
            status=status,
            link=link_for(inv),
            qr_content=link_for(inv),
            audience=inv.audience,
            requires_approval=inv.requires_approval,
            elo_min=inv.elo_min,
            elo_max=inv.elo_max,
            max_uses=inv.max_uses,
            uses=inv.uses,
            scans=inv.scans,
            expires_at=inv.expires_at,
            revoked_at=inv.revoked_at,
            created_by=inv.created_by,
            created_at=inv.created_at,
            **extra,
        )

    async def _club_of(self, inv: Invite) -> uuid.UUID:
        if inv.target_type == "club":
            return inv.target_id
        s = await self.db.get(Session, inv.target_id)
        if s is None or s.club_id is None:
            raise invite_not_found()
        return s.club_id

    async def _latest(self, target_type: str, target_id: uuid.UUID) -> Invite | None:
        return await self.db.scalar(
            select(Invite)
            .where(
                Invite.target_type == target_type,
                Invite.target_id == target_id,
                Invite.revoked_at.is_(None),
            )
            .order_by(Invite.created_at.desc(), Invite.id.desc())
            .limit(1)
        )

    async def _session_for_invite(
        self, session_id: uuid.UUID, user_id: uuid.UUID, on: Any = None
    ) -> tuple[Session, MemberContext]:
        s = await self.sessions.get(session_id)
        if on is not None and s.series_id is not None and on != s.occurrence_date:
            sib = await self.db.scalar(
                select(Session).where(
                    Session.series_id == s.series_id, Session.occurrence_date == on
                )
            )
            if sib is None:
                raise AppError(404, "SESSION_NOT_FOUND", "Không có buổi vào ngày này.")
            s = sib
        ctx = await self.sessions.context(s, user_id)
        require_own(ctx, s, "session.invite")
        return s, ctx

    # ---------------------------------------------------------- session codes
    async def session_invite(
        self, session_id: uuid.UUID, user_id: uuid.UUID, on: Any = None
    ) -> Invite:
        """UC-10-01: the session's live code; created on the fly for legacy sessions (A1)."""
        s, _ = await self._session_for_invite(session_id, user_id, on)
        if await self._session_status(s, utcnow()) in ("cancelled", "finished", "settled"):
            raise invite_gone("closed")
        inv = await self._latest("session", s.id)
        if inv is None:
            any_code = await self.db.scalar(
                select(Invite.id).where(Invite.target_type == "session", Invite.target_id == s.id)
            )
            if any_code is not None:  # every code was revoked on purpose
                raise invite_not_found()
            inv = await create_session_invite(self.db, s, user_id)
        return inv

    async def new_session_invite(
        self, session_id: uuid.UUID, user_id: uuid.UUID, on: Any, actor: AuditActor
    ) -> Invite:
        """BR-10-17 (free plan): one live code per session, a new one replaces the old."""
        s, _ = await self._session_for_invite(session_id, user_id, on)
        if await self._session_status(s, utcnow()) in _CLOSED_SESSION:
            raise invite_gone("closed")
        old = await self._revoke_all("session", s.id)
        inv = await create_session_invite(self.db, s, user_id)
        await self._audit(
            s.club_id, actor, "invite.create", inv, {"replaced": old}, target_session=s.id
        )
        return inv

    # ------------------------------------------------------------- club codes
    async def _club_ctx(self, club_id: uuid.UUID, user_id: uuid.UUID) -> Club:
        ctx = await self.perms.context(club_id, user_id)
        ctx.require("members.invite")
        return ctx.club

    @staticmethod
    def _club_approval(club: Club, requested: bool | None) -> bool:
        """BR-10-07: approval clubs always approve; invite-only may waive it; open joins."""
        if club.join_mode == "approval":
            if requested is False:
                raise validation_error(
                    "requires_approval", "CLB ở chế độ Duyệt nên mã luôn cần duyệt."
                )
            return True
        if requested is None:
            return club.join_mode != "open"
        return requested

    async def club_invite(
        self, club_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor
    ) -> Invite:
        club = await self._club_ctx(club_id, user_id)
        inv = await self._latest("club", club.id)
        if inv is None:
            inv = await self._new_club_code(club, user_id, ClubInviteCreate(), actor, revoke=False)
        return inv

    async def new_club_invite(
        self, club_id: uuid.UUID, user_id: uuid.UUID, body: ClubInviteCreate, actor: AuditActor
    ) -> Invite:
        club = await self._club_ctx(club_id, user_id)
        return await self._new_club_code(club, user_id, body, actor, revoke=club.plan != "pro")

    async def _new_club_code(
        self,
        club: Club,
        user_id: uuid.UUID,
        body: ClubInviteCreate,
        actor: AuditActor,
        *,
        revoke: bool,
    ) -> Invite:
        now = utcnow()
        old: list[str] = []
        if revoke:  # free plan: 1 live club code (BR-10-17), the new one replaces it
            old = await self._revoke_all("club", club.id)
        else:
            live = int(
                await self.db.scalar(
                    select(func.count())
                    .select_from(Invite)
                    .where(
                        Invite.target_type == "club",
                        Invite.target_id == club.id,
                        Invite.revoked_at.is_(None),
                        or_(Invite.expires_at.is_(None), Invite.expires_at > now),
                    )
                )
                or 0
            )
            if live >= PRO_MAX_ACTIVE_CLUB_CODES:
                raise AppError(
                    409,
                    "INVITE_LIMIT_REACHED",
                    f"Tối đa {PRO_MAX_ACTIVE_CLUB_CODES} mã CLB đang hoạt động.",
                )
        delta = EXPIRES_IN.get(body.expires_in)
        inv = await create_invite(
            self.db,
            target_type="club",
            target_id=club.id,
            created_by=user_id,
            expires_at=now + delta if delta else None,
            requires_approval=self._club_approval(club, body.requires_approval),
            elo_min=club.elo_min,
            elo_max=club.elo_max,
            max_uses=body.max_uses,
        )
        await self._audit(club.id, actor, "invite.create", inv, {"replaced": old})
        return inv

    async def _revoke_all(self, target_type: str, target_id: uuid.UUID) -> list[str]:
        rows = (
            await self.db.scalars(
                select(Invite).where(
                    Invite.target_type == target_type,
                    Invite.target_id == target_id,
                    Invite.revoked_at.is_(None),
                )
            )
        ).all()
        now = utcnow()
        for r in rows:
            r.revoked_at = now
        await self.db.flush()
        return [r.code for r in rows]

    # ------------------------------------------------ settings / regenerate / revoke
    async def _managed(
        self, invite_id: uuid.UUID, user_id: uuid.UUID
    ) -> tuple[Invite, Session | None]:
        inv = await self.db.get(Invite, invite_id)
        if inv is None:
            raise invite_not_found()
        if inv.target_type == "club":
            await self._club_ctx(inv.target_id, user_id)
            return inv, None
        s = await slots.lock_session(self.db, inv.target_id)
        if s is None:
            raise invite_not_found()
        ctx = await self.sessions.context(s, user_id)
        require_own(ctx, s, "session.invite")
        return inv, s

    async def patch(
        self, invite_id: uuid.UUID, user_id: uuid.UUID, body: InvitePatch, actor: AuditActor
    ) -> Invite:
        inv, s = await self._managed(invite_id, user_id)
        if inv.revoked_at is not None:
            raise invite_gone("revoked")  # E6
        ch = body.model_dump(exclude_unset=True)
        now = utcnow()
        before = {
            k: getattr(inv, k)
            for k in (
                "audience",
                "elo_min",
                "elo_max",
                "requires_approval",
                "max_uses",
                "expires_at",
            )
        }
        session_keys = {"audience", "elo_min", "elo_max", "expires_at", "allow_waitlist"}
        club_keys = {"expires_in", "max_uses"}
        if s is not None:
            if club_keys & ch.keys():
                raise validation_error(
                    next(iter(club_keys & ch.keys())), "Không áp dụng cho mã buổi."
                )
            if await self._session_status(s, now) in ("cancelled", "finished", "settled"):
                raise invite_gone("closed")
            lo = ch.get("elo_min", s.elo_min)
            hi = ch.get("elo_max", s.elo_max)
            if lo is not None and hi is not None and lo > hi:
                raise validation_error("elo_min", "elo_min phải nhỏ hơn hoặc bằng elo_max")
            if "expires_at" in ch:
                exp = ch["expires_at"]
                if exp is None or exp > s.start_at:
                    raise validation_error(
                        "expires_at", "Hạn đăng ký phải trước giờ bắt đầu."
                    )  # E2
                s.registration_closes_at = exp
            if ch.get("audience") is not None:
                s.audience = ch["audience"]
            if "elo_min" in ch:
                s.elo_min = lo
            if "elo_max" in ch:
                s.elo_max = hi
            if ch.get("allow_waitlist") is not None:
                s.allow_waitlist = ch["allow_waitlist"]
            if ch.get("requires_approval") is not None:
                s.guests_need_approval = ch["requires_approval"]
            s.version += 1
            # BR-10-09: the session is the source of truth, the code mirrors it.
            inv.audience, inv.elo_min, inv.elo_max = s.audience, s.elo_min, s.elo_max
            inv.requires_approval = s.guests_need_approval
            inv.expires_at = session_invite_expiry(s)
            club_id = s.club_id
        else:
            if session_keys & ch.keys():
                raise validation_error(
                    next(iter(session_keys & ch.keys())), "Không áp dụng cho mã CLB."
                )
            club = await self.perms.club(inv.target_id)
            if "expires_in" in ch and ch["expires_in"] is not None:
                delta = EXPIRES_IN.get(ch["expires_in"])
                inv.expires_at = now + delta if delta else None
            if "max_uses" in ch:
                if ch["max_uses"] is not None and ch["max_uses"] < inv.uses:  # E3
                    raise validation_error("max_uses", "Không thấp hơn số lượt đã dùng.")
                inv.max_uses = ch["max_uses"]
            if ch.get("requires_approval") is not None:
                inv.requires_approval = self._club_approval(club, ch["requires_approval"])
            club_id = club.id
        await self.db.flush()
        after = {k: getattr(inv, k) for k in before}
        if s is not None and "allow_waitlist" in ch:
            after["allow_waitlist"] = s.allow_waitlist
        # TODO(F10 UC-10-03): coalesce changes within 60 s into one audit row.
        await self._audit(club_id, actor, "invite.settings.change", inv, after, before=before)
        return inv

    async def regenerate(
        self, invite_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor
    ) -> Invite:
        """BR-10-06: revoke + new code with the same settings in one transaction."""
        inv, s = await self._managed(invite_id, user_id)
        if inv.revoked_at is not None:
            raise invite_gone("revoked")
        if s is not None and await self._session_status(s, utcnow()) in (
            "cancelled",
            "finished",
            "settled",
        ):
            raise invite_gone("closed")
        inv.revoked_at = utcnow()
        await self.db.flush()
        new = await create_invite(
            self.db,
            target_type=inv.target_type,
            target_id=inv.target_id,
            created_by=user_id,
            expires_at=session_invite_expiry(s) if s is not None else inv.expires_at,
            requires_approval=inv.requires_approval,
            audience=inv.audience,
            occurrence_date=inv.occurrence_date,
            elo_min=inv.elo_min,
            elo_max=inv.elo_max,
            max_uses=inv.max_uses,
        )
        await AuditService(self.db).record(
            await self._club_of(new),
            actor,
            "invite.regenerate",
            "invite",
            new.id,
            {"code": inv.code, "invite_id": inv.id},
            {"code": new.code, "invite_id": new.id},
        )
        publish(self.db, "invite.regenerated", "invite", inv.id, {"new_invite_id": str(new.id)})
        return new

    async def revoke(self, invite_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor) -> None:
        inv, _ = await self._managed(invite_id, user_id)
        if inv.revoked_at is not None:
            return
        inv.revoked_at = utcnow()
        await self.db.flush()
        await self._audit(await self._club_of(inv), actor, "invite.revoke", inv, {"revoked": True})

    async def _audit(
        self,
        club_id: uuid.UUID | None,
        actor: AuditActor,
        action: str,
        inv: Invite,
        after: dict[str, Any],
        *,
        before: dict[str, Any] | None = None,
        target_session: uuid.UUID | None = None,
    ) -> None:
        """BR-10-18."""
        if club_id is None:
            return
        await AuditService(self.db).record(
            club_id,
            actor,
            action,
            "invite",
            inv.id,
            before,
            {"code": inv.code, "target_type": inv.target_type, **after},
        )

    # -------------------------------------------------------------- public lookup
    async def _guard(self, ip: str | None, user_id: uuid.UUID | None, *, count: bool) -> None:
        """BR-10-13: 10/min/IP and 30/h/user; 20 misses in an hour lock lookups for 1 h."""
        if self.redis is None:
            return
        subjects = [f"ip:{ip or '-'}"] + ([f"user:{user_id}"] if user_id else [])
        for sub in subjects:
            ttl = await self.redis.ttl(f"inv:lock:{sub}")
            if ttl and ttl > 0:
                raise AppError(
                    429,
                    "INVITE_LOOKUP_RATE_LIMITED",
                    "Bạn đã nhập sai mã quá nhiều lần. Thử lại sau.",
                    {"retry_after_s": ttl},
                    headers={"Retry-After": str(ttl)},
                )
        if not count:
            return
        limits = [Limit(f"inv:ip:{ip or '-'}", LOOKUP_PER_IP.max, LOOKUP_PER_IP.window_s)]
        if user_id:
            limits.append(
                Limit(f"inv:user:{user_id}", LOOKUP_PER_USER.max, LOOKUP_PER_USER.window_s)
            )
        res = await RateLimiter(self.redis).consume(*limits)
        if not res.allowed:
            raise AppError(
                429,
                "RATE_LIMITED",
                "Bạn thao tác quá nhanh, thử lại sau ít phút.",
                {"retry_after_s": res.retry_after_s},
                headers={"Retry-After": str(res.retry_after_s)},
            )

    async def _miss(self, ip: str | None, user_id: uuid.UUID | None) -> AppError:
        if self.redis is not None:
            rl = RateLimiter(self.redis)
            for sub in [f"ip:{ip or '-'}"] + ([f"user:{user_id}"] if user_id else []):
                lim = Limit(f"inv:miss:{sub}", MISSES_BEFORE_LOCK, LOCK_S)
                await rl.hit(lim)
                if not (await rl.check(lim)).allowed:
                    await self.redis.set(f"inv:lock:{sub}", "1", ex=LOCK_S)
        return invite_not_found()

    async def _by_code(self, raw: str, ip: str | None, user_id: uuid.UUID | None) -> Invite:
        code = normalize_code(raw)  # BR-10-19
        inv = None
        if is_valid_code(code):
            inv = await self.db.scalar(select(Invite).where(Invite.code == code))
        if inv is None:
            raise await self._miss(ip, user_id)
        return inv

    async def _count_scan(self, inv: Invite, ip: str | None, user_id: uuid.UUID | None) -> None:
        """BR-10-15: one scan per (user, else IP) per 10 minutes."""
        if self.redis is None:
            return
        who = (
            f"u:{user_id}"
            if user_id
            else "ip:" + hashlib.sha256((ip or "-").encode()).hexdigest()[:16]
        )
        if await self.redis.set(f"inv:scan:{inv.id}:{who}", "1", nx=True, ex=SCAN_DEDUPE_S):
            n = await self.db.scalar(
                update(Invite)
                .where(Invite.id == inv.id)
                .values(scans=Invite.scans + 1)
                .returning(Invite.scans)
                .execution_options(synchronize_session=False)
            )
            set_committed_value(inv, "scans", n)
            self.db.add(InviteRedemption(invite_id=inv.id, user_id=user_id, result="scanned"))
            await self.db.flush()

    async def preview(self, raw: str, viewer: User | None, ip: str | None) -> InvitePreviewOut:
        """Public, minimal (BR-10-14): no roster, phones or fund balances."""
        uid = viewer.id if viewer else None
        await self._guard(ip, uid, count=True)
        inv = await self._by_code(raw, ip, uid)
        now = utcnow()
        s: Session | None = None
        sstatus = None
        if inv.target_type == "session":
            s = await self.db.get(Session, inv.target_id)
            if s is None:
                raise invite_not_found()
            sstatus = await self._session_status(s, now)
        status, reason = invite_state(inv, now, sstatus)
        if status in ("expired", "revoked"):
            raise invite_gone(reason)
        await self._count_scan(inv, ip, uid)
        club_id = await self._club_of(inv)
        club = await self.db.get(Club, club_id)
        if club is None or club.deleted_at is not None:
            raise invite_not_found()
        inviter = await self._inviter(inv, club_id)
        me: MeInvite | None = None
        if viewer is not None:
            m = await MembershipService(self.db).member(club_id, viewer.id)
            pr = await RatingService(self.db).current_rating(viewer.id)
            me = MeInvite(
                is_member=m is not None and m.status == "active", rating=pr.rating if pr else None
            )
        out = InvitePreviewOut(
            code=inv.code,
            target_type=inv.target_type,
            status=status,
            inviter=inviter,
            me=me,
        )
        if s is not None:
            out.session = await self._session_preview(s, club, sstatus or s.status)
            if viewer is not None and me is not None:
                reg = await self.sessions.my_registration(s.id, viewer.id)
                me.registration = await registration_out(self.db, reg) if reg else None
        else:
            out.club = await self._club_preview(club, inv)
            if viewer is not None and me is not None:
                me.pending_request = (
                    await self.db.scalar(
                        select(ClubJoinRequest.id).where(
                            ClubJoinRequest.club_id == club.id,
                            ClubJoinRequest.user_id == viewer.id,
                            ClubJoinRequest.status == "pending",
                        )
                    )
                    is not None
                )
        return out

    async def _inviter(self, inv: Invite, club_id: uuid.UUID) -> InviterOut | None:
        if inv.created_by is None:
            return None
        p = await self.db.get(PlayerProfile, inv.created_by)
        ctx = await self.perms.context(club_id, inv.created_by)
        return InviterOut(name=(p.full_name or p.display_name) if p else None, role=ctx.role)

    async def _session_preview(self, s: Session, club: Club, status: str) -> SessionPreview:
        built = (await self.sessions.build([s], uuid.UUID(int=0)))[0]
        v = await self.db.get(Venue, s.venue_id) if s.venue_id else None
        court_names = (
            await self.db.scalars(
                select(Court.name)
                .join(SessionCourt, SessionCourt.court_id == Court.id)
                .where(SessionCourt.session_id == s.id)
            )
        ).all()
        nums = sorted(n.replace("Sân", "").strip() for n in court_names)
        venue = None
        if v is not None:
            short = v.name.replace("Sân Cầu Lông ", "Sân ")
            venue = f"{short} · sân {' & '.join(nums)}" if nums else short
        guest_elo = [s.elo_min, s.elo_max] if (s.elo_min or s.elo_max) else None
        return SessionPreview(
            id=s.id,
            title=s.title,
            club=club.name,
            club_monogram=club.monogram,
            club_id=club.id,
            club_listed=club.listed,
            start_at=s.start_at,
            end_at=s.end_at,
            occurrence_date=s.occurrence_date,
            venue=venue,
            venue_id=v.id if v else None,
            district_code=v.district_code if v else None,
            audience=s.audience,
            status=status,
            slots_left=built.slots_left,
            capacity=s.capacity,
            waitlist_available=s.allow_waitlist and built.waitlist_count < s.waitlist_max,
            est_fee=built.est_fee_per_head,
            registration_closes_at=s.registration_closes_at,
            cancel_free_until=built.cancel_free_until,
            guest_elo=guest_elo,
        )

    async def _club_preview(self, club: Club, inv: Invite) -> ClubPreview:
        ids = list(
            (
                await self.db.scalars(
                    select(ClubMember.user_id).where(
                        ClubMember.club_id == club.id, ClubMember.status == "active"
                    )
                )
            ).all()
        )
        ratings = list((await ratings_of(self.db, ids)).values())
        return ClubPreview(
            id=club.id,
            name=club.name,
            monogram=club.monogram,
            color=club.color,
            area_code=club.area_code,
            join_mode=club.join_mode,
            requires_approval=club.join_mode != "open" and inv.requires_approval,
            member_count=len(ids),
            elo_avg=round(sum(ratings) / len(ratings)) if ratings else None,
        )

    # ------------------------------------------------------------------ accept
    async def accept(
        self,
        raw: str,
        user: User,
        body: InviteAcceptIn,
        actor: AuditActor,
        ip: str | None,
    ) -> InviteAcceptOut:
        """BR-10-08 / BR-10-12. A rejected redemption is still recorded (BR-10-15): the work
        is rolled back, the ``invite_redemptions`` row committed on its own, then the error is
        re-raised."""
        await self._guard(ip, user.id, count=False)
        inv = await self._by_code(raw, ip, user.id)
        invite_id, user_id = inv.id, user.id
        try:
            return await self._accept(inv, user_id, body, actor)
        except AppError as e:
            result = e.details.pop("_result", None) or _REJECTED.get(e.code)
            if result is None:
                raise
            await self.db.rollback()
            self.db.add(InviteRedemption(invite_id=invite_id, user_id=user_id, result=result))
            await self.db.commit()
            raise

    async def _accept(
        self, inv: Invite, user_id: uuid.UUID, body: InviteAcceptIn, actor: AuditActor
    ) -> InviteAcceptOut:
        now = utcnow()
        if inv.target_type == "session":
            s = await slots.lock_session(self.db, inv.target_id)
            if s is None:
                raise invite_not_found()
            if (
                body.occurrence_date is not None
                and s.series_id is not None
                and body.occurrence_date != s.occurrence_date
            ):  # BR-10-16 / UC-05-05 A3: another day of the same series
                sib_id = await self.db.scalar(
                    select(Session.id).where(
                        Session.series_id == s.series_id,
                        Session.occurrence_date == body.occurrence_date,
                    )
                )
                if sib_id is None:
                    raise AppError(404, "SESSION_NOT_FOUND", "Không có buổi vào ngày này.")
                s = await slots.lock_session(self.db, sib_id)
                assert s is not None
            sstatus = await self._session_status(s, now)
            club: Club | None = None
        else:
            s, sstatus = None, None
            club = await self.perms.club(inv.target_id, lock=True)
        # Re-read the code under the target's lock: ``uses`` / ``revoked_at`` are current.
        await self.db.refresh(inv, with_for_update=True)
        status, reason = invite_state(inv, now, sstatus)
        if status in ("expired", "revoked"):
            err = invite_gone(reason)
            err.details["_result"] = "revoked" if reason == "revoked" else "expired"
            raise err
        if status == "exhausted":
            raise AppError(409, "INVITE_MAX_USES", "Mã đã hết lượt sử dụng.")
        if s is not None:
            res = await RegistrationService(self.db).register(
                s.id, user_id, actor, invite=inv, order="invite"
            )
            reg = res.registration
            if not res.created:
                return InviteAcceptOut(
                    result="already_registered",
                    target_type="session",
                    session_id=s.id,
                    registration=await registration_out(self.db, reg),
                )
            result = _SUCCESS[reg.status]
            await self._used(inv, user_id, result)
            publish(
                self.db,
                "invite.redeemed",
                "invite",
                inv.id,
                {"user_id": str(user_id), "result": result, "slot_no": reg.slot_no},
            )
            return InviteAcceptOut(
                result=result,
                target_type="session",
                session_id=s.id,
                registration=await registration_out(self.db, reg),
            )
        assert club is not None
        ms = MembershipService(self.db)
        ms.ensure_can_join(club, await ms.member(club.id, user_id))
        if club.join_mode == "open" or not inv.requires_approval:
            m = await ms.add_member(club, user_id, actor, via="invite")
            await self._used(inv, user_id, "joined")
            return InviteAcceptOut(
                result="joined", target_type="club", club_id=club.id, member_id=m.id
            )
        req = await ms.request_join(
            club, user_id, message=body.message, answers=body.answers, invite_id=inv.id
        )
        await self._used(inv, user_id, "requested")
        return InviteAcceptOut(
            result="requested", target_type="club", club_id=club.id, join_request_id=req.id
        )

    async def _used(self, inv: Invite, user_id: uuid.UUID, result: str) -> None:
        """BR-10-15: ``uses`` only for registered / waitlisted / requested / joined."""
        n = await self.db.scalar(
            update(Invite)
            .where(Invite.id == inv.id)
            .values(uses=Invite.uses + 1)
            .returning(Invite.uses)
            .execution_options(synchronize_session=False)
        )
        set_committed_value(inv, "uses", n)
        self.db.add(InviteRedemption(invite_id=inv.id, user_id=user_id, result=result))
        await self.db.flush()
