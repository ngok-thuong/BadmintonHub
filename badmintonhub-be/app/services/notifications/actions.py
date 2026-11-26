"""In-notification actions (F11 UC-11-03, BR-11-22..25, BR-11-28).

The service validates the notification, then calls the *existing* source-module service in the
same transaction (F03 join / invitation, F05 guest approval, F06 confirmation); no business rule
is repeated here. Source error codes pass through unchanged (E4).
"""

import uuid
from collections.abc import Awaitable, Callable
from dataclasses import dataclass
from typing import Any, cast

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.models import (
    ClubInvitation,
    ClubJoinRequest,
    MatchParticipant,
    Notification,
    SessionRegistration,
    User,
)
from app.models.enums import Team
from app.schemas.club import RejectIn
from app.schemas.match import ConfirmIn
from app.services.clubs.join import JoinService
from app.services.matches.confirmations import ConfirmationService
from app.services.notifications.mapping import Ctx
from app.services.rbac.audit import AuditActor
from app.services.rbac.permissions import PermissionService
from app.services.sessions.registrations import RegistrationService
from app.services.sessions.service import SessionService


@dataclass
class Call:
    db: AsyncSession
    user: User
    actor: AuditActor
    n: Notification
    entity_id: uuid.UUID


Runner = Callable[[Call], Awaitable[dict[str, Any]]]


@dataclass(frozen=True)
class ActionSpec:
    state: str  # action_state written on success
    run: Runner
    precheck: Callable[[Call], Awaitable[None]] | None = None


def _expired() -> AppError:
    return AppError(410, "ACTION_EXPIRED", "Yêu cầu hoặc lời mời đã hết hạn.", persist=True)


def _stale() -> AppError:
    return AppError(422, "ACTION_NOT_ALLOWED", "Thông báo này không còn hành động hợp lệ.")


# ----------------------------------------------------------------- join_request (F03 UC-03-05)
async def _join_pre(c: Call) -> None:
    if c.n.club_id is None:
        raise _stale()
    (await PermissionService(c.db).context(c.n.club_id, c.user.id)).require("members.approve")
    req = await c.db.get(ClubJoinRequest, c.entity_id)
    if req is not None and req.status == "pending" and req.expires_at <= utcnow():
        req.status = "expired"
        await c.db.flush()
        raise _expired()


async def _join_approve(c: Call) -> dict[str, Any]:
    assert c.n.club_id is not None
    out = await JoinService(c.db).approve(c.n.club_id, c.entity_id, c.user.id, c.actor)
    return out.model_dump(mode="json")


async def _join_reject(c: Call) -> dict[str, Any]:
    assert c.n.club_id is not None
    out = await JoinService(c.db).reject(c.n.club_id, c.entity_id, c.user.id, RejectIn(), c.actor)
    return out.model_dump(mode="json")


# -------------------------------------------------------------- club_invitation (F03 UC-03-06)
async def _invite_pre(c: Call) -> None:
    inv = await c.db.get(ClubInvitation, c.entity_id)
    if (
        inv is not None
        and inv.invitee_id == c.user.id
        and inv.status == "pending"
        and inv.expires_at <= utcnow()
    ):
        inv.status = "expired"
        await c.db.flush()
        raise _expired()


async def _invite_accept(c: Call) -> dict[str, Any]:
    out = await JoinService(c.db).accept(c.entity_id, c.user.id, c.actor)
    return out.model_dump(mode="json")


async def _invite_decline(c: Call) -> dict[str, Any]:
    out = await JoinService(c.db).decline(c.entity_id, c.user.id)
    return out.model_dump(mode="json")


# ----------------------------------------------------- match_confirm_request (F06 UC-06-04)
async def _match_confirm(c: Call) -> dict[str, Any]:
    p = await c.db.get(MatchParticipant, (c.entity_id, c.user.id))
    if p is None:
        raise AppError(403, "NOT_PARTICIPANT", "Bạn không thuộc đội này nên không thể xác nhận.")
    body = ConfirmIn(team=cast(Team, p.team), decision="confirm", method="tap")
    m = await ConfirmationService(c.db).submit(c.entity_id, c.user, body)
    return {"match_id": str(m.id), "status": m.status, "team": p.team}


# ------------------------------------------- guest_registration_pending (F05 UC-05-05 A2)
async def _guest_session(c: Call) -> uuid.UUID:
    reg = await c.db.get(SessionRegistration, c.entity_id)
    if reg is None:
        raise _stale()
    return reg.session_id


async def _guest_pre(c: Call) -> None:
    """E2 first (no longer allowed to manage the roster), then E1 when the guest was already
    decided on the session screen (those decisions do not stamp the notifications)."""
    svc = SessionService(c.db)
    s = await svc.get(await _guest_session(c))
    (await svc.context(s, c.user.id)).require("session.roster.manage")
    reg = await c.db.get(SessionRegistration, c.entity_id)
    assert reg is not None
    if reg.status != "pending_approval" and reg.decided_by is not None:
        raise AppError(
            409,
            "ACTION_ALREADY_HANDLED",
            "Thông báo này đã được xử lý.",
            {
                "action_state": "rejected" if reg.status == "cancelled" else "approved",
                "handled_by_name": await Ctx(c.db).user_name(reg.decided_by),
            },
        )


