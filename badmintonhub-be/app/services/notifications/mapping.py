"""Outbox event -> notification drafts (F11 §8.1, MODULES M12 ``NotificationService.on_event``).

Recipients are resolved from the database, not from the event payload, so the publishers stay
untouched. Sprint 6 covers the P0 types that existing events can drive (see ``MAPPERS``); F07
(courts), F09 (feed) and F12 (Pro plans) types come with their modules. ``user_blocks`` does not
exist yet, so BR-11-10 is not applied.
"""

import uuid
from collections.abc import Awaitable, Callable
from datetime import datetime
from typing import Any
from zoneinfo import ZoneInfo

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.permissions import PERMISSIONS, ROLE_LABELS
from app.models import (
    Club,
    ClubInvitation,
    ClubMember,
    ClubMemberRole,
    Device,
    Fund,
    Invite,
    Match,
    MatchGame,
    MatchParticipant,
    OutboxEvent,
    PlayerProfile,
    Session,
    SessionRegistration,
    TierDefinition,
    User,
    Venue,
)
from app.services.notifications.service import Draft
from app.services.notifications.templates import vnd

VN = ZoneInfo("Asia/Ho_Chi_Minh")
OCCUPYING = ("registered", "checked_in")
Mapper = Callable[["Ctx", OutboxEvent], Awaitable[list[Draft]]]
MAPPERS: dict[str, Mapper] = {}


def maps(*event_types: str) -> Callable[[Mapper], Mapper]:
    def deco(fn: Mapper) -> Mapper:
        for t in event_types:
            MAPPERS[t] = fn
        return fn

    return deco


def uid(v: Any) -> uuid.UUID | None:
    return uuid.UUID(str(v)) if v else None


def when(dt: datetime) -> str:
    return dt.astimezone(VN).strftime("%H:%M %d/%m")


def day(iso: str) -> str:
    return datetime.fromisoformat(iso).strftime("%d/%m")


class Ctx:
    """Cached lookups for one event."""

    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self._names: dict[uuid.UUID, str] = {}

    async def user_name(self, user_id: uuid.UUID | None) -> str:
        if user_id is None:
            return "Một thành viên"
        if user_id not in self._names:
            p = await self.db.get(PlayerProfile, user_id)
            u = await self.db.get(User, user_id)
            self._names[user_id] = (
                (p.display_name or p.full_name if p else None)
                or (u.full_name if u else None)
                or "Một thành viên"
            )
        return self._names[user_id]

    async def club(self, club_id: uuid.UUID) -> Club | None:
        return await self.db.get(Club, club_id)

    async def club_name(self, club_id: uuid.UUID) -> str:
        c = await self.club(club_id)
        return c.name if c else "CLB"

    async def session(self, session_id: uuid.UUID) -> Session | None:
        return await self.db.get(Session, session_id)

    async def fund_club(self, fund_id: uuid.UUID) -> uuid.UUID | None:
        return await self.db.scalar(select(Fund.club_id).where(Fund.id == fund_id))

    async def users_with(self, club_id: uuid.UUID, permission: str) -> list[uuid.UUID]:
        """Active members whose role grants ``permission`` (F04 §2.2)."""
        roles = sorted(PERMISSIONS[permission].roles)
        rows = await self.db.scalars(
            select(ClubMember.user_id)
            .join(ClubMemberRole, ClubMemberRole.club_member_id == ClubMember.id)
            .where(
                ClubMember.club_id == club_id,
                ClubMember.status == "active",
                ClubMemberRole.revoked_at.is_(None),
                ClubMemberRole.role.in_(roles),
            )
        )
        return list(dict.fromkeys(rows.all()))

    async def with_roles(self, club_id: uuid.UUID, roles: tuple[str, ...]) -> list[uuid.UUID]:
        rows = await self.db.scalars(
            select(ClubMember.user_id)
            .join(ClubMemberRole, ClubMemberRole.club_member_id == ClubMember.id)
            .where(
                ClubMember.club_id == club_id,
                ClubMember.status == "active",
                ClubMemberRole.revoked_at.is_(None),
                ClubMemberRole.role.in_(roles),
            )
        )
        return list(dict.fromkeys(rows.all()))

    async def members(self, club_id: uuid.UUID) -> list[uuid.UUID]:
        rows = await self.db.scalars(
            select(ClubMember.user_id).where(
                ClubMember.club_id == club_id, ClubMember.status == "active"
            )
        )
        return list(rows.all())

    async def participants(self, match_id: uuid.UUID) -> list[MatchParticipant]:
        rows = await self.db.scalars(
            select(MatchParticipant).where(MatchParticipant.match_id == match_id)
        )
        return list(rows.all())

    async def session_title_of_match(self, m: Match) -> tuple[uuid.UUID | None, str]:
        s = await self.session(m.session_id) if m.session_id else None
        return (s.id if s else None), (s.title if s else "buổi giao lưu")


