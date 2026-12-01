"""ClubService (F03 UC-03-01, 02, 04 public page, 07, 10, 11): club lifecycle and "my clubs"."""

import re
import unicodedata
import uuid
from datetime import date, datetime, time, timedelta
from typing import Any

from sqlalchemy import delete, func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.core.permissions import ROLE_LABELS, role_permissions
from app.models import (
    Club,
    ClubFinancePolicy,
    ClubInvitation,
    ClubJoinRequest,
    ClubMember,
    ClubMemberRole,
    ClubSchedule,
    Venue,
)
from app.models.enums import ADMIN_ROLES
from app.schemas.club import (
    ClubCreate,
    ClubCreatedOut,
    ClubOut,
    ClubPatch,
    ClubPublicOut,
    InvitationItem,
    InvitationOut,
    InviteBrief,
    JoinRequestOut,
    MyClubOut,
    MyClubRequestsOut,
    MyClubsOut,
    PendingRequestItem,
    ScheduleIn,
)
from app.services.clubs.membership import MembershipService, slugify
from app.services.clubs.queries import ClubQueries, check_version, member_limit
from app.services.fund.bootstrap import create_fund
from app.services.invites.codes import create_invite
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService, club_not_found

MAX_CHAIRED_CLUBS = 5  # BR-03-17 (Q-03-02)
CLUB_INVITE_TTL = timedelta(days=7)  # BR-03-05
DEFAULT_SESSION_LENGTH = timedelta(hours=2)
_PATCH_NOT_NULL = ("name", "monogram", "join_mode", "listed", "join_questions")


def schedule_required() -> AppError:
    return AppError(
        422,
        "SCHEDULE_REQUIRED",
        "Chọn ít nhất 1 ngày chơi cố định.",
        {"field": "schedules"},
    )


def suggest_monogram(name: str) -> str:
    """ "CLB Smashers Q7" → "SQ7": initials of the words (accents stripped, "CLB" skipped);
    words that contain digits keep their digits."""
    plain = unicodedata.normalize("NFD", name.replace("đ", "d").replace("Đ", "D"))
    plain = "".join(ch for ch in plain if unicodedata.category(ch) != "Mn")
    words = [w for w in re.split(r"[^A-Za-z0-9]+", plain) if w and w.upper() != "CLB"]
    out = ""
    for w in words:
        out += w[0] + "".join(ch for ch in w[1:] if ch.isdigit())
    return (out or "CLB").upper()[:3]


def _end_time(s: ScheduleIn) -> time:
    if s.end_time is not None:
        return s.end_time
    end = datetime.combine(date(2000, 1, 1), s.start_time) + DEFAULT_SESSION_LENGTH
    return end.time() if end.day == 1 else time(23, 59)


def _schedule_dump(rows: list[ClubSchedule]) -> list[dict[str, Any]]:
    return [
        {
            "weekday": r.weekday,
            "start_time": r.start_time.isoformat("minutes"),
            "end_time": r.end_time.isoformat("minutes"),
            "venue_id": r.venue_id,
        }
        for r in sorted(rows, key=lambda r: (r.weekday, r.start_time))
    ]


