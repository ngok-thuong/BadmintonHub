"""MemberDirectoryService (F03 UC-03-08, 09): directory, stats, leave, remove / ban."""

import uuid
from datetime import datetime

from sqlalchemy import and_, case, func, literal, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.core.permissions import ROLE_LABELS
from app.models import (
    ClubJoinRequest,
    ClubMember,
    ClubMemberRole,
    PlayerProfile,
    PlayerRating,
    User,
    UserSettings,
)
from app.schemas.club import MemberOut, MemberStatsOut, RemoveMemberIn
from app.services.clubs.membership import MembershipService
from app.services.clubs.queries import ClubQueries, member_limit
from app.services.rating.service import RatingService, tier_for
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService
from app.services.rbac.step_up import StepUpService

ROLE_RANK = {"chairman": 0, "treasurer": 1, "pro_committee": 2, "member": 3}


def _like(q: str) -> str:
    esc = q.strip().lower().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    return f"%{esc}%"


class MemberDirectoryService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.membership = MembershipService(db)
        self.q = ClubQueries(db)

    async def list(
        self,
        club_id: uuid.UUID,
        user_id: uuid.UUID,
        filter_: str,
        q: str | None,
        page: PageParams,
    ) -> Page[MemberOut]:
        """UC-03-08: sorted by role then Elo desc; cursor pagination; phone only when the
        member allows it (BR-03-14). Debt amounts arrive with F08 (not exposed yet)."""
        ctx = (await self.perms.context(club_id, user_id)).require("members.view")
        if filter_ == "debt":
            ctx.require("members.view_debt")
        if filter_ == "pending":
            ctx.require("members.approve")
            return await self._pending(club_id, user_id, q, page)
        season = await RatingService(self.db).current_season()
        rank = case(
            *((ClubMemberRole.role == r, n) for r, n in ROLE_RANK.items() if n < 3), else_=3
        )
        rating_key = func.coalesce(PlayerRating.rating, literal(0))
        stmt = (
            select(
                ClubMember,
                ClubMemberRole.role,
                ClubMemberRole.scope,
                PlayerProfile.display_name,
                PlayerProfile.full_name,
                PlayerProfile.avatar_key,
                PlayerRating.rating,
                User.phone_e164,
                UserSettings.phone_visible_to_club,
                rank.label("rank"),
                rating_key.label("rk"),
            )
            .join(
                ClubMemberRole,
                (ClubMemberRole.club_member_id == ClubMember.id)
                & ClubMemberRole.revoked_at.is_(None),
            )
            .join(User, User.id == ClubMember.user_id)
            .outerjoin(PlayerProfile, PlayerProfile.user_id == ClubMember.user_id)
            .outerjoin(UserSettings, UserSettings.user_id == ClubMember.user_id)
            .outerjoin(
                PlayerRating,
                (PlayerRating.user_id == ClubMember.user_id)
                & (PlayerRating.season_id == season.id),
            )
            .where(ClubMember.club_id == club_id, ClubMember.status == "active")
        )
        if filter_ == "admins":
            stmt = stmt.where(ClubMemberRole.role != "member")
        elif filter_ == "debt":
            stmt = stmt.where(ClubMember.standing == "restricted")
        if q and q.strip():
            stmt = stmt.where(self._name_match(q))
        if page.cursor:
            key, cid = decode_cursor(page.cursor)
            try:
                r_, k_ = (int(x) for x in key.split(":"))
                last_id = uuid.UUID(cid)
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            stmt = stmt.where(
                or_(
                    rank > r_,
                    and_(rank == r_, rating_key < k_),
                    and_(rank == r_, rating_key == k_, ClubMember.id > last_id),
                )
            )
        stmt = stmt.order_by(rank, rating_key.desc(), ClubMember.id).limit(page.limit + 1)
        rows = (await self.db.execute(stmt)).all()
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        items = [
            MemberOut(
                member_id=m.id,
                user_id=m.user_id,
                display_name=dn,
                full_name=fn,
                avatar_key=av,
                rating=rating,
                tier_name=tier_for(rating).name if rating is not None else None,
                role=role,
                role_label=ROLE_LABELS[role],
                scope=dict(scope or {}) if role == "treasurer" or ctx.is_admin else {},
                restricted=m.standing == "restricted",
                phone_e164=phone if (visible or m.user_id == user_id) else None,
                joined_at=m.joined_at,
                is_me=m.user_id == user_id,
            )
            for m, role, scope, dn, fn, av, rating, phone, visible, _, _ in rows
        ]
        nxt = None
        if more and rows:
            last = rows[-1]
            nxt = encode_cursor(f"{last.rank}:{last.rk}", last[0].id)
        return Page[MemberOut](items=items, next_cursor=nxt)

    def _name_match(self, q: str):  # type: ignore[no-untyped-def]
        hay = func.f_unaccent(
            func.lower(
                func.coalesce(PlayerProfile.display_name, "")
                + " "
                + func.coalesce(PlayerProfile.full_name, "")
            )
        )
        return hay.ilike(func.f_unaccent(_like(q)), escape="\\")

    async def _pending(
        self, club_id: uuid.UUID, user_id: uuid.UUID, q: str | None, page: PageParams
    ) -> Page[MemberOut]:
        stmt = (
            select(ClubJoinRequest)
            .outerjoin(PlayerProfile, PlayerProfile.user_id == ClubJoinRequest.user_id)
            .where(
                ClubJoinRequest.club_id == club_id,
                ClubJoinRequest.status == "pending",
                ClubJoinRequest.expires_at > utcnow(),
            )
        )
        if q and q.strip():
            stmt = stmt.where(self._name_match(q))
        if page.cursor:
            key, cid = decode_cursor(page.cursor)
            try:
                ts, last_id = datetime.fromisoformat(key), uuid.UUID(cid)
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            stmt = stmt.where(
                or_(
                    ClubJoinRequest.created_at < ts,
                    and_(ClubJoinRequest.created_at == ts, ClubJoinRequest.id < last_id),
                )
            )
        stmt = stmt.order_by(ClubJoinRequest.created_at.desc(), ClubJoinRequest.id.desc())
        rows = list((await self.db.scalars(stmt.limit(page.limit + 1))).all())
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        people = await self.q.people(r.user_id for r in rows)
        items = []
        for r in rows:
            p = people.get(r.user_id)
            items.append(
                MemberOut(
                    member_id=None,
                    join_request_id=r.id,
                    user_id=r.user_id,
                    display_name=p.display_name if p else None,
                    full_name=p.full_name if p else None,
                    avatar_key=p.avatar_key if p else None,
                    rating=p.rating if p else None,
                    tier_name=tier_for(p.rating).name if p and p.rating is not None else None,
                    role=None,
                    role_label=None,
                    joined_at=None,
                    is_me=r.user_id == user_id,
                )
            )
        nxt = None
        if more and rows:
            nxt = encode_cursor(rows[-1].created_at.isoformat(), rows[-1].id)
        return Page[MemberOut](items=items, next_cursor=nxt)

    async def stats(self, club_id: uuid.UUID, user_id: uuid.UUID) -> MemberStatsOut:
        ctx = (await self.perms.context(club_id, user_id)).require("members.view")
        rows = (
            await self.db.execute(
                select(ClubMemberRole.role, func.count())
                .join(ClubMember, ClubMember.id == ClubMemberRole.club_member_id)
                .where(
                    ClubMember.club_id == club_id,
                    ClubMember.status == "active",
                    ClubMemberRole.revoked_at.is_(None),
                )
                .group_by(ClubMemberRole.role)
            )
        ).all()
        by_role = {r: 0 for r in ROLE_RANK}
        by_role.update({r: int(n) for r, n in rows})
        restricted = await self.db.scalar(
            select(func.count())
            .select_from(ClubMember)
            .where(
                ClubMember.club_id == club_id,
                ClubMember.status == "active",
                ClubMember.standing == "restricted",
            )
        )
        total = sum(by_role.values())
        pending = None
        if ctx.can("members.approve"):
            pending = (await self.q.pending_request_counts([club_id]))[club_id]
        return MemberStatsOut(
            total=total,
            by_role=by_role,
            restricted=int(restricted or 0),
            pending_join_requests=pending,
            member_limit=member_limit(ctx.club, total),
        )

    async def leave(self, club_id: uuid.UUID, user_id: uuid.UUID, actor: AuditActor) -> None:
        """UC-03-09 / BR-03-18, BR-03-19: chairman must transfer first; history is kept."""
        club = await self.perms.club(club_id)
        m = await self.membership.member(club.id, user_id, lock=True)
        if m is None or m.status != "active":
            raise AppError(403, "NOT_A_MEMBER", "Bạn chưa là thành viên CLB này.")
        role = await self.perms.active_role(m.id)
        role_name = role.role if role else "member"
        if role_name == "chairman":
            raise AppError(
                409,
                "CHAIRMAN_MUST_TRANSFER",
                "Chuyển giao Chủ nhiệm trước khi rời CLB.",
            )
        await self.membership.end_membership(m, "left")
        await AuditService(self.db).record(
            club.id,
            actor,
            "member.leave",
            "club_member",
            m.id,
            {"status": "active", "role": role_name},
            {"status": "left"},
        )
        # F05 subscribes to cancel this member's future registrations (free, 4-hour rule).
        publish(
            self.db,
            "club.member_left",
            "club",
            club.id,
            {"user_id": str(user_id), "member_id": str(m.id), "reason": "left"},
        )

    async def remove(
        self,
        club_id: uuid.UUID,
        member_id: uuid.UUID,
        user: User,
        data: RemoveMemberIn,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> None:
        """UC-03-09: members.remove + step-up L1; the chairman can never be removed."""
        ctx = (await self.perms.context(club_id, user.id)).require("members.remove")
        target = await self.db.scalar(
            select(ClubMember)
            .where(ClubMember.id == member_id, ClubMember.club_id == ctx.club.id)
            .with_for_update()
        )
        if target is None or target.status != "active":
            raise AppError(404, "MEMBER_NOT_FOUND", "Không tìm thấy thành viên.")
        role = await self.perms.active_role(target.id)
        role_name = role.role if role else "member"
        if role_name == "chairman":
            raise AppError(409, "CANNOT_REMOVE_CHAIRMAN", "Không thể mời Chủ nhiệm ra khỏi CLB.")
        ch = await step_up.consume(user, "members.remove", step_up_token, data.model_dump())
        status = "banned" if data.ban else "removed"
        await self.membership.end_membership(target, status)
        actor.auth_method, actor.step_up_id = "otp", ch.id
        await AuditService(self.db).record(
            club_id,
            actor,
            "member.ban" if data.ban else "member.remove",
            "club_member",
            target.id,
            {"status": "active", "role": role_name},
            {"status": status, "reason": data.reason, "user_id": target.user_id},
        )
        publish(
            self.db,
            "club.member_removed",
            "club",
            club_id,
            {"user_id": str(target.user_id), "member_id": str(target.id), "status": status},
        )
