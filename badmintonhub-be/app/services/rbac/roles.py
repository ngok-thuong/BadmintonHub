"""RoleService (F04 UC-04-01, P0 part of UC-04-02/03) and AuditReadService (UC-04-06/07).

Role rows are never updated or deleted for a change of role or scope: the active row gets
``revoked_at`` and a new row is inserted (BR-04-06), so the member-role ``version`` used for
``If-Match`` (BR-04-14) is simply the number of role rows the member has ever had.
"""

import fnmatch
import ipaddress
import uuid
from datetime import datetime, timedelta
from typing import Any

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.core.pagination import Page, PageParams, decode_cursor, encode_cursor
from app.core.permissions import DEFAULT_SCOPE, PERMISSIONS, ROLE_LABELS, role_permissions
from app.models import (
    AuditLog,
    ClubFinancePolicy,
    ClubMember,
    ClubMemberRole,
    PlayerProfile,
    User,
)
from app.models.enums import ADMIN_ROLES, CLUB_ROLES
from app.schemas.rbac import (
    AccessOut,
    AccessPut,
    AuditDetailOut,
    AuditOut,
    AuditVerifyOut,
    ChainLink,
    MyPermissionsOut,
    PermissionOut,
    RoleOption,
)
from app.services.clubs.queries import check_version
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService
from app.services.rbac.step_up import StepUpService

DEFAULT_DUAL_APPROVAL_THRESHOLD = 2_000_000
BRACKET_SIZES = (8, 16, 32, 64)  # BR-04-11
FREE_AUDIT_WINDOW = timedelta(days=30)  # BR-04-22
MAX_AUDIT_RANGE = timedelta(days=93)  # API-CONVENTIONS §3
SCOPE_KEYS: dict[str, dict[str, type]] = {
    "treasurer": {"approval_limit": int, "is_backup": bool},
    "pro_committee": {"max_bracket_pairs": int, "can_adjust_elo": bool},
    "chairman": {},
    "member": {},
}

# F04 §4.4 "Nhóm lọc" chips → action patterns.
AUDIT_CATEGORIES: dict[str, tuple[str, ...]] = {
    "roles": (
        "role.*",
        "limit.change",
        "scope.change",
        "override.*",
        "club.transfer.*",
        "auth.step_up.*",
        "audit.export",
        "members.export",
        "billing.*",
    ),
    "members": ("member.*", "club.update", "club.create", "invite.*", "post.*"),
    "expense": (
        "expense.*",
        "payment.*",
        "topup.*",
        "refund.*",
        "charge.*",
        "grace.*",
        "journal.*",
        "fund.*",
        "session.settle",
    ),
    "pro": ("elo.adjust", "match.void", "session.roster.*", "session.cancel"),
    "login": ("auth.new_device",),
}


def category_of(action: str) -> str | None:
    for cat, patterns in AUDIT_CATEGORIES.items():
        if any(fnmatch.fnmatchcase(action, p) for p in patterns):
            return cat
    return None


def mask_ip(ip: object) -> str | None:
    """BR-04-21: IP is stored in full but always masked when shown (113.161.xx.xx)."""
    if ip is None:
        return None
    try:
        addr = ipaddress.ip_address(str(ip).split("/")[0])
    except ValueError:
        return None
    if addr.version == 4:
        a, b, _, _ = str(addr).split(".")
        return f"{a}.{b}.xx.xx"
    groups = addr.exploded.split(":")
    return f"{groups[0]}:{groups[1]}:xx:xx"


def short_hash(h: bytes | None) -> str | None:
    if not h:
        return None
    x = h.hex()
    return f"{x[:4]}…{x[-4:]}"


def permission_catalogue() -> list[PermissionOut]:
    return [
        PermissionOut(
            key=p.key,
            group=p.group,
            roles=sorted(p.roles, key=CLUB_ROLES.index),
            restricted_allowed=p.restricted,
            guest=p.guest,
            step_up=p.step_up,
            overridable=p.override != "×",
            override=p.override,
        )
        for p in PERMISSIONS.values()
    ]


