"""PermissionService (ARCHITECTURE §5): who may do what inside a club."""

import uuid
from dataclasses import dataclass, field
from typing import Any

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.core.permissions import PERMISSIONS, guest_permissions, role_permissions
from app.models import Club, ClubMember, ClubMemberRole


def permission_denied(
    key: str, message: str = "Bạn không có quyền thực hiện thao tác này."
) -> AppError:
    return AppError(403, "PERMISSION_DENIED", message, {"permission": key})


def club_not_found() -> AppError:
    return AppError(404, "CLUB_NOT_FOUND", "Không tìm thấy CLB.")


@dataclass
class MemberContext:
    """Effective access of one user in one club (``member`` is None for non-members)."""

    club: Club
    user_id: uuid.UUID
    member: ClubMember | None
    role: str | None
    scope: dict[str, Any] = field(default_factory=dict)
    permissions: frozenset[str] = frozenset()

    @property
    def is_member(self) -> bool:
        return self.member is not None and self.member.status == "active"

    @property
    def is_admin(self) -> bool:
        return self.role in ("chairman", "treasurer", "pro_committee")

    @property
    def restricted(self) -> bool:
        return self.member is not None and self.member.standing == "restricted"

    def can(self, key: str) -> bool:
        if key not in PERMISSIONS:
            raise KeyError(f"unknown permission {key}")
        return key in self.permissions

    def require(self, key: str) -> "MemberContext":
        if not self.can(key):
            if not self.is_member and not PERMISSIONS[key].guest:
                raise AppError(
                    403, "NOT_A_MEMBER", "Bạn chưa là thành viên CLB này.", {"permission": key}
                )
            if self.restricted and self.role is not None and key in role_permissions(self.role):
                raise AppError(
                    403,
                    "MEMBER_RESTRICTED",
                    "Bạn đang bị hạn chế do còn nợ quỹ. Hãy thanh toán để mở lại quyền.",
                    {"permission": key},
                )
            raise permission_denied(key)
        return self


class PermissionService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def club(self, club_id: uuid.UUID, *, lock: bool = False) -> Club:
        q = select(Club).where(Club.id == club_id, Club.deleted_at.is_(None))
        if lock:
            q = q.with_for_update()
        club = await self.db.scalar(q)
        if club is None:
            raise club_not_found()
        return club

    async def active_role(self, member_id: uuid.UUID) -> ClubMemberRole | None:
        return await self.db.scalar(
            select(ClubMemberRole).where(
                ClubMemberRole.club_member_id == member_id, ClubMemberRole.revoked_at.is_(None)
            )
        )

    async def context(
        self, club_id: uuid.UUID, user_id: uuid.UUID, *, club: Club | None = None
    ) -> MemberContext:
        club = club or await self.club(club_id)
        member = await self.db.scalar(
            select(ClubMember).where(ClubMember.club_id == club.id, ClubMember.user_id == user_id)
        )
        if member is None or member.status != "active":
            return MemberContext(club, user_id, member, None, {}, guest_permissions())
        role_row = await self.active_role(member.id)
        role = role_row.role if role_row else "member"
        return MemberContext(
            club,
            user_id,
            member,
            role,
            dict(role_row.scope or {}) if role_row else {},
            role_permissions(role, member.standing),
        )

    async def require(self, club_id: uuid.UUID, user_id: uuid.UUID, key: str) -> MemberContext:
        return (await self.context(club_id, user_id)).require(key)