async def _guest_approve(c: Call) -> dict[str, Any]:
    svc = RegistrationService(c.db)
    r = await svc.approve(await _guest_session(c), c.entity_id, c.user.id, c.actor)
    return (await svc.outs([r]))[0].model_dump(mode="json")


async def _guest_reject(c: Call) -> dict[str, Any]:
    svc = RegistrationService(c.db)
    r = await svc.reject(await _guest_session(c), c.entity_id, c.user.id, c.actor)
    return (await svc.outs([r]))[0].model_dump(mode="json")


ACTIONS: dict[tuple[str, str], ActionSpec] = {
    ("guest_registration_pending", "approve"): ActionSpec("approved", _guest_approve, _guest_pre),
    ("guest_registration_pending", "reject"): ActionSpec("rejected", _guest_reject, _guest_pre),
    ("join_request", "approve"): ActionSpec("approved", _join_approve, _join_pre),
    ("join_request", "reject"): ActionSpec("rejected", _join_reject, _join_pre),
    ("club_invitation", "accept"): ActionSpec("accepted", _invite_accept, _invite_pre),
    ("club_invitation", "decline"): ActionSpec("declined", _invite_decline, _invite_pre),
    ("match_confirm_request", "confirm"): ActionSpec("confirmed", _match_confirm),
}


@dataclass
class ActionResult:
    notification: Notification
    state: str
    result: dict[str, Any]
    # user id -> ids of the notifications updated for them (own + same-entity of others)
    touched: dict[uuid.UUID, list[uuid.UUID]]
    handled_by_name: str
    handled_at: str


class NotificationActionService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def execute(
        self, user: User, notification_id: uuid.UUID, action: str, actor: AuditActor
    ) -> ActionResult:
        n = await self.db.scalar(
            select(Notification)
            .where(Notification.id == notification_id, Notification.user_id == user.id)
            .with_for_update()
        )
        if n is None:
            raise AppError(404, "NOTIFICATION_NOT_FOUND", "Không tìm thấy thông báo.")
        allowed = sorted(str(a.get("id")) for a in n.data.get("actions", []))
        spec = ACTIONS.get((n.type, action))
        if action not in allowed or spec is None:  # E5
            raise AppError(
                422,
                "ACTION_NOT_ALLOWED",
                "Hành động này không có trong thông báo.",
                {"action": action, "allowed": allowed},
            )
        state = n.action_state or n.data.get("action_state")
        if state:  # E1
            raise AppError(
                409,
                "ACTION_ALREADY_HANDLED",
                "Thông báo này đã được xử lý.",
                {"action_state": state, "handled_by_name": n.data.get("handled_by_name")},
            )
        if n.expires_at is not None and n.expires_at <= utcnow():  # E3
            raise _expired()
        try:
            entity_id = uuid.UUID(str((n.data.get("entity") or {}).get("id")))
        except ValueError:
            raise _stale() from None
        call = Call(self.db, user, actor, n, entity_id)
        if spec.precheck:
            await spec.precheck(call)  # E2 / E3 before anything is changed
        result = await spec.run(call)
        return await self._record(call, spec.state, result)

    async def _record(self, c: Call, state: str, result: dict[str, Any]) -> ActionResult:
        """BR-11-28: stamp this notification and every same-entity one of the other recipients."""
        now = utcnow()
        name = await Ctx(self.db).user_name(c.user.id)
        stamp = {
            "action_state": state,
            "handled_by": str(c.user.id),
            "handled_by_name": name,
            "handled_at": now.isoformat(),
        }
        peers = select(Notification).where(
            Notification.type == c.n.type,
            Notification.data["entity"]["id"].as_string() == str(c.entity_id),
            Notification.action_state.is_(None),
        )
        if c.n.type == "match_confirm_request":
            # one confirmation per team: only the confirmer's own team is settled
            mine = await self.db.get(MatchParticipant, (c.entity_id, c.user.id))
            team_users = select(MatchParticipant.user_id).where(
                MatchParticipant.match_id == c.entity_id,
                MatchParticipant.team == (mine.team if mine else None),
            )
            peers = peers.where(Notification.user_id.in_(team_users))
        rows = {n.id: n for n in (await self.db.scalars(peers.with_for_update())).all()}
        rows[c.n.id] = c.n
        touched: dict[uuid.UUID, list[uuid.UUID]] = {}
        for n in rows.values():
            n.action_state = state
            n.data = {**n.data, **stamp}
            if n.id == c.n.id and n.read_at is None:
                n.read_at = now
            touched.setdefault(n.user_id, []).append(n.id)
        await self.db.flush()
        return ActionResult(c.n, state, result, touched, name, stamp["handled_at"])
