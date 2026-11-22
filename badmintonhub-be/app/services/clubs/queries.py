"""Read helpers shared by the clubs services: people cards, counters, club views, If-Match."""

import uuid
from collections.abc import Iterable
from dataclasses import dataclass

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.permissions import ROLE_LABELS
from app.models import (
    Club,
    ClubJoinRequest,
    ClubMember,
    ClubMemberRole,
    ClubSchedule,
    PlayerProfile,
    PlayerRating,
    User,
    Venue,
)
from app.schemas.club import (
    ClubBrief,
    ClubOut,
    MemberLimitOut,
    MyMembershipOut,
    PersonBrief,
    ScheduleOut,
    VenueBrief,
)
from app.services.clubs.membership import FREE_PLAN_MEMBER_LIMIT
from app.services.rating.service import RatingService, tier_for
from app.services.rbac.permissions import MemberContext


@dataclass
class Person:
    user_id: uuid.UUID
    display_name: str | None
    full_name: str | None
    avatar_key: str | None
    phone_e164: str | None
    phone_verified: bool
    rating: int | None
    provisional: bool

    def brief(self) -> PersonBrief:
        return PersonBrief(
            user_id=self.user_id,
            display_name=self.display_name,
            full_name=self.full_name,
            avatar_key=self.avatar_key,
            rating=self.rating,
            tier_name=tier_for(self.rating).name if self.rating is not None else None,
            provisional=self.provisional,
        )


def parse_if_match(value: str | None) -> int | None:
    """Accepts ``3``, ``"3"`` and ``W/"3"``."""
    if value is None or not value.strip():
        return None
    raw = value.strip().removeprefix("W/").strip('"')
    try:
        return int(raw)
    except ValueError:
        raise AppError(
            422, "VALIDATION_ERROR", "If-Match không hợp lệ.", {"field": "If-Match"}
        ) from None


def check_version(if_match: str | None, current: int, *, required: bool = True) -> None:
    expected = parse_if_match(if_match)
    if expected is None:
        if required:
            raise AppError(
                428,
                "PRECONDITION_REQUIRED",
                "Thiếu header If-Match (version hiện tại).",
                {"current_version": current},
            )
        return
    if expected != current:
        raise AppError(
            412,
            "VERSION_CONFLICT",
            "Dữ liệu vừa được người khác cập nhật. Vui lòng tải lại.",
            {"current_version": current},
        )


def member_limit(club: Club, count: int) -> MemberLimitOut:
    limit = FREE_PLAN_MEMBER_LIMIT if club.plan == "free" else None
    return MemberLimitOut(
        plan=club.plan, limit=limit, count=count, exceeded=limit is not None and count > limit
    )