class RoleService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)

    async def my_permissions(self, club_id: uuid.UUID, user_id: uuid.UUID) -> MyPermissionsOut:
        ctx = (await self.perms.context(club_id, user_id)).require("club.view")
        return MyPermissionsOut(
            club_id=ctx.club.id,
            member_id=ctx.member.id if ctx.member else None,
            role=ctx.role,
            role_label=ROLE_LABELS.get(ctx.role or ""),
            standing=ctx.member.standing if ctx.member else None,
            scope=ctx.scope,
            permissions=sorted(ctx.permissions),
        )

    # -------------------------------------------------------------- helpers
    async def _version(self, member_id: uuid.UUID) -> int:
        n = await self.db.scalar(
            select(func.count())
            .select_from(ClubMemberRole)
            .where(ClubMemberRole.club_member_id == member_id)
        )
        return int(n or 0)

    async def _target(
        self, ctx: MemberContext, member_id: uuid.UUID, *, lock: bool = False
    ) -> ClubMember:
        q = select(ClubMember).where(ClubMember.id == member_id, ClubMember.club_id == ctx.club.id)
        if lock:
            q = q.with_for_update()
        m = await self.db.scalar(q)
        if m is None or m.status != "active":
            raise AppError(404, "MEMBER_NOT_FOUND", "Không tìm thấy thành viên.")
        return m

    async def _deny(
        self,
        ctx: MemberContext,
        actor: AuditActor,
        err: AppError,
        member_id: uuid.UUID,
        requested_role: str,
    ) -> AppError:
        """BR-04-20: a refused privilege change is audited (committed despite the error)."""
        if ctx.is_member:
            await AuditService(self.db).record(
                ctx.club.id,
                actor,
                "role.grant.denied",
                "user",
                ctx.user_id,
                None,
                {"member_id": member_id, "requested_role": requested_role, "code": err.code},
            )
            err.persist = True
        return err

    def _role_options(
        self, ctx: MemberContext, target: ClubMember, current: str
    ) -> list[RoleOption]:
        out = []
        for r in CLUB_ROLES:
            reason: str | None = None
            if target.user_id == ctx.user_id:
                reason = "self"
            elif r == "chairman" or current == "chairman":
                reason = "requires_transfer"
            elif r in ADMIN_ROLES and target.standing == "restricted":
                reason = "debt_outstanding"
            out.append(
                RoleOption(
                    role=r,
                    label=ROLE_LABELS[r],
                    selectable=reason is None,
                    lock_reason=reason,
                    default_scope=dict(DEFAULT_SCOPE.get(r, {})),
                )
            )
        return out

    async def _access_out(self, ctx: MemberContext, target: ClubMember) -> AccessOut:
        row = await self.perms.active_role(target.id)
        role = row.role if row else "member"
        profile = await self.db.get(PlayerProfile, target.user_id)
        return AccessOut(
            member_id=target.id,
            user_id=target.user_id,
            display_name=(profile.display_name or profile.full_name) if profile else None,
            role=role,
            role_label=ROLE_LABELS[role],
            scope=dict(row.scope or {}) if row else {},
            standing=target.standing,
            permissions=sorted(role_permissions(role, target.standing)),
            version=await self._version(target.id),
            roles=self._role_options(ctx, target, role),
            granted_at=row.granted_at if row else None,
            granted_by=row.granted_by if row else None,
        )

    async def _threshold(self, club_id: uuid.UUID) -> int:
        pol = await self.db.get(ClubFinancePolicy, club_id)
        return pol.dual_approval_threshold if pol else DEFAULT_DUAL_APPROVAL_THRESHOLD

    async def _validate_scope(
        self, club_id: uuid.UUID, role: str, base: dict[str, Any], patch: dict[str, Any] | None
    ) -> dict[str, Any]:
        """BR-04-09 defaults, BR-04-10 approval limit, BR-04-11 bracket sizes."""
        allowed = SCOPE_KEYS[role]
        scope = {k: v for k, v in base.items() if k in allowed}
        for k, v in (patch or {}).items():
            if k not in allowed:
                raise validation_error(f"scope.{k}", "Không áp dụng cho vai trò này.")
            typ = allowed[k]
            if typ is int and (isinstance(v, bool) or not isinstance(v, int)):
                raise validation_error(f"scope.{k}", "Phải là số nguyên.")
            if typ is bool and not isinstance(v, bool):
                raise validation_error(f"scope.{k}", "Phải là true/false.")
            scope[k] = v
        if "approval_limit" in scope:
            limit = scope["approval_limit"]
            if limit < 0 or limit % 1000:
                raise validation_error(
                    "scope.approval_limit", "Hạn mức phải ≥ 0 và là bội số 1.000 ₫."
                )
            threshold = await self._threshold(club_id)
            if limit > threshold:
                raise AppError(
                    422,
                    "LIMIT_ABOVE_THRESHOLD",
                    "Hạn mức không được vượt ngưỡng 2 người duyệt.",
                    {"threshold": threshold},
                )
        if "max_bracket_pairs" in scope and scope["max_bracket_pairs"] not in BRACKET_SIZES:
            raise validation_error("scope.max_bracket_pairs", "Chỉ nhận 8, 16, 32 hoặc 64.")
        return scope

    # ----------------------------------------------------------------- API
    async def get_access(
        self, club_id: uuid.UUID, member_id: uuid.UUID, user_id: uuid.UUID
    ) -> AccessOut:
        ctx = (await self.perms.context(club_id, user_id)).require("roles.assign")
        return await self._access_out(ctx, await self._target(ctx, member_id))

    async def update_access(
        self,
        club_id: uuid.UUID,
        member_id: uuid.UUID,
        user: User,
        data: AccessPut,
        if_match: str | None,
        step_up: StepUpService,
        step_up_token: str | None,
        actor: AuditActor,
    ) -> AccessOut:
        """UC-04-01: BR-04-03…06, 09…11, 14. Every change needs a step-up token
        (``roles.assign`` when the role changes, ``roles.scope.update`` for scope only)."""
        ctx = await self.perms.context(club_id, user.id)
        try:
            ctx.require("roles.assign")
        except AppError as e:
            raise await self._deny(ctx, actor, e, member_id, data.role) from None
        target = await self._target(ctx, member_id, lock=True)
        if target.user_id == user.id:  # BR-04-04
            raise await self._deny(
                ctx,
                actor,
                AppError(
                    403,
                    "SELF_PRIVILEGE_CHANGE",
                    "Bạn không thể tự thay đổi quyền của chính mình.",
                ),
                member_id,
                data.role,
            )
        check_version(if_match, await self._version(target.id))
        row = await self.perms.active_role(target.id)
        current = row.role if row else "member"
        current_scope = dict(row.scope or {}) if row else {}
        if current == "chairman" or data.role == "chairman":  # BR-04-01, UC-03-12 is P1
            raise AppError(
                409,
                "ROLE_REQUIRES_TRANSFER",
                "Vai trò Chủ nhiệm chỉ đổi được qua chuyển giao.",
            )
        if data.role in ADMIN_ROLES and target.standing == "restricted":  # BR-04-03
            # TODO(Sprint 4, F08): also block on overdue `charges` once the fund exists.
            raise AppError(
                409,
                "MEMBER_HAS_DEBT",
                "Thành viên đang nợ quỹ, tất toán trước khi nhận vai trò quản trị.",
            )
        role_changed = data.role != current
        base = dict(DEFAULT_SCOPE.get(data.role, {})) if role_changed else current_scope
        scope = await self._validate_scope(club_id, data.role, base, data.scope)
        if not role_changed and scope == current_scope:
            return await self._access_out(ctx, target)  # no-op: nothing to sign
        purpose = "roles.assign" if role_changed else "roles.scope.update"
        if not role_changed:
            ctx.require("roles.scope.update")
        ch = await step_up.consume(user, purpose, step_up_token, data.model_dump(mode="json"))
        actor.auth_method, actor.step_up_id = "otp", ch.id
        now = utcnow()
        if row is not None:
            row.revoked_at, row.revoked_by = now, user.id
            await self.db.flush()
        self.db.add(
            ClubMemberRole(
                club_id=club_id,
                club_member_id=target.id,
                role=data.role,
                scope=scope,
                granted_by=user.id,
                granted_at=now,
            )
        )
        await self.db.flush()
        audit = AuditService(self.db)
        if role_changed:
            await audit.record(
                club_id,
                actor,
                "role.revoke" if data.role == "member" else "role.grant",
                "club_member",
                target.id,
                {"role": current, "scope": current_scope},
                {"role": data.role, "scope": scope, "reason": data.reason},
            )
        else:
            if scope.get("approval_limit") != current_scope.get("approval_limit"):
                await audit.record(
                    club_id,
                    actor,
                    "limit.change",
                    "club_member",
                    target.id,
                    {"approval_limit": current_scope.get("approval_limit")},
                    {"approval_limit": scope.get("approval_limit"), "reason": data.reason},
                )
            other = {k for k in scope if k != "approval_limit"} | {
                k for k in current_scope if k != "approval_limit"
            }
            changed = sorted(k for k in other if scope.get(k) != current_scope.get(k))
            if changed:
                await audit.record(
                    club_id,
                    actor,
                    "scope.change",
                    "club_member",
                    target.id,
                    {k: current_scope.get(k) for k in changed},
                    {**{k: scope.get(k) for k in changed}, "reason": data.reason},
                )
        publish(
            self.db,
            "permissions.changed",
            "club",
            club_id,
            {"member_id": str(target.id), "user_id": str(target.user_id), "role": data.role},
        )
        return await self._access_out(ctx, target)


