"""JoinService (F03 UC-03-04, 05, 06): join requests and direct invitations (BR-03-09…12)."""

import uuid
from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import Club, ClubInvitation, ClubJoinRequest, ClubMember, User
from app.schemas.club import (
    InvitationAcceptOut,
    InvitationIn,
    InvitationOut,
    JoinRequestDecisionOut,
    JoinRequestIn,
    JoinRequestOut,
    JoinResultOut,
    RejectIn,
)
from app.services.clubs.membership import FREE_PLAN_MEMBER_LIMIT, MembershipService
from app.services.clubs.queries import ClubQueries
from app.services.clubs.service import invitation_out, join_request_out
from app.services.profile.service import ProfileService
from app.services.rating.service import RatingService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService, club_not_found

INVITATION_TTL = timedelta(days=14)  # BR-03-12


def _not_pending(r: ClubJoinRequest) -> AppError:
    return AppError(
        409,
        "JOIN_REQUEST_NOT_PENDING",
        "Yêu cầu này đã được xử lý.",
        {
            "status": r.status,
            "decided_by": str(r.decided_by) if r.decided_by else None,
            "decided_at": r.decided_at.isoformat() if r.decided_at else None,
        },
    )


def _over_limit(club: Club, count: int) -> bool:
    """BR-03-15, P0: warn only (never block)."""
    return club.plan == "free" and count > FREE_PLAN_MEMBER_LIMIT