def _p(**kw: Any) -> dict[str, Any]:
    return kw


# ================================================================= F01 security
@maps("device.registered")
async def device_registered(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    # Only when the account already has another device: the first install is the user themself.
    n = await c.db.scalar(
        select(func.count())
        .select_from(Device)
        .where(Device.user_id == ev.aggregate_id, Device.id != uid(ev.payload["device_id"]))
    )
    return [Draft(ev.aggregate_id, "security_new_login")] if n else []


@maps("auth.logout_all")
async def logout_all(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    return [Draft(ev.aggregate_id, "security_logout_all")]


# ================================================================= F07 booking
async def _booking_params(c: Ctx, ev: OutboxEvent) -> dict[str, Any]:
    from app.models import Court

    items = ev.payload.get("items") or []
    ids = [uid(i["court_id"]) for i in items]
    names = (
        await c.db.scalars(select(Court.name).where(Court.id.in_([i for i in ids if i])))
    ).all()
    nums = sorted(n.removeprefix("Sân ").strip() for n in names)
    courts = "Sân " + " & ".join(nums) if nums else "Sân"
    first = items[0] if items else {}
    a = datetime.fromisoformat(first["start_at"]) if first else utcnow()
    b = datetime.fromisoformat(first["end_at"]) if first else utcnow()
    v = await c.db.get(Venue, uid(ev.payload.get("venue_id")))
    return _p(
        courts=courts,
        time=f"{a.astimezone(VN):%H:%M}–{b.astimezone(VN):%H:%M}",
        day=a.astimezone(VN).strftime("%d/%m"),
        venue=v.name if v else "sân",
        venue_id=ev.payload.get("venue_id"),
        group_id=str(ev.aggregate_id),
    )


@maps("booking.confirmed")
async def booking_confirmed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    # Generated occurrences of a fixed club hold are not news for anybody.
    if ev.payload.get("source") == "court_hold":
        return []
    entity = {"type": "booking", "id": str(ev.aggregate_id)}
    params = await _booking_params(c, ev)
    return [Draft(uid(ev.payload["booked_by"]), "booking_confirmed", params, None, None, entity)]


@maps("booking.expired")
async def booking_expired(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    entity = {"type": "booking", "id": str(ev.aggregate_id)}
    params = await _booking_params(c, ev)
    return [Draft(uid(ev.payload["booked_by"]), "booking_hold_expired", params, None, None, entity)]


# ================================================================= F09 feed
HIDE_REASONS = {
    "spam": "Spam / quảng cáo",
    "harassment": "Quấy rối, xúc phạm",
    "sensitive": "Nội dung nhạy cảm",
    "violence": "Bạo lực",
    "misinformation": "Thông tin sai",
    "other": "Vi phạm quy định CLB",
    "auto_reports": "Đang chờ xem xét vì có nhiều báo cáo",
}
MEDIA_REASONS = {
    "MEDIA_DURATION_EXCEEDED": "quá 60 giây",
    "CONTENT_BLOCKED": "nội dung không phù hợp",
    "MEDIA_UPLOAD_EXPIRED": "tải lên quá hạn",
}


def _ids(v: Any) -> list[uuid.UUID]:
    return [u for u in (uid(x) for x in (v or [])) if u is not None]


@maps("post.created")
async def post_created(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    p = ev.payload
    author, club = uid(p["author_id"]), uid(p["club_id"])
    assert club is not None
    entity = {"type": "post", "id": str(ev.aggregate_id)}
    base = _p(actor=await c.user_name(author), post_id=str(ev.aggregate_id))
    out: list[Draft] = []
    seen: set[uuid.UUID] = {author} if author else set()
    for t in _ids(p.get("tagged")):
        if t not in seen:
            seen.add(t)
            out.append(Draft(t, "post_tagged", base, club, author, entity))
    for m in _ids(p.get("mentioned")):
        if m not in seen:
            seen.add(m)
            out.append(Draft(m, "post_mentioned", base, club, author, entity))
    if p.get("notify_members"):
        params = {**base, "club": await c.club_name(club), "excerpt": p.get("excerpt") or ""}
        for u in await c.members(club):
            if u not in seen:
                out.append(Draft(u, "club_announcement", params, club, author, entity))
    return out


@maps("post.reacted")
async def post_reacted(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    from app.models import Post

    p = ev.payload
    post = await c.db.get(Post, ev.aggregate_id)
    if post is None or post.status != "published":
        return []
    by = uid(p["by"])
    name = await c.user_name(by)
    others = max(0, post.reaction_count - 1)
    who = f"{name} và {others} người khác" if others else name
    return [
        Draft(
            post.author_id,
            "post_reacted",
            _p(who=who, post_id=str(post.id)),
            post.club_id,
            by,
            {"type": "post", "id": str(post.id)},
        )
    ]


@maps("comment.created")
async def comment_created(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    p = ev.payload
    author, club = uid(p["author_id"]), uid(p["club_id"])
    post_author, parent_author = uid(p["post_author_id"]), uid(p.get("parent_author_id"))
    entity = {"type": "post", "id": str(p["post_id"])}
    base = _p(
        actor=await c.user_name(author), post_id=str(p["post_id"]), excerpt=p.get("excerpt") or ""
    )
    out: list[Draft] = []
    seen: set[uuid.UUID] = {author} if author else set()
    if parent_author and parent_author not in seen:
        seen.add(parent_author)
        out.append(Draft(parent_author, "comment_replied", base, club, author, entity))
    if post_author and post_author not in seen:
        seen.add(post_author)
        out.append(Draft(post_author, "post_commented", base, club, author, entity))
    for m in _ids(p.get("mentioned")):
        if m not in seen:
            seen.add(m)
            out.append(Draft(m, "comment_mentioned", base, club, author, entity))
    return out


@maps("media.ready", "media.failed")
async def media_done(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    from app.models import PostMedia

    p = ev.payload
    if p.get("kind") != "video" or p.get("purpose") != "post":
        return []
    m = await c.db.get(PostMedia, ev.aggregate_id)
    if m is None or m.post_id is None:
        return []  # not attached yet: the composer shows the state itself
    ok = ev.event_type == "media.ready"
    params = _p(
        post_id=str(m.post_id),
        reason=MEDIA_REASONS.get(p.get("reason") or "", "lỗi xử lý video"),
    )
    entity = {"type": "post", "id": str(m.post_id)}
    t = "media_ready" if ok else "media_failed"
    return [Draft(m.uploader_id, t, params, m.club_id, None, entity)]


@maps("post.hidden")
async def post_hidden(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    p = ev.payload
    reason = HIDE_REASONS.get(p.get("reason") or "", p.get("reason") or "vi phạm quy định")
    return [
        Draft(
            uid(p["author_id"]),
            "post_hidden",
            _p(post_id=str(ev.aggregate_id), reason=reason),
            uid(p["club_id"]),
            None,
            {"type": "post", "id": str(ev.aggregate_id)},
        )
    ]


@maps("post.pinned")
async def post_pinned(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    p = ev.payload
    by = uid(p["by"])
    return [
        Draft(
            uid(p["author_id"]),
            "post_pinned",
            _p(actor=await c.user_name(by), post_id=str(ev.aggregate_id)),
            uid(p["club_id"]),
            by,
            {"type": "post", "id": str(ev.aggregate_id)},
        )
    ]


@maps("report.created")
async def report_created(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club = uid(ev.payload.get("club_id"))
    if club is None:
        return []  # user reports go to the platform queue (not built yet)
    params = _p(club=await c.club_name(club), club_id=str(club))
    entity = {"type": "club", "id": str(club)}
    return [
        Draft(u, "report_received", params, club, None, entity)
        for u in await c.users_with(club, "feed.moderate")
    ]


# ================================================================= F03 clubs
@maps("club.join_requested")
async def join_requested(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id, who, rid = ev.aggregate_id, uid(ev.payload["user_id"]), ev.payload["request_id"]
    params = _p(
        actor=await c.user_name(who),
        club=await c.club_name(club_id),
        club_id=club_id,
        request_id=rid,
    )
    entity = {"type": "club_join_request", "id": rid}
    return [
        Draft(u, "join_request", params, club_id, who, entity)
        for u in await c.users_with(club_id, "members.approve")
    ]


@maps("club.join_request_decided")
async def join_decided(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    kind = (
        "join_request_approved" if ev.payload["status"] == "approved" else "join_request_rejected"
    )
    params = _p(club=await c.club_name(ev.aggregate_id), club_id=ev.aggregate_id)
    return [Draft(uid(ev.payload["user_id"]), kind, params, ev.aggregate_id)]


@maps("club.invitation_sent")
async def invitation_sent(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    inv = await c.db.get(ClubInvitation, uid(ev.payload["invitation_id"]))
    by = inv.invited_by if inv else None
    params = _p(
        actor=await c.user_name(by),
        club=await c.club_name(ev.aggregate_id),
        invitation_id=ev.payload["invitation_id"],
    )
    entity = {"type": "club_invitation", "id": ev.payload["invitation_id"]}
    return [
        Draft(uid(ev.payload["invitee_id"]), "club_invitation", params, ev.aggregate_id, by, entity)
    ]


@maps("club.invitation_accepted")
async def invitation_accepted(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    inv = await c.db.get(ClubInvitation, uid(ev.payload["invitation_id"]))
    invitee = inv.invitee_id if inv else None
    params = _p(
        actor=await c.user_name(invitee),
        club=await c.club_name(ev.aggregate_id),
        club_id=ev.aggregate_id,
    )
    return [
        Draft(
            uid(ev.payload["invited_by"]),
            "club_invitation_accepted",
            params,
            ev.aggregate_id,
            invitee,
        )
    ]


@maps("club.member_left")
async def member_left(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    who = uid(ev.payload["user_id"])
    params = _p(
        actor=await c.user_name(who),
        club=await c.club_name(ev.aggregate_id),
        club_id=ev.aggregate_id,
    )
    return [
        Draft(u, "member_left", params, ev.aggregate_id, who)
        for u in await c.with_roles(ev.aggregate_id, ("chairman", "treasurer"))
    ]


@maps("club.member_removed")
async def member_removed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    params = _p(club=await c.club_name(ev.aggregate_id))
    return [Draft(uid(ev.payload["user_id"]), "member_removed", params, ev.aggregate_id)]


@maps("permissions.changed")
async def role_changed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    role = ev.payload.get("role")
    if role not in ROLE_LABELS or role == "member":  # a revoke falls back to plain member
        return []
    params = _p(
        role=ROLE_LABELS[role], club=await c.club_name(ev.aggregate_id), club_id=ev.aggregate_id
    )
    return [Draft(uid(ev.payload["user_id"]), "role_granted", params, ev.aggregate_id)]


# ================================================================= F05 sessions
@maps("session.created")
async def session_created(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    s = await c.session(ev.aggregate_id)
    if s is None or s.club_id is None or ev.payload.get("series_id"):
        return []  # a weekly series materialises weeks ahead: do not spam the members
    params = _p(
        club=await c.club_name(s.club_id), title=s.title, when=when(s.start_at), session_id=s.id
    )
    return [
        Draft(u, "session_created", params, s.club_id, s.created_by)
        for u in await c.members(s.club_id)
    ]


@maps("session.registration.changed")
async def registration_changed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    return [*await _guest_registration(c, ev), *await _last_slot(c, ev)]


GUEST_DECISIONS = {
    "session.guest.approve": "guest_registration_approved",
    "session.guest.reject": "guest_registration_rejected",
}


async def _guest_registration(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    """UC-05-05 A2: a guest waiting for approval -> the creator and everyone who may manage the
    roster (with Approve / Reject, F11 UC-11-03); the decision -> the guest."""
    p = ev.payload
    decision = GUEST_DECISIONS.get(str(p.get("action")))
    if p.get("status") != "pending_approval" and decision is None:
        return []
    s = await c.session(ev.aggregate_id)
    reg = await c.db.get(SessionRegistration, uid(p.get("registration_id")))
    if s is None or reg is None or reg.user_id is None:
        return []
    base = _p(title=s.title, when=when(s.start_at), session_id=s.id, registration_id=reg.id)
    if decision is not None:
        outcome = " · đang ở hàng chờ" if reg.status == "waitlisted" else ""
        return [
            Draft(reg.user_id, decision, {**base, "outcome": outcome}, s.club_id, reg.decided_by)
        ]
    if reg.status != "pending_approval":
        return []  # already decided by the time the relay ran
    managers = await c.users_with(s.club_id, "session.roster.manage") if s.club_id else []
    params = {**base, "actor": await c.user_name(reg.user_id)}
    entity = {"type": "session_registration", "id": str(reg.id)}
    return [
        Draft(u, "guest_registration_pending", params, s.club_id, reg.user_id, entity)
        for u in dict.fromkeys([s.created_by, *managers])
    ]


@maps("session.reminder_due")
async def session_reminder(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    """UC-05-11: the job decided it is time; re-check the session at delivery (F11 §9: a
    cancelled or moved session is not reminded for the old time)."""
    s = await c.session(ev.aggregate_id)
    reg = await c.db.get(SessionRegistration, uid(ev.payload.get("registration_id")))
    if s is None or reg is None or reg.user_id is None:
        return []
    if s.status not in ("open", "full", "closed") or reg.status not in OCCUPYING:
        return []
    if s.start_at.isoformat() != ev.payload.get("start_at") or s.start_at <= utcnow():
        return []
    venue = await c.db.get(Venue, s.venue_id) if s.venue_id else None
    params = _p(
        title=s.title,
        when=when(s.start_at),
        venue=f" tại {venue.name}" if venue else "",
        session_id=s.id,
    )
    # BR-05-28: once per (user, session, start time); a moved session is reminded again.
    key = f"session_reminder:{s.id}:{reg.user_id}:{int(s.start_at.timestamp())}"
    return [Draft(reg.user_id, "session_reminder", params, s.club_id, dedupe_key=key)]


async def _last_slot(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    """BR: one ``session_last_slot`` per session, to members who are not registered yet."""
    s = await c.session(ev.aggregate_id)
    if s is None or s.club_id is None or ev.payload.get("status") != "registered":
        return []
    if s.status in ("cancelled", "finished", "settled", "ongoing"):
        return []
    taken = await c.db.scalar(
        select(func.count())
        .select_from(SessionRegistration)
        .where(SessionRegistration.session_id == s.id, SessionRegistration.status.in_(OCCUPYING))
    )
    if int(taken or 0) != s.capacity - 1:
        return []
    registered = set(
        (
            await c.db.scalars(
                select(SessionRegistration.user_id).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.status.in_((*OCCUPYING, "waitlisted", "pending_approval")),
                    SessionRegistration.user_id.is_not(None),
                )
            )
        ).all()
    )
    params = _p(title=s.title, when=when(s.start_at), session_id=s.id)
    return [
        Draft(u, "session_last_slot", params, s.club_id, dedupe_key=f"session_last_slot:{s.id}:{u}")
        for u in await c.members(s.club_id)
        if u not in registered
    ]


@maps("session.waitlist_promoted")
async def waitlist_promoted(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    s = await c.session(ev.aggregate_id)
    if s is None:
        return []
    params = _p(
        title=s.title, when=when(s.start_at), slot_no=ev.payload.get("slot_no"), session_id=s.id
    )
    return [Draft(uid(ev.payload["user_id"]), "waitlist_promoted", params, s.club_id)]


@maps("session.cancelled")
async def session_cancelled(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    s = await c.session(ev.aggregate_id)
    if s is None:
        return []
    reason = ev.payload.get("reason")
    params = _p(
        title=s.title,
        when=when(s.start_at),
        reason=f" Lý do: {reason}." if reason else "",
        session_id=s.id,
    )
    return [
        Draft(u, "session_cancelled", params, s.club_id)
        for u in map(uid, ev.payload["user_ids"])
        if u
    ]


@maps("session.changed")
async def session_changed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    s = await c.session(ev.aggregate_id)
    if s is None:
        return []
    users = await c.db.scalars(
        select(SessionRegistration.user_id).where(
            SessionRegistration.session_id == s.id,
            SessionRegistration.status.in_((*OCCUPYING, "waitlisted")),
            SessionRegistration.user_id.is_not(None),
        )
    )
    soon = (s.start_at - utcnow()).total_seconds() < 6 * 3600  # F11 §8.1: H when < 6 h away
    params = _p(title=s.title, when=when(s.start_at), session_id=s.id)
    return [
        Draft(u, "session_updated", params, s.club_id, priority="high" if soon else "normal")
        for u in dict.fromkeys(users.all())
        if u
    ]


@maps("invite.redeemed")
async def invite_redeemed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    inv = await c.db.get(Invite, ev.aggregate_id)
    if inv is None or inv.target_type != "session" or inv.created_by is None:
        return []
    if ev.payload.get("result") != "registered":
        return []
    s = await c.session(inv.target_id)
    who = uid(ev.payload.get("user_id"))
    if s is None:
        return []
    params = _p(
        actor=await c.user_name(who),
        slot_no=ev.payload.get("slot_no"),
        title=s.title,
        session_id=s.id,
        invite_id=inv.id,
    )
    return [Draft(inv.created_by, "registration_via_invite", params, s.club_id, who)]


# ================================================================= F06 matches
@maps("match.created")
async def match_created(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    m = await c.db.get(Match, ev.aggregate_id)
    if m is None or ev.payload.get("status") not in ("scheduled", "live"):
        return []
    sid, title = await c.session_title_of_match(m)
    if sid is None:
        return []
    params = _p(title=title, session_id=sid)
    return [
        Draft(u, "match_scheduled", params, m.club_id)
        for u in map(uid, ev.payload["user_ids"])
        if u
    ]


@maps("match.finished")
async def match_finished(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    m = await c.db.get(Match, ev.aggregate_id)
    if m is None:
        return []
    score = ", ".join(f"{g['a']}-{g['b']}" for g in ev.payload.get("games", []))
    params = _p(match_id=m.id, score=f"({score})" if score else "")
    return [
        Draft(
            p.user_id,
            "match_confirm_request",
            params,
            m.club_id,
            entity={"type": "match", "id": str(m.id)},
        )
        for p in await c.participants(m.id)
    ]


@maps("match.disputed")
async def match_disputed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    m = await c.db.get(Match, ev.aggregate_id)
    if m is None:
        return []
    by = uid(ev.payload.get("by"))
    return [
        Draft(p.user_id, "match_disputed", _p(match_id=m.id), m.club_id, by)
        for p in await c.participants(m.id)
    ]


@maps("match.voided")
async def match_voided(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    m = await c.db.get(Match, ev.aggregate_id)
    if m is None:
        return []
    elo = ", Elo đã được đảo lại" if ev.payload.get("elo_reversed") else ""
    return [
        Draft(p.user_id, "match_voided", _p(match_id=m.id, elo=elo), m.club_id)
        for p in await c.participants(m.id)
    ]


async def _tier(c: Ctx, code: str | None) -> TierDefinition | None:
    return await c.db.get(TierDefinition, code) if code else None


def signed(n: int) -> str:
    return f"+{n}" if n > 0 else str(n)


@maps("rating.updated")
async def rating_updated(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    p, user = ev.payload, ev.aggregate_id
    club_id = uid(p.get("club_id"))
    tier = await _tier(c, p.get("tier_after"))
    if p.get("reason") == "manual_adjust":
        params = _p(delta=signed(p["delta"]), after=f"{p['after']:,}".replace(",", "."))
        return [Draft(user, "elo_adjusted", params, club_id)]
    if p.get("reason") != "match":
        return []
    match_id = uid(p["match_id"])
    result = ""
    mine = await c.db.scalar(
        select(MatchParticipant.team).where(
            MatchParticipant.match_id == match_id, MatchParticipant.user_id == user
        )
    )
    m = await c.db.get(Match, match_id)
    if m is not None and mine is not None and m.winner_team:
        wins = (
            await c.db.execute(
                select(MatchGame.winner_team, func.count())
                .where(MatchGame.match_id == match_id)
                .group_by(MatchGame.winner_team)
            )
        ).all()
        won = {t: int(n) for t, n in wins}
        mine_n, other_n = won.get(mine, 0), won.get("B" if mine == "A" else "A", 0)
        result = f"{'Thắng' if m.winner_team == mine else 'Thua'} {mine_n}–{other_n} · "
    params = _p(
        match_id=match_id,
        delta=signed(p["delta"]),
        after=f"{p['after']:,}".replace(",", "."),
        tier=tier.name if tier else "",
        result=result,
    )
    return [
        Draft(
            user,
            "match_rating_updated",
            params,
            club_id,
            entity={"type": "match", "id": str(match_id)},
        )
    ]


@maps("rating.tier_changed")
async def tier_changed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    old, new = await _tier(c, ev.payload.get("from")), await _tier(c, ev.payload.get("to"))
    if new is None:
        return []
    up = old is None or new.min_rating > old.min_rating
    return [Draft(ev.aggregate_id, "tier_promoted" if up else "tier_demoted", _p(tier_to=new.name))]


# ================================================================= F08 fund
@maps("fund.dues_issued")
async def dues_issued(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None:
        return []
    p = ev.payload
    params = _p(
        period=p["period"], amount=vnd(p["amount"]), due=day(p["due_date"]), club_id=club_id
    )
    return [Draft(uid(p["user_id"]), "dues_charged", params, club_id)]


@maps("fund.debt_reminder")
async def debt_reminder(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = uid(ev.payload["club_id"])
    if club_id is None:
        return []
    params = _p(debt=vnd(ev.payload["debt"]), club=await c.club_name(club_id), club_id=club_id)
    return [Draft(uid(ev.payload["user_id"]), "dues_reminder", params, club_id)]


@maps("session.settled")
async def session_settled(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    s = await c.session(ev.aggregate_id)
    club_id = uid(ev.payload.get("club_id"))
    if s is None or club_id is None:
        return []
    out: list[Draft] = []
    for ch in ev.payload.get("charges", []):
        if ch.get("amount", 0) > 0 and ch.get("user_id"):
            params = _p(amount=vnd(ch["amount"]), title=s.title, club_id=club_id, session_id=s.id)
            out.append(Draft(uid(ch["user_id"]), "session_fee_charged", params, club_id))
    return out


@maps("fund.topup_matched")
async def topup_matched(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None:
        return []
    p = ev.payload
    params = _p(
        amount=vnd(p["amount"]),
        club=await c.club_name(club_id),
        club_id=club_id,
        intent_id=p["intent_id"],
    )
    return [Draft(uid(p["user_id"]), "topup_received", params, club_id)]


@maps("fund.topup_mismatch")
async def topup_mismatch(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None:
        return []
    p = ev.payload
    params = _p(amount=vnd(p["amount"]), club=await c.club_name(club_id), club_id=club_id)
    users = [uid(p["user_id"]), *await c.users_with(club_id, "fund.payment.confirm")]
    return [Draft(u, "topup_mismatch", params, club_id) for u in dict.fromkeys(users) if u]


@maps("fund.txn_unmatched")
async def txn_unmatched(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None or ev.payload.get("direction") != "in":
        return []
    params = _p(
        amount=vnd(ev.payload["amount"]),
        club=await c.club_name(club_id),
        club_id=club_id,
        fund_id=ev.aggregate_id,
    )
    return [
        Draft(u, "bank_txn_unmatched", params, club_id)
        for u in await c.users_with(club_id, "fund.payment.confirm")
    ]


async def _expense(c: Ctx, ev: OutboxEvent) -> tuple[uuid.UUID, dict[str, Any]] | None:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None:
        return None
    p = ev.payload
    return club_id, _p(
        code=p.get("code", ""),
        amount=vnd(p.get("amount", 0)),
        club_id=club_id,
        expense_id=p["expense_request_id"],
    )


@maps("expense.submitted")
async def expense_submitted(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    got = await _expense(c, ev)
    if got is None:
        return []
    club_id, params = got
    by = uid(ev.payload["requested_by"])
    params["actor"] = await c.user_name(by)
    entity = {"type": "expense_request", "id": ev.payload["expense_request_id"]}
    return [
        Draft(u, "expense_approval_request", params, club_id, by, entity)
        for u in map(uid, ev.payload.get("approver_ids", []))
        if u
    ]


@maps("expense.approved", "expense.rejected", "expense.paid")
async def expense_decided(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    got = await _expense(c, ev)
    if got is None:
        return []
    club_id, params = got
    kind = ev.event_type.split(".")[1]
    actor = uid(ev.payload.get("approver_id") or ev.payload.get("rejected_by"))
    entity = {"type": "expense_request", "id": ev.payload["expense_request_id"]}
    return [
        Draft(uid(ev.payload["requested_by"]), f"expense_{kind}", params, club_id, actor, entity)
    ]


@maps("fund.standing_changed")
async def standing_changed(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    if ev.payload.get("standing") != "restricted":
        return []
    club_id = ev.aggregate_id
    who = uid(ev.payload["user_id"])
    base = _p(debt=vnd(ev.payload.get("debt", 0)), club=await c.club_name(club_id), club_id=club_id)
    out = [Draft(who, "member_restricted", {**base, "subject": "Bạn"}, club_id)]
    name = await c.user_name(who)
    for u in await c.users_with(club_id, "fund.payment.confirm"):
        if u != who:
            out.append(Draft(u, "member_restricted", {**base, "subject": name}, club_id))
    return out


@maps("fund.grace_granted")
async def grace_granted(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None:
        return []
    p = ev.payload
    params = _p(
        debt=vnd(p["covered_amount"]),
        club=await c.club_name(club_id),
        due=day(p["ends_at"]),
        club_id=club_id,
    )
    return [Draft(uid(p["user_id"]), "grace_granted", params, club_id, uid(p.get("guarantor_id")))]


@maps("fund.charge_waived", "fund.refund_recorded")
async def waived_or_refund(c: Ctx, ev: OutboxEvent) -> list[Draft]:
    club_id = await c.fund_club(ev.aggregate_id)
    if club_id is None or not ev.payload.get("amount"):
        return []
    params = _p(amount=vnd(ev.payload["amount"]), club=await c.club_name(club_id), club_id=club_id)
    kind = "charge_waived" if ev.event_type == "fund.charge_waived" else "refund_issued"
    return [Draft(uid(ev.payload["user_id"]), kind, params, club_id)]


async def drafts_for(db: AsyncSession, ev: OutboxEvent) -> list[Draft]:
    fn = MAPPERS.get(ev.event_type)
    return await fn(Ctx(db), ev) if fn else []