class ClubService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)
        self.q = ClubQueries(db)
        self.membership = MembershipService(db)

    # ------------------------------------------------------------- helpers
    async def _ensure_venues(self, ids: list[uuid.UUID | None], field: str) -> None:
        wanted = {v for v in ids if v is not None}
        if not wanted:
            return
        found = set((await self.db.scalars(select(Venue.id).where(Venue.id.in_(wanted)))).all())
        if wanted - found:
            raise validation_error(field, "Sân không tồn tại.")

    async def _unique_slug(self, name: str) -> str:
        base = slugify(name)[:56].strip("-") or "clb"
        taken = set(
            (
                await self.db.scalars(
                    select(Club.slug).where((Club.slug == base) | Club.slug.like(f"{base}-%"))
                )
            ).all()
        )
        if base not in taken:
            return base
        n = 2
        while f"{base}-{n}" in taken:
            n += 1
        return f"{base}-{n}"

    async def _replace_schedules(self, club_id: uuid.UUID, items: list[ScheduleIn]) -> None:
        if not items:
            raise schedule_required()
        await self._ensure_venues([s.venue_id for s in items], "schedules")
        seen: set[tuple[int, time]] = set()
        await self.db.execute(delete(ClubSchedule).where(ClubSchedule.club_id == club_id))
        for s in items:
            if (s.weekday, s.start_time) in seen:
                continue
            seen.add((s.weekday, s.start_time))
            self.db.add(
                ClubSchedule(
                    club_id=club_id,
                    weekday=s.weekday,
                    start_time=s.start_time,
                    end_time=_end_time(s),
                    venue_id=s.venue_id,
                )
            )
        await self.db.flush()

    async def _schedule_rows(self, club_id: uuid.UUID) -> list[ClubSchedule]:
        return list(
            (
                await self.db.scalars(select(ClubSchedule).where(ClubSchedule.club_id == club_id))
            ).all()
        )

    async def chaired_count(self, user_id: uuid.UUID) -> int:
        n = await self.db.scalar(
            select(func.count())
            .select_from(ClubMemberRole)
            .join(ClubMember, ClubMember.id == ClubMemberRole.club_member_id)
            .join(Club, Club.id == ClubMemberRole.club_id)
            .where(
                ClubMember.user_id == user_id,
                ClubMember.status == "active",
                ClubMemberRole.role == "chairman",
                ClubMemberRole.revoked_at.is_(None),
                Club.deleted_at.is_(None),
            )
        )
        return int(n or 0)

    # -------------------------------------------------------------- create
    async def create(
        self, user_id: uuid.UUID, data: ClubCreate, actor: AuditActor
    ) -> ClubCreatedOut:
        """UC-03-02 / BR-03-03…05, BR-03-17: one transaction creates the club, its finance
        policy, schedules, the chairman membership and the first club invite (7 days)."""
        if not data.schedules:
            raise schedule_required()
        if await self.chaired_count(user_id) >= MAX_CHAIRED_CLUBS:
            raise AppError(
                409,
                "CLUB_LIMIT_REACHED",
                f"Bạn đã quản lý tối đa {MAX_CHAIRED_CLUBS} CLB.",
                {"limit": MAX_CHAIRED_CLUBS},
            )
        await self._ensure_venues([data.home_venue_id], "home_venue_id")
        club = Club(
            name=data.name,
            slug=await self._unique_slug(data.name),
            monogram=data.monogram or suggest_monogram(data.name),
            color=data.color,
            description=data.description,
            area_code=data.area_code,
            home_venue_id=data.home_venue_id,
            join_mode=data.join_mode,
            join_questions=list(data.join_questions),
            listed=data.listed and data.join_mode != "invite_only",  # BR-03-07
            monthly_dues=data.monthly_dues,
            elo_min=data.elo_min,
            elo_max=data.elo_max,
            plan="free",
            created_by=user_id,
            version=1,
        )
        self.db.add(club)
        await self.db.flush()
        self.db.add(ClubFinancePolicy(club_id=club.id))
        await create_fund(self.db, club)
        await self._replace_schedules(club.id, data.schedules)
        await self.membership.add_member(
            club, user_id, actor, role="chairman", via="create", audit_action="club.create"
        )
        invite = await create_invite(
            self.db,
            target_type="club",
            target_id=club.id,
            created_by=user_id,
            expires_at=utcnow() + CLUB_INVITE_TTL,
            requires_approval=data.join_mode != "open",
        )
        await AuditService(self.db).record(
            club.id,
            actor,
            "invite.create",
            "invite",
            invite.id,
            None,
            {"code": invite.code, "expires_at": invite.expires_at, "target_type": "club"},
        )
        publish(self.db, "club.created", "club", club.id, {"created_by": str(user_id)})
        ctx = await self.perms.context(club.id, user_id, club=club)
        out = await self.q.club_out(club, ctx)
        return ClubCreatedOut(
            **out.model_dump(),
            invite=InviteBrief(
                id=invite.id,
                code=invite.code,
                expires_at=invite.expires_at,
                requires_approval=invite.requires_approval,
            ),
        )

    # ---------------------------------------------------------------- read
    async def detail(self, club_id: uuid.UUID, user_id: uuid.UUID) -> ClubOut:
        ctx = (await self.perms.context(club_id, user_id)).require("club.view")
        return await self.q.club_out(ctx.club, ctx)

    async def public(self, club_id: uuid.UUID, user_id: uuid.UUID | None) -> ClubPublicOut:
        """BR-03-07/08: minimal fields only. invite_only clubs need a code (F10)."""
        club = await self.perms.club(club_id)
        is_member = user_id is not None and await self.membership.is_active_member(club.id, user_id)
        if not is_member:
            if club.join_mode == "invite_only":
                raise AppError(
                    403,
                    "CLUB_INVITE_ONLY",
                    "CLB chỉ nhận thành viên qua lời mời. Hãy xin mã hoặc QR từ Chủ nhiệm.",
                )
            if not club.listed:
                raise club_not_found()
        count = (await self.q.member_counts([club.id]))[club.id]
        schedules = (await self.q.schedules([club.id]))[club.id]
        venue = (await self.q.venues([club.home_venue_id])).get(club.home_venue_id)  # type: ignore[arg-type]
        chairman = await self.q.chairman_user_id(club.id)
        people = await self.q.people([chairman] if chairman else [])
        cp = people.get(chairman) if chairman else None
        return ClubPublicOut(
            id=club.id,
            name=club.name,
            slug=club.slug,
            monogram=club.monogram,
            color=club.color,
            description=club.description,
            member_count=count,
            avg_elo=await self.q.avg_elo(club.id),
            sessions_per_week=len(schedules),
            schedules=schedules,
            monthly_dues=club.monthly_dues,
            home_venue=venue,
            chairman_name=(cp.display_name or cp.full_name) if cp else None,
            join_mode=club.join_mode,
            join_questions=list(club.join_questions or []),
            elo_min=club.elo_min,
            elo_max=club.elo_max,
            is_member=is_member,
        )

    # -------------------------------------------------------------- update
    async def update(
        self,
        club_id: uuid.UUID,
        user_id: uuid.UUID,
        data: ClubPatch,
        if_match: str | None,
        actor: AuditActor,
    ) -> ClubOut:
        """UC-03-11: optimistic lock on ``clubs.version``; audit only the changed fields."""
        ctx = (await self.perms.context(club_id, user_id)).require("club.update")
        club = ctx.club
        await self.db.refresh(club, with_for_update=True)
        check_version(if_match, club.version)
        changes = data.model_dump(exclude_unset=True)
        for f in _PATCH_NOT_NULL:
            if f in changes and changes[f] is None:
                raise validation_error(f, "Không được để trống.")
        if "home_venue_id" in changes:
            await self._ensure_venues([changes["home_venue_id"]], "home_venue_id")
        elo_min = changes.get("elo_min", club.elo_min)
        elo_max = changes.get("elo_max", club.elo_max)
        if elo_min is not None and elo_max is not None and elo_min > elo_max:
            raise validation_error("elo_min", "elo_min phải nhỏ hơn hoặc bằng elo_max.")
        mode = changes.get("join_mode", club.join_mode)
        if mode == "invite_only":  # BR-03-07 / UC-03-11 A1
            changes["listed"] = False
        before: dict[str, Any] = {}
        after: dict[str, Any] = {}
        for k, v in changes.items():
            old = getattr(club, k)
            if old != v:
                before[k], after[k] = old, v
                setattr(club, k, v)
        if after:
            club.version += 1
            await self.db.flush()
            await AuditService(self.db).record(
                club.id, actor, "club.update", "club", club.id, before, after
            )
            publish(self.db, "club.updated", "club", club.id, {"fields": sorted(after)})
        ctx = await self.perms.context(club.id, user_id, club=club)
        return await self.q.club_out(club, ctx)

    async def put_schedules(
        self,
        club_id: uuid.UUID,
        user_id: uuid.UUID,
        items: list[ScheduleIn],
        if_match: str | None,
        actor: AuditActor,
    ) -> ClubOut:
        ctx = (await self.perms.context(club_id, user_id)).require("club.update")
        club = ctx.club
        await self.db.refresh(club, with_for_update=True)
        check_version(if_match, club.version, required=False)
        before = _schedule_dump(await self._schedule_rows(club.id))
        await self._replace_schedules(club.id, items)
        after = _schedule_dump(await self._schedule_rows(club.id))
        if before != after:
            club.version += 1
            await self.db.flush()
            await AuditService(self.db).record(
                club.id,
                actor,
                "club.update",
                "club",
                club.id,
                {"schedules": before},
                {"schedules": after},
            )
            publish(self.db, "club.schedule_changed", "club", club.id, {"schedules": after})
        ctx = await self.perms.context(club.id, user_id, club=club)
        return await self.q.club_out(club, ctx)

    # ------------------------------------------------------------ my clubs
    async def my_clubs(self, user_id: uuid.UUID, group: str | None = None) -> MyClubsOut:
        """UC-03-01 / BR-03-01, BR-03-16."""
        rows = (
            await self.db.execute(
                select(Club, ClubMember, ClubMemberRole.role)
                .join(ClubMember, ClubMember.club_id == Club.id)
                .join(
                    ClubMemberRole,
                    (ClubMemberRole.club_member_id == ClubMember.id)
                    & ClubMemberRole.revoked_at.is_(None),
                )
                .where(
                    ClubMember.user_id == user_id,
                    ClubMember.status == "active",
                    Club.deleted_at.is_(None),
                )
            )
        ).all()
        clubs = [c for c, _, _ in rows]
        counts = await self.q.member_counts(c.id for c in clubs)
        schedules = await self.q.schedules(c.id for c in clubs)
        venues = await self.q.venues(c.home_venue_id for c in clubs)
        approvers = [
            c.id for c, m, r in rows if "members.approve" in role_permissions(r, m.standing)
        ]
        pending = await self.q.pending_request_counts(approvers)
        items: list[MyClubOut] = []
        for c, m, r in rows:
            perms = role_permissions(r, m.standing)
            items.append(
                MyClubOut(
                    club_id=c.id,
                    name=c.name,
                    slug=c.slug,
                    monogram=c.monogram,
                    color=c.color,
                    join_mode=c.join_mode,
                    plan=c.plan,
                    member_count=counts[c.id],
                    home_venue=venues.get(c.home_venue_id) if c.home_venue_id else None,
                    schedules=schedules[c.id],
                    role=r,
                    role_label=ROLE_LABELS[r],
                    group="managed" if r in ADMIN_ROLES else "joined",
                    standing=m.standing,
                    is_primary=m.is_primary,
                    joined_at=m.joined_at,
                    can_invite="members.invite" in perms,
                    can_create_session="session.create" in perms,
                    pending_join_requests=pending.get(c.id),
                    member_limit_exceeded=member_limit(c, counts[c.id]).exceeded,
                )
            )
        managed = sum(1 for i in items if i.group == "managed")
        primary = next((i.club_id for i in items if i.is_primary), None)
        if group is not None:
            items = [i for i in items if i.group == group]
        items.sort(key=lambda i: (not i.is_primary, i.group != "managed", -i.joined_at.timestamp()))
        return MyClubsOut(
            primary_club_id=primary,
            total=len(rows),
            managed=managed,
            joined=len(rows) - managed,
            items=items,
        )

    async def set_primary(self, user_id: uuid.UUID, club_id: uuid.UUID) -> MyClubsOut:
        """UC-03-10 / I-02: exactly one primary club."""
        m = await self.db.scalar(
            select(ClubMember)
            .join(Club, Club.id == ClubMember.club_id)
            .where(
                ClubMember.club_id == club_id,
                ClubMember.user_id == user_id,
                ClubMember.status == "active",
                Club.deleted_at.is_(None),
            )
            .with_for_update()
        )
        if m is None:
            raise AppError(403, "NOT_A_MEMBER", "Bạn chưa là thành viên CLB này.")
        if not m.is_primary:
            await self.db.execute(
                update(ClubMember)
                .where(ClubMember.user_id == user_id, ClubMember.id != m.id)
                .values(is_primary=False)
                .execution_options(synchronize_session=False)
            )
            m.is_primary = True
            await self.db.flush()
            self.db.expire_all()
        return await self.my_clubs(user_id)

    async def my_requests(self, user_id: uuid.UUID) -> MyClubRequestsOut:
        """UC-03-01 groups "Chờ duyệt" and "Lời mời" (only live, unexpired items)."""
        now = utcnow()
        reqs = list(
            (
                await self.db.scalars(
                    select(ClubJoinRequest)
                    .where(
                        ClubJoinRequest.user_id == user_id,
                        ClubJoinRequest.status == "pending",
                        ClubJoinRequest.expires_at > now,
                    )
                    .order_by(ClubJoinRequest.created_at.desc())
                )
            ).all()
        )
        invs = list(
            (
                await self.db.scalars(
                    select(ClubInvitation)
                    .where(
                        ClubInvitation.invitee_id == user_id,
                        ClubInvitation.status == "pending",
                        ClubInvitation.expires_at > now,
                    )
                    .order_by(ClubInvitation.created_at.desc())
                )
            ).all()
        )
        club_ids = {r.club_id for r in reqs} | {i.club_id for i in invs}
        clubs = list(
            (
                await self.db.scalars(
                    select(Club).where(Club.id.in_(club_ids), Club.deleted_at.is_(None))
                )
            ).all()
        )
        briefs = await self.q.club_briefs(clubs)
        inviters = await self.q.people(i.invited_by for i in invs)
        return MyClubRequestsOut(
            join_requests=[
                PendingRequestItem(request=join_request_out(r), club=briefs[r.club_id])
                for r in reqs
                if r.club_id in briefs
            ],
            invitations=[
                InvitationItem(
                    invitation=invitation_out(i),
                    club=briefs[i.club_id],
                    inviter=inviters[i.invited_by].brief() if i.invited_by in inviters else None,
                )
                for i in invs
                if i.club_id in briefs
            ],
        )


def join_request_out(r: ClubJoinRequest, **extra: Any) -> JoinRequestOut:
    return JoinRequestOut(
        id=r.id,
        club_id=r.club_id,
        status=r.status,
        message=r.message,
        answers=list(r.answers or []),
        invite_id=r.invite_id,
        created_at=r.created_at,
        expires_at=r.expires_at,
        decided_at=r.decided_at,
        decided_by=r.decided_by,
        reject_reason=r.reject_reason,
        **extra,
    )


def invitation_out(i: ClubInvitation) -> InvitationOut:
    return InvitationOut(
        id=i.id,
        club_id=i.club_id,
        invitee_id=i.invitee_id,
        invited_by=i.invited_by,
        status=i.status,
        message=i.message,
        created_at=i.created_at,
        expires_at=i.expires_at,
    )