class JoinService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.membership = MembershipService(db)
        self.q = ClubQueries(db)

    # -------------------------------------------------------- join requests
    async def request(
        self, club_id: uuid.UUID, user_id: uuid.UUID, data: JoinRequestIn, actor: AuditActor
    ) -> JoinResultOut:
        """UC-03-04: open club + Elo in range → join now (A1); otherwise a pending request."""
        club = await self.perms.club(club_id)
        existing = await self.membership.member(club.id, user_id)
        self.membership.ensure_can_join(club, existing)
        if club.join_mode == "invite_only":
            raise AppError(
                403,
                "CLUB_INVITE_ONLY",
                "CLB chỉ nhận thành viên qua lời mời. Hãy xin mã hoặc QR từ Chủ nhiệm.",
            )
        if not club.listed:
            raise club_not_found()  # unlisted clubs are reached through an invite code (F10)
        count = await self.membership.active_count(club.id)
        out_of_range = False
        if club.join_mode == "open":
            out_of_range = not await self._elo_in_range(club, user_id)
            if not out_of_range:
                m = await self.membership.add_member(
                    club, user_id, actor, via="direct", audit_action="member.join"
                )
                return JoinResultOut(
                    result="joined",
                    member_id=m.id,
                    member_limit_warning=_over_limit(club, count + 1),
                )
        req = await self.membership.request_join(
            club, user_id, message=data.message, answers=list(data.answers)
        )
        return JoinResultOut(
            result="requested",
            request=join_request_out(req),
            elo_out_of_range=out_of_range,
            member_limit_warning=_over_limit(club, count + 1),
        )

    async def _elo_in_range(self, club: Club, user_id: uuid.UUID) -> bool:
        if club.elo_min is None and club.elo_max is None:
            return True
        pr = await RatingService(self.db).current_rating(user_id)
        if pr is None:
            return False
        lo_ok = club.elo_min is None or pr.rating >= club.elo_min
        hi_ok = club.elo_max is None or pr.rating <= club.elo_max
        return lo_ok and hi_ok

    async def list_requests(
        self, club_id: uuid.UUID, user_id: uuid.UUID, status: str
    ) -> list[JoinRequestOut]:
        (await self.perms.context(club_id, user_id)).require("members.approve")
        q = select(ClubJoinRequest).where(
            ClubJoinRequest.club_id == club_id, ClubJoinRequest.status == status
        )
        if status == "pending":
            q = q.where(ClubJoinRequest.expires_at > utcnow())
        rows = list(
            (await self.db.scalars(q.order_by(ClubJoinRequest.created_at.desc()).limit(200))).all()
        )
        people = await self.q.people(r.user_id for r in rows)
        out = []
        for r in rows:
            p = people.get(r.user_id)
            out.append(
                join_request_out(
                    r,
                    applicant=p.brief() if p else None,
                    phone_verified=p.phone_verified if p else None,
                )
            )
        return out

    async def _locked_request(self, club_id: uuid.UUID, rid: uuid.UUID) -> ClubJoinRequest:
        req = await self.db.scalar(
            select(ClubJoinRequest)
            .where(ClubJoinRequest.id == rid, ClubJoinRequest.club_id == club_id)
            .with_for_update()
        )
        if req is None:
            raise AppError(404, "JOIN_REQUEST_NOT_FOUND", "Không tìm thấy yêu cầu tham gia.")
        if req.status != "pending":
            raise _not_pending(req)
        if req.expires_at <= utcnow():
            req.status = "expired"
            await self.db.flush()
            raise AppError(410, "JOIN_REQUEST_EXPIRED", "Yêu cầu đã hết hạn.", persist=True)
        return req

    async def approve(
        self, club_id: uuid.UUID, rid: uuid.UUID, user_id: uuid.UUID, actor: AuditActor
    ) -> JoinRequestDecisionOut:
        """UC-03-05 / BR-03-11: row lock — the second approver gets JOIN_REQUEST_NOT_PENDING."""
        ctx = (await self.perms.context(club_id, user_id)).require("members.approve")
        req = await self._locked_request(club_id, rid)
        m = await self.membership.add_member(
            ctx.club, req.user_id, actor, via="request", audit_action="member.request.approve"
        )
        req.status, req.decided_by, req.decided_at = "approved", user_id, utcnow()
        await self.db.flush()
        publish(
            self.db,
            "club.join_request_decided",
            "club",
            club_id,
            {"request_id": str(req.id), "user_id": str(req.user_id), "status": "approved"},
        )
        count = await self.membership.active_count(club_id)
        return JoinRequestDecisionOut(
            request=join_request_out(req),
            member_id=m.id,
            member_count=count,
            member_limit_warning=_over_limit(ctx.club, count),
        )

    async def reject(
        self,
        club_id: uuid.UUID,
        rid: uuid.UUID,
        user_id: uuid.UUID,
        data: RejectIn,
        actor: AuditActor,
    ) -> JoinRequestDecisionOut:
        ctx = (await self.perms.context(club_id, user_id)).require("members.approve")
        req = await self._locked_request(club_id, rid)
        req.status, req.decided_by, req.decided_at = "rejected", user_id, utcnow()
        req.reject_reason, req.share_reason = data.reason, data.share_reason
        await self.db.flush()
        await AuditService(self.db).record(
            club_id,
            actor,
            "member.request.reject",
            "club_join_request",
            req.id,
            {"status": "pending"},
            {
                "status": "rejected",
                "user_id": req.user_id,
                "reason": data.reason,
                "share_reason": data.share_reason,
            },
        )
        publish(
            self.db,
            "club.join_request_decided",
            "club",
            club_id,
            {
                "request_id": str(req.id),
                "user_id": str(req.user_id),
                "status": "rejected",
                "reason": data.reason if data.share_reason else None,
            },
        )
        count = await self.membership.active_count(club_id)
        return JoinRequestDecisionOut(
            request=join_request_out(req),
            member_count=count,
            member_limit_warning=_over_limit(ctx.club, count),
        )

    async def withdraw(self, rid: uuid.UUID, user_id: uuid.UUID) -> JoinRequestOut:
        """UC-03-06: only the applicant; approvers are not notified."""
        req = await self.db.scalar(
            select(ClubJoinRequest)
            .where(ClubJoinRequest.id == rid, ClubJoinRequest.user_id == user_id)
            .with_for_update()
        )
        if req is None:
            raise AppError(404, "JOIN_REQUEST_NOT_FOUND", "Không tìm thấy yêu cầu tham gia.")
        if req.status != "pending":
            raise _not_pending(req)
        req.status, req.decided_at = "withdrawn", utcnow()
        await self.db.flush()
        return join_request_out(req)

    # ---------------------------------------------------- direct invitations
    async def _policy_allows(self, inviter_id: uuid.UUID, invitee_id: uuid.UUID) -> bool:
        policy = (await ProfileService(self.db).settings(invitee_id)).invite_policy
        if policy == "anyone":
            return True
        if policy == "nobody":
            return False
        # club_members: only people who already share an active club with the invitee
        mine = select(ClubMember.club_id).where(
            ClubMember.user_id == inviter_id, ClubMember.status == "active"
        )
        hit = await self.db.scalar(
            select(ClubMember.id)
            .where(
                ClubMember.user_id == invitee_id,
                ClubMember.status == "active",
                ClubMember.club_id.in_(mine),
            )
            .limit(1)
        )
        return hit is not None

    async def invite(
        self, club_id: uuid.UUID, user_id: uuid.UUID, data: InvitationIn, actor: AuditActor
    ) -> InvitationOut:
        """BR-03-12: members.invite; respects the invitee's ``invite_policy``; valid 14 days."""
        ctx = (await self.perms.context(club_id, user_id)).require("members.invite")
        invitee = await self.db.get(User, data.invitee_id)
        if invitee is None or invitee.status != "active" or invitee.deleted_at is not None:
            raise AppError(404, "USER_NOT_FOUND", "Không tìm thấy người chơi.")
        self.membership.ensure_can_join(
            ctx.club, await self.membership.member(club_id, data.invitee_id)
        )
        if not await self._policy_allows(user_id, data.invitee_id):
            raise AppError(
                403,
                "INVITE_POLICY_BLOCKED",
                "Người chơi này không nhận lời mời vào CLB.",
            )
        pending = await self.db.scalar(
            select(ClubInvitation)
            .where(
                ClubInvitation.club_id == club_id,
                ClubInvitation.invitee_id == data.invitee_id,
                ClubInvitation.status == "pending",
            )
            .with_for_update()
        )
        if pending is not None:
            if pending.expires_at > utcnow():
                raise AppError(
                    409,
                    "CLUB_INVITATION_EXISTS",
                    "Người này đã có lời mời đang chờ.",
                    {"invitation_id": str(pending.id)},
                )
            pending.status = "expired"
            await self.db.flush()
        inv = ClubInvitation(
            club_id=club_id,
            invitee_id=data.invitee_id,
            invited_by=user_id,
            status="pending",
            message=data.message,
            expires_at=utcnow() + INVITATION_TTL,
        )
        self.db.add(inv)
        await self.db.flush()
        await AuditService(self.db).record(
            club_id,
            actor,
            "member.invitation.send",
            "club_invitation",
            inv.id,
            None,
            {"invitee_id": data.invitee_id},
        )
        publish(
            self.db,
            "club.invitation_sent",
            "club",
            club_id,
            {"invitation_id": str(inv.id), "invitee_id": str(data.invitee_id)},
        )
        return invitation_out(inv)

    async def _locked_invitation(self, iid: uuid.UUID, user_id: uuid.UUID) -> ClubInvitation:
        inv = await self.db.scalar(
            select(ClubInvitation)
            .where(ClubInvitation.id == iid, ClubInvitation.invitee_id == user_id)
            .with_for_update()
        )
        if inv is None:
            raise AppError(404, "CLUB_INVITATION_NOT_FOUND", "Không tìm thấy lời mời.")
        if inv.status != "pending":
            raise AppError(
                409,
                "CLUB_INVITATION_NOT_PENDING",
                "Lời mời này đã được xử lý.",
                {"status": inv.status},
            )
        if inv.expires_at <= utcnow():
            inv.status = "expired"
            await self.db.flush()
            raise AppError(410, "CLUB_INVITATION_EXPIRED", "Lời mời đã hết hạn.", persist=True)
        return inv

    async def accept(
        self, iid: uuid.UUID, user_id: uuid.UUID, actor: AuditActor
    ) -> InvitationAcceptOut:
        """UC-03-06: joins without approval; a pending request to the same club is withdrawn."""
        inv = await self._locked_invitation(iid, user_id)
        club = await self.perms.club(inv.club_id)
        req = await self.db.scalar(
            select(ClubJoinRequest)
            .where(
                ClubJoinRequest.club_id == club.id,
                ClubJoinRequest.user_id == user_id,
                ClubJoinRequest.status == "pending",
            )
            .with_for_update()
        )
        if req is not None:
            req.status, req.decided_at = "withdrawn", utcnow()
            await self.db.flush()
        m = await self.membership.add_member(
            club, user_id, actor, via="invitation", audit_action="member.invitation.accept"
        )
        inv.status = "accepted"
        await self.db.flush()
        publish(
            self.db,
            "club.invitation_accepted",
            "club",
            club.id,
            {"invitation_id": str(inv.id), "invited_by": str(inv.invited_by)},
        )
        count = await self.membership.active_count(club.id)
        return InvitationAcceptOut(
            invitation=invitation_out(inv),
            member_id=m.id,
            member_limit_warning=_over_limit(club, count),
        )

    async def decline(self, iid: uuid.UUID, user_id: uuid.UUID) -> InvitationOut:
        """UC-03-06 A1: the inviter is not notified."""
        inv = await self._locked_invitation(iid, user_id)
        inv.status = "declined"
        await self.db.flush()
        return invitation_out(inv)
