"""MembershipService core (F03): joining, roles bootstrap, primary club, join requests.
Used by the clubs API and by invite redemption (F10)."""

import re
import unicodedata
import uuid
from datetime import timedelta

from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.permissions import DEFAULT_SCOPE
from app.models import Club, ClubJoinRequest, ClubMember, ClubMemberRole
from app.services.rbac.audit import AuditActor, AuditService

JOIN_REQUEST_TTL = timedelta(days=14)  # BR-03-09
REJECT_COOLDOWN = timedelta(days=7)  # BR-03-10
FREE_PLAN_MEMBER_LIMIT = 20  # BR-03-15 (P0: warn only)


def slugify(name: str) -> str:
    """BR-03-04: strip accents, lower-case, dash-joined."""
    s = unicodedata.normalize("NFD", name.replace("đ", "d").replace("Đ", "D"))
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn").lower()
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-") or "clb"


class MembershipService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def member(
        self, club_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> ClubMember | None:
        q = select(ClubMember).where(ClubMember.club_id == club_id, ClubMember.user_id == user_id)
        if lock:
            q = q.with_for_update()
        return await self.db.scalar(q)

    async def is_active_member(self, club_id: uuid.UUID, user_id: uuid.UUID) -> bool:
        m = await self.member(club_id, user_id)
        return m is not None and m.status == "active"

    async def active_count(self, club_id: uuid.UUID) -> int:
        n = await self.db.scalar(
            select(func.count())
            .select_from(ClubMember)
            .where(ClubMember.club_id == club_id, ClubMember.status == "active")
        )
        return int(n or 0)

    def ensure_can_join(self, club: Club, existing: ClubMember | None) -> None:
        if existing is not None and existing.status == "banned":
            raise AppError(403, "MEMBER_BANNED", "Bạn không thể tham gia CLB này.")  # BR-03-20
        if existing is not None and existing.status == "active":
            raise AppError(409, "ALREADY_MEMBER", "Bạn đã là thành viên CLB này.")

    async def add_member(
        self,
        club: Club,
        user_id: uuid.UUID,
        actor: AuditActor,
        *,
        role: str = "member",
        via: str = "direct",
        audit_action: str = "member.join",
    ) -> ClubMember:
        """Creates (or re-activates) the membership with exactly one active role (BR-04-02) and
        makes it the primary club if the user has none (BR-03-02)."""
        existing = await self.member(club.id, user_id, lock=True)
        self.ensure_can_join(club, existing)
        has_primary = await self.db.scalar(
            select(ClubMember.id).where(
                ClubMember.user_id == user_id,
                ClubMember.is_primary.is_(True),
                ClubMember.status == "active",
            )
        )
        now = utcnow()
        if existing is None:
            m = ClubMember(
                club_id=club.id,
                user_id=user_id,
                status="active",
                joined_at=now,
                is_primary=has_primary is None,
            )
            self.db.add(m)
        else:
            m = existing
            m.status, m.joined_at, m.left_at, m.standing = "active", now, None, "good"
            m.is_primary = has_primary is None
        await self.db.flush()
        self.db.add(
            ClubMemberRole(
                club_id=club.id,
                club_member_id=m.id,
                role=role,
                scope=dict(DEFAULT_SCOPE.get(role, {})),
                granted_by=actor.user_id,
            )
        )
        await self.db.flush()
        await AuditService(self.db).record(
            club.id,
            actor,
            audit_action,
            "club_member",
            m.id,
            None,
            {"user_id": user_id, "role": role, "via": via},
        )
        publish(
            self.db, "club.member_joined", "club", club.id, {"user_id": str(user_id), "via": via}
        )
        return m

    async def end_membership(self, m: ClubMember, status: str) -> None:
        """leave / remove / ban: revoke the active role, move the primary flag (BR-03-02)."""
        now = utcnow()
        await self.db.execute(
            update(ClubMemberRole)
            .where(ClubMemberRole.club_member_id == m.id, ClubMemberRole.revoked_at.is_(None))
            .values(revoked_at=now)
            .execution_options(
                synchronize_session=False,
                perm_invalidate=(("cu", m.club_id, m.user_id),),  # app/core/permission_cache
            )
        )
        was_primary = m.is_primary
        m.status, m.left_at, m.is_primary = status, now, False
        await self.db.flush()
        # F03 UC-03-09: upcoming registrations in this club go away with the membership.
        from app.services.sessions.registrations import RegistrationService

        await RegistrationService(self.db).cancel_future_in_club(
            m.club_id, m.user_id, f"member_{status}"
        )
        if was_primary:
            nxt = await self.db.scalar(
                select(ClubMember)
                .where(ClubMember.user_id == m.user_id, ClubMember.status == "active")
                .order_by(ClubMember.joined_at.desc())
                .limit(1)
            )
            if nxt is not None:
                nxt.is_primary = True
                await self.db.flush()

    async def request_join(
        self,
        club: Club,
        user_id: uuid.UUID,
        *,
        message: str | None = None,
        answers: list[str] | None = None,
        invite_id: uuid.UUID | None = None,
    ) -> ClubJoinRequest:
        existing = await self.member(club.id, user_id)
        self.ensure_can_join(club, existing)
        pending = await self.db.scalar(
            select(ClubJoinRequest).where(
                ClubJoinRequest.club_id == club.id,
                ClubJoinRequest.user_id == user_id,
                ClubJoinRequest.status == "pending",
            )
        )
        if pending is not None:
            if pending.expires_at > utcnow():
                raise AppError(
                    409,
                    "JOIN_REQUEST_EXISTS",
                    "Bạn đã gửi yêu cầu, đang chờ duyệt.",
                    {"request_id": str(pending.id)},
                )
            pending.status = "expired"
            await self.db.flush()
        last_rejected = await self.db.scalar(
            select(ClubJoinRequest.decided_at)
            .where(
                ClubJoinRequest.club_id == club.id,
                ClubJoinRequest.user_id == user_id,
                ClubJoinRequest.status == "rejected",
            )
            .order_by(ClubJoinRequest.decided_at.desc())
            .limit(1)
        )
        if last_rejected is not None and utcnow() - last_rejected < REJECT_COOLDOWN:
            retry = last_rejected + REJECT_COOLDOWN
            raise AppError(
                409,
                "JOIN_REQUEST_COOLDOWN",
                "Bạn có thể gửi lại yêu cầu sau 7 ngày kể từ lần bị từ chối.",
                {"retry_at": retry.isoformat()},
            )
        req = ClubJoinRequest(
            club_id=club.id,
            user_id=user_id,
            invite_id=invite_id,
            message=message,
            answers=answers or [],
            status="pending",
            expires_at=utcnow() + JOIN_REQUEST_TTL,
        )
        self.db.add(req)
        await self.db.flush()
        publish(
            self.db,
            "club.join_requested",
            "club",
            club.id,
            {"request_id": str(req.id), "user_id": str(user_id)},
        )
        return req

    async def admin_roles_of(self, user_id: uuid.UUID) -> list[tuple[Club, str]]:
        """Clubs where the user holds chairman/treasurer/pro_committee (deletion blocker,
        BR-02-23)."""
        rows = await self.db.execute(
            select(Club, ClubMemberRole.role)
            .join(ClubMember, ClubMember.club_id == Club.id)
            .join(ClubMemberRole, ClubMemberRole.club_member_id == ClubMember.id)
            .where(
                ClubMember.user_id == user_id,
                ClubMember.status == "active",
                ClubMemberRole.revoked_at.is_(None),
                ClubMemberRole.role.in_(["chairman", "treasurer", "pro_committee"]),
                Club.deleted_at.is_(None),
            )
        )
        return [(c, r) for c, r in rows.all()]