class AuditReadService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)

    def _window_start(self, plan: str) -> datetime | None:
        return utcnow() - FREE_AUDIT_WINDOW if plan == "free" else None

    @staticmethod
    def _plan_required() -> AppError:
        return AppError(
            402,
            "PLAN_FEATURE_REQUIRED",
            "Gói Miễn phí chỉ xem được nhật ký 30 ngày gần nhất. Nâng cấp Pro để xem toàn bộ.",
            {"feature": "audit.full_history", "window_days": FREE_AUDIT_WINDOW.days},
        )

    async def _names(self, ids: set[uuid.UUID]) -> dict[uuid.UUID, str | None]:
        if not ids:
            return {}
        rows = await self.db.execute(
            select(
                PlayerProfile.user_id, PlayerProfile.display_name, PlayerProfile.full_name
            ).where(PlayerProfile.user_id.in_(ids))
        )
        return {u: dn or fn for u, dn, fn in rows.all()}

    @staticmethod
    def _out(row: AuditLog, names: dict[uuid.UUID, str | None]) -> dict[str, Any]:
        return {
            "id": row.id,
            "seq": row.seq or 0,
            "code": f"#AUD-{row.seq}",
            "action": row.action,
            "category": category_of(row.action),
            "target_type": row.target_type,
            "target_id": row.target_id,
            "actor_id": row.actor_id,
            "actor_name": names.get(row.actor_id) if row.actor_id else None,
            "before": row.before,
            "after": row.after,
            "auth_method": row.auth_method,
            "step_up_id": row.step_up_id,
            "device": row.device,
            "ip_masked": mask_ip(row.ip),
            "hash_short": short_hash(row.hash),
            "created_at": row.created_at,
        }

    async def list(
        self,
        club_id: uuid.UUID,
        user_id: uuid.UUID,
        *,
        category: str | None,
        actor_id: uuid.UUID | None,
        target_id: uuid.UUID | None,
        from_: datetime | None,
        to: datetime | None,
        page: PageParams,
    ) -> Page[AuditOut]:
        """UC-04-06: newest first, cursor on ``seq``; free plan sees the last 30 days."""
        ctx = (await self.perms.context(club_id, user_id)).require("audit.view")
        if from_ is not None and to is not None:
            if to < from_:
                raise validation_error("to", "`to` phải sau `from`.")
            if to - from_ > MAX_AUDIT_RANGE:
                raise AppError(
                    422, "RANGE_TOO_LARGE", "Khoảng thời gian tối đa 93 ngày.", {"max_days": 93}
                )
        start = self._window_start(ctx.club.plan)
        if start is not None and from_ is not None and from_ < start - timedelta(minutes=5):
            raise self._plan_required()
        lower = max(x for x in (from_, start) if x is not None) if (from_ or start) else None
        q = select(AuditLog).where(AuditLog.club_id == club_id)
        if lower is not None:
            q = q.where(AuditLog.created_at >= lower)
        if to is not None:
            q = q.where(AuditLog.created_at <= to)
        if actor_id is not None:
            q = q.where(AuditLog.actor_id == actor_id)
        if target_id is not None:
            q = q.where(AuditLog.target_id == target_id)
        if category is not None:
            pats = AUDIT_CATEGORIES[category]
            q = q.where(or_(*(AuditLog.action.like(p.replace("*", "%")) for p in pats)))
        if page.cursor:
            key, _ = decode_cursor(page.cursor)
            try:
                last_seq = int(key)
            except ValueError:
                raise AppError(422, "CURSOR_INVALID", "Cursor không hợp lệ.") from None
            q = q.where(AuditLog.seq < last_seq)
        rows = list(
            (await self.db.scalars(q.order_by(AuditLog.seq.desc()).limit(page.limit + 1))).all()
        )
        more = len(rows) > page.limit
        rows = rows[: page.limit]
        names = await self._names({r.actor_id for r in rows if r.actor_id})
        nxt = encode_cursor(rows[-1].seq, rows[-1].id) if more and rows else None
        return Page[AuditOut](
            items=[AuditOut(**self._out(r, names)) for r in rows], next_cursor=nxt
        )

    async def detail(
        self, club_id: uuid.UUID, audit_id: uuid.UUID, user_id: uuid.UUID
    ) -> AuditDetailOut:
        """UC-04-07: the record plus its neighbours in the chain."""
        ctx = (await self.perms.context(club_id, user_id)).require("audit.view")
        row = await self.db.scalar(
            select(AuditLog).where(AuditLog.id == audit_id, AuditLog.club_id == club_id)
        )
        if row is None:
            raise AppError(404, "AUDIT_NOT_FOUND", "Không tìm thấy bản ghi kiểm toán.")
        start = self._window_start(ctx.club.plan)
        if start is not None and row.created_at < start:
            raise self._plan_required()
        neighbours = {
            r.seq: r
            for r in (
                await self.db.scalars(
                    select(AuditLog).where(
                        AuditLog.club_id == club_id,
                        AuditLog.seq.in_([(row.seq or 0) - 1, (row.seq or 0) + 1]),
                    )
                )
            ).all()
        }

        def link(seq: int) -> ChainLink | None:
            r = neighbours.get(seq)
            return ChainLink(id=r.id, seq=seq, hash_short=short_hash(r.hash)) if r else None

        names = await self._names({row.actor_id} if row.actor_id else set())
        return AuditDetailOut(
            **self._out(row, names),
            hash=row.hash.hex() if row.hash else None,
            prev_hash=row.prev_hash.hex() if row.prev_hash else None,
            previous=link((row.seq or 0) - 1),
            next=link((row.seq or 0) + 1),
        )

    async def verify(
        self, club_id: uuid.UUID, user_id: uuid.UUID, to_seq: int | None
    ) -> AuditVerifyOut:
        """UC-04-07 / BR-04-18: recompute the chain (checkpoints are P1)."""
        (await self.perms.context(club_id, user_id)).require("audit.verify")
        res = await AuditService(self.db).verify(club_id, to_seq)
        return AuditVerifyOut(**res)
