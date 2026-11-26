"""PermissionService (ARCHITECTURE §5): who may do what inside a club."""

import uuid
from dataclasses import dataclass, field
from datetime import datetime
from typing import Any

import structlog
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import permission_cache
from app.core.errors import AppError
from app.core.permissions import PERMISSIONS, guest_permissions, role_permissions
from app.models import Club, ClubMember, ClubMemberRole


def permission_denied(
    key: str, message: str = "Bạn không có quyền thực hiện thao tác này."
) -> AppError:
    return AppError(403, "PERMISSION_DENIED", message, {"permission": key})


def club_not_found() -> AppError:
    return AppError(404, "CLUB_NOT_FOUND", "Không tìm thấy CLB.")


log = structlog.get_logger("permissions")


@dataclass(frozen=True)
class MemberInfo:
    """Read-only snapshot of the caller's ``club_members`` row (cacheable). Services that
    change the membership load the ORM row themselves (MembershipService.member)."""

    id: uuid.UUID
    status: str
    standing: str
    is_primary: bool
    joined_at: datetime

    @classmethod
    def of(cls, m: ClubMember) -> "MemberInfo":
        return cls(m.id, m.status, m.standing, m.is_primary, m.joined_at)

    def dump(self) -> dict[str, Any]:
        return {
            "id": str(self.id),
            "status": self.status,
            "standing": self.standing,
            "is_primary": self.is_primary,
            "joined_at": self.joined_at.isoformat(),
        }

    @classmethod
    def load(cls, d: dict[str, Any]) -> "MemberInfo":
        return cls(
            uuid.UUID(d["id"]),
            d["status"],
            d["standing"],
            bool(d["is_primary"]),
            datetime.fromisoformat(d["joined_at"]),
        )


@dataclass
class MemberContext:
    """Effective access of one user in one club (``member`` is None for non-members)."""

    club: Club
    user_id: uuid.UUID
    member: MemberInfo | None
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
        snap = await self._snapshot(club.id, user_id)
        member = MemberInfo.load(snap["m"]) if snap["m"] else None
        if member is None or member.status != "active":
            return MemberContext(club, user_id, member, None, {}, guest_permissions())
        role = snap["role"] or "member"
        return MemberContext(
            club,
            user_id,
            member,
            role,
            dict(snap["scope"]),
            role_permissions(role, member.standing),
        )

    async def _snapshot(self, club_id: uuid.UUID, user_id: uuid.UUID) -> dict[str, Any]:
        """Membership + active role, from Redis when valid (app/core/permission_cache.py)."""
        sync = self.db.sync_session
        use_cache = permission_cache.enabled() and not permission_cache.must_bypass(sync)
        tokens: list[str] | None = None
        if use_cache:
            try:
                hit, tokens = await permission_cache.get(club_id, user_id)
                if hit is not None:
                    return hit
            except Exception as e:  # noqa: BLE001 - Redis trouble: the DB is the truth
                log.warning("permission_cache_read_failed", error=type(e).__name__)
                use_cache = False
        snap = await self._load(club_id, user_id)
        # A flush during the load (autoflush) may have recorded changes: do not publish them.
        if use_cache and tokens is not None and not permission_cache.must_bypass(sync):
            try:
                await permission_cache.put(club_id, user_id, tokens, snap)
            except Exception as e:  # noqa: BLE001
                log.warning("permission_cache_write_failed", error=type(e).__name__)
        return snap

    async def _load(self, club_id: uuid.UUID, user_id: uuid.UUID) -> dict[str, Any]:
        member = await self.db.scalar(
            select(ClubMember).where(ClubMember.club_id == club_id, ClubMember.user_id == user_id)
        )
        if member is None:
            return {"m": None, "role": None, "scope": {}}
        role_row = await self.active_role(member.id) if member.status == "active" else None
        return {
            "m": MemberInfo.of(member).dump(),
            "role": role_row.role if role_row else None,
            "scope": dict(role_row.scope or {}) if role_row else {},
        }

    async def require(self, club_id: uuid.UUID, user_id: uuid.UUID, key: str) -> MemberContext:
        return (await self.context(club_id, user_id)).require(key)