class ClubQueries:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def people(self, user_ids: Iterable[uuid.UUID]) -> dict[uuid.UUID, Person]:
        ids = list({u for u in user_ids if u is not None})
        if not ids:
            return {}
        season = await RatingService(self.db).current_season()
        rows = await self.db.execute(
            select(
                User.id,
                User.phone_e164,
                PlayerProfile.display_name,
                PlayerProfile.full_name,
                PlayerProfile.avatar_key,
                PlayerRating.rating,
                PlayerRating.provisional_left,
            )
            .outerjoin(PlayerProfile, PlayerProfile.user_id == User.id)
            .outerjoin(
                PlayerRating,
                (PlayerRating.user_id == User.id) & (PlayerRating.season_id == season.id),
            )
            .where(User.id.in_(ids))
        )
        out: dict[uuid.UUID, Person] = {}
        for uid, phone, dn, fn, av, rating, prov in rows.all():
            out[uid] = Person(
                user_id=uid,
                display_name=dn,
                full_name=fn,
                avatar_key=av,
                phone_e164=phone,
                phone_verified=phone is not None,
                rating=rating,
                provisional=bool(prov and prov > 0),
            )
        return out

    async def member_counts(self, club_ids: Iterable[uuid.UUID]) -> dict[uuid.UUID, int]:
        ids = list(club_ids)
        if not ids:
            return {}
        rows = await self.db.execute(
            select(ClubMember.club_id, func.count())
            .where(ClubMember.club_id.in_(ids), ClubMember.status == "active")
            .group_by(ClubMember.club_id)
        )
        counts = {cid: int(n) for cid, n in rows.all()}
        return {cid: counts.get(cid, 0) for cid in ids}

    async def pending_request_counts(self, club_ids: Iterable[uuid.UUID]) -> dict[uuid.UUID, int]:
        ids = list(club_ids)
        if not ids:
            return {}
        rows = await self.db.execute(
            select(ClubJoinRequest.club_id, func.count())
            .where(
                ClubJoinRequest.club_id.in_(ids),
                ClubJoinRequest.status == "pending",
                ClubJoinRequest.expires_at > func.now(),
            )
            .group_by(ClubJoinRequest.club_id)
        )
        counts = {cid: int(n) for cid, n in rows.all()}
        return {cid: counts.get(cid, 0) for cid in ids}

    async def schedules(self, club_ids: Iterable[uuid.UUID]) -> dict[uuid.UUID, list[ScheduleOut]]:
        ids = list(club_ids)
        out: dict[uuid.UUID, list[ScheduleOut]] = {cid: [] for cid in ids}
        if not ids:
            return out
        rows = await self.db.scalars(
            select(ClubSchedule)
            .where(ClubSchedule.club_id.in_(ids))
            .order_by(ClubSchedule.weekday, ClubSchedule.start_time)
        )
        for s in rows.all():
            out[s.club_id].append(ScheduleOut.model_validate(s))
        return out

    async def venues(self, venue_ids: Iterable[uuid.UUID | None]) -> dict[uuid.UUID, VenueBrief]:
        ids = list({v for v in venue_ids if v is not None})
        if not ids:
            return {}
        rows = await self.db.execute(
            select(Venue.id, Venue.name, Venue.address).where(Venue.id.in_(ids))
        )
        return {vid: VenueBrief(id=vid, name=n, address=a) for vid, n, a in rows.all()}

    async def avg_elo(self, club_id: uuid.UUID) -> int | None:
        """F03 §6.2: AVG(rating) of active members this season, excluding provisional players."""
        season = await RatingService(self.db).current_season()
        v = await self.db.scalar(
            select(func.avg(PlayerRating.rating))
            .join(ClubMember, ClubMember.user_id == PlayerRating.user_id)
            .where(
                ClubMember.club_id == club_id,
                ClubMember.status == "active",
                PlayerRating.season_id == season.id,
                PlayerRating.provisional_left == 0,
            )
        )
        return round(float(v)) if v is not None else None

    async def chairman_user_id(self, club_id: uuid.UUID) -> uuid.UUID | None:
        return await self.db.scalar(
            select(ClubMember.user_id)
            .join(ClubMemberRole, ClubMemberRole.club_member_id == ClubMember.id)
            .where(
                ClubMemberRole.club_id == club_id,
                ClubMemberRole.role == "chairman",
                ClubMemberRole.revoked_at.is_(None),
            )
        )

    async def club_briefs(self, clubs: list[Club]) -> dict[uuid.UUID, ClubBrief]:
        counts = await self.member_counts(c.id for c in clubs)
        return {
            c.id: ClubBrief(
                id=c.id,
                name=c.name,
                monogram=c.monogram,
                color=c.color,
                member_count=counts[c.id],
                join_mode=c.join_mode,
            )
            for c in clubs
        }

    async def club_out(self, club: Club, ctx: MemberContext | None = None) -> ClubOut:
        count = (await self.member_counts([club.id]))[club.id]
        schedules = (await self.schedules([club.id]))[club.id]
        venue = (await self.venues([club.home_venue_id])).get(club.home_venue_id)  # type: ignore[arg-type]
        me = None
        pending = None
        if ctx is not None and ctx.is_member and ctx.member is not None and ctx.role:
            me = MyMembershipOut(
                member_id=ctx.member.id,
                role=ctx.role,
                role_label=ROLE_LABELS[ctx.role],
                standing=ctx.member.standing,
                is_primary=ctx.member.is_primary,
                joined_at=ctx.member.joined_at,
                scope=ctx.scope,
                permissions=sorted(ctx.permissions),
            )
            if ctx.can("members.approve"):
                pending = (await self.pending_request_counts([club.id]))[club.id]
        return ClubOut(
            id=club.id,
            name=club.name,
            slug=club.slug,
            monogram=club.monogram,
            color=club.color,
            description=club.description,
            area_code=club.area_code,
            home_venue=venue,
            join_mode=club.join_mode,
            join_questions=list(club.join_questions or []),
            listed=club.listed,
            monthly_dues=club.monthly_dues,
            elo_min=club.elo_min,
            elo_max=club.elo_max,
            plan=club.plan,
            version=club.version,
            created_at=club.created_at,
            schedules=schedules,
            member_count=count,
            sessions_per_week=len(schedules),
            avg_elo=await self.avg_elo(club.id),
            member_limit=member_limit(club, count),
            me=me,
            pending_join_requests=pending,
        )
