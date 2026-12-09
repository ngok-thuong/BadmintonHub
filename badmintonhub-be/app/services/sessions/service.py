"""SessionService (F05, module M6): create / recurring series, calendar, detail, edit, cancel,
finish, expenses and the settlement preview.

Registrations, waitlist and check-in live in ``registrations.py``; the slot primitives in
``slots.py``. Fund holds (BR-05-20…22) and the real settlement need LedgerService (Sprint 4).
"""

import uuid
from collections import Counter
from collections.abc import Sequence
from datetime import date, datetime, time, timedelta
from typing import Any, Literal

from sqlalchemy import and_, delete, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.core.events import publish
from app.models import (
    Club,
    ClubFinancePolicy,
    ClubMember,
    Court,
    Session,
    SessionCourt,
    SessionExpense,
    SessionRegistration,
    SessionSeries,
    Venue,
)
from app.schemas.session import (
    CourtBrief,
    ExpenseIn,
    ExpenseOut,
    ExpensesPut,
    SessionCreate,
    SessionDetailOut,
    SessionOut,
    SessionPatch,
    SettlementPreviewOut,
    VenueBrief,
)
from app.services.fund.holds import sync_session_hold
from app.services.invites.codes import (
    create_session_invite,
    expire_target_invites,
    revoke_target_invites,
    sync_session_invites,
)
from app.services.rating.service import RatingService
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import MemberContext, PermissionService, permission_denied
from app.services.sessions import slots
from app.services.sessions.rules import (
    DEFAULT_CANCEL_FREE_HOURS,
    DEFAULT_CLOSE_BEFORE,
    LOCKED_STATUSES,
    MATERIALIZE_DAYS,
    MAX_CAPACITY,
    MAX_DURATION,
    MAX_RANGE_DAYS,
    VN_TZ,
    at_local,
    effective_status,
    estimate_court_cost,
    local_date,
    occurrences,
    parse_rrule,
    per_head,
)
from app.services.sessions.views import registration_out

# ◐ cells of F04 §2.2: roles that act on every session of the club; everyone else only on the
# sessions they created (session.update / cancel / invite).
SESSION_MANAGER_ROLES = ("chairman", "pro_committee")

_TEMPLATE_FIELDS = (
    "title",
    "capacity",
    "audience",
    "elo_min",
    "elo_max",
    "allow_waitlist",
    "waitlist_max",
    "guests_need_approval",
    "shuttle_type",
    "fund_subsidy",
    "cost_split",
    "fixed_fee",
    "cancel_free_hours",
    "ranked_default",
    "event_types",
    "notes",
)


def session_not_found() -> AppError:
    return AppError(404, "SESSION_NOT_FOUND", "Không tìm thấy buổi.")


def session_locked(status: str) -> AppError:
    return AppError(
        409,
        "SESSION_LOCKED",
        "Buổi đã bắt đầu, kết thúc hoặc đã huỷ nên không sửa được.",
        {"status": status},
    )


def club_id_of(s: Session) -> uuid.UUID:
    if s.club_id is None:  # free games (club_id NULL) are display-only in P0 (BR-05-27)
        raise session_not_found()
    return s.club_id


def require_own(ctx: MemberContext, s: Session, key: str) -> None:
    ctx.require(key)
    if ctx.role not in SESSION_MANAGER_ROLES and s.created_by != ctx.user_id:
        raise permission_denied(key, "Bạn chỉ thao tác được trên buổi do mình tạo.")


def eff_status(s: Session, holders: int, now: datetime) -> str:
    return effective_status(
        s.status,
        holders=holders,
        capacity=s.capacity,
        start_at=s.start_at,
        end_at=s.end_at,
        closes_at=s.registration_closes_at,
        now=now,
    )


def date_window(
    from_: date | None, to: date | None, today: date | None = None
) -> tuple[datetime, datetime]:
    """Inclusive local dates → [start, end) in UTC. Default: the current week (Mon–Sun)."""
    today = today or local_date(utcnow())
    if from_ is None and to is None:
        from_ = today - timedelta(days=today.weekday())
        to = from_ + timedelta(days=6)
    elif from_ is None:
        assert to is not None
        from_ = to - timedelta(days=6)
    elif to is None:
        to = from_ + timedelta(days=6)
    if to < from_:
        raise validation_error("to", "to phải sau from")
    if (to - from_).days + 1 > MAX_RANGE_DAYS:
        raise AppError(
            400,
            "RANGE_TOO_LARGE",
            f"Khoảng thời gian tối đa {MAX_RANGE_DAYS} ngày.",
            {"max_days": MAX_RANGE_DAYS},
        )
    return at_local(from_, time(0)), at_local(to + timedelta(days=1), time(0))


class SessionService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)

    # ------------------------------------------------------------------ access
    async def get(self, session_id: uuid.UUID, *, lock: bool = False) -> Session:
        s = await (
            slots.lock_session(self.db, session_id) if lock else self.db.get(Session, session_id)
        )
        if s is None:
            raise session_not_found()
        return s

    async def context(self, s: Session, user_id: uuid.UUID) -> MemberContext:
        return await self.perms.context(club_id_of(s), user_id)

    async def my_registration(
        self, session_id: uuid.UUID, user_id: uuid.UUID
    ) -> SessionRegistration | None:
        return await self.db.scalar(
            select(SessionRegistration).where(
                SessionRegistration.session_id == session_id,
                SessionRegistration.user_id == user_id,
                SessionRegistration.status != "cancelled",
            )
        )

    async def ensure_visible(self, s: Session, ctx: MemberContext) -> None:
        """UC-05-04 E1/E2: drafts only for their author/admins; members-only sessions only
        for members or people already on the roster."""
        if s.status == "draft" and s.created_by != ctx.user_id and not ctx.is_admin:
            raise session_not_found()
        if ctx.is_member or s.audience != "club_members":
            return
        if await self.my_registration(s.id, ctx.user_id) is not None:
            return
        raise AppError(403, "SESSION_MEMBERS_ONLY", "Buổi này chỉ dành cho thành viên CLB.")

    async def viewable(
        self, session_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> tuple[Session, MemberContext]:
        s = await self.get(session_id, lock=lock)
        ctx = await self.context(s, user_id)
        await self.ensure_visible(s, ctx)
        return s, ctx

    async def cancel_free_hours(self, s: Session) -> int:
        if s.cancel_free_hours is not None:
            return s.cancel_free_hours
        if s.club_id is None:
            return DEFAULT_CANCEL_FREE_HOURS
        h = await self.db.scalar(
            select(ClubFinancePolicy.cancel_free_hours).where(
                ClubFinancePolicy.club_id == s.club_id
            )
        )
        return int(h) if h is not None else DEFAULT_CANCEL_FREE_HOURS

    # -------------------------------------------------------------- validation
    @staticmethod
    def _check_times(start: datetime, end: datetime, now: datetime) -> None:
        if end <= start or end - start > MAX_DURATION or start <= now:
            raise AppError(
                422,
                "INVALID_TIME_RANGE",
                "Giờ kết thúc phải sau giờ bắt đầu, buổi dài tối đa 6 giờ và chưa diễn ra.",
            )

    @staticmethod
    def _check_closes(closes: datetime, start: datetime) -> None:
        if closes > start:  # BR-05-05
            raise validation_error("registration_closes_at", "Hạn đăng ký phải trước giờ bắt đầu.")

    @staticmethod
    def _check_capacity(capacity: int, courts: int) -> None:
        if not 2 * courts <= capacity <= MAX_CAPACITY:  # BR-05-03
            raise validation_error(
                "capacity", f"Số slot từ {2 * courts} (2 người/sân) đến {MAX_CAPACITY}."
            )

    @staticmethod
    def _check_money(cost_split: str, fixed_fee: int | None, subsidy: int, total: int) -> None:
        if cost_split == "fixed" and fixed_fee is None:
            raise validation_error("fixed_fee", "Cần nhập phí cố định mỗi người.")
        if subsidy > total:
            raise AppError(
                422,
                "INVALID_AMOUNT",
                "Quỹ bù không được lớn hơn tổng chi phí.",
                {"fund_subsidy": subsidy, "total": total},
            )

    async def _check_courts(
        self, venue_id: uuid.UUID, court_ids: Sequence[uuid.UUID]
    ) -> list[Court]:
        if await self.db.get(Venue, venue_id) is None:
            raise validation_error("venue_id", "Không tìm thấy sân.")
        ids = list(dict.fromkeys(court_ids))
        courts = list(
            (
                await self.db.scalars(
                    select(Court).where(
                        Court.id.in_(ids), Court.venue_id == venue_id, Court.active.is_(True)
                    )
                )
            ).all()
        )
        if len(courts) != len(ids):
            raise validation_error("court_ids", "Sân con không thuộc sân đã chọn.")
        return courts

    # ------------------------------------------------------------------ create
    async def create(
        self, club_id: uuid.UUID, user_id: uuid.UUID, body: SessionCreate, actor: AuditActor
    ) -> Session:
        ctx = await self.perms.context(club_id, user_id)
        ctx.require("session.create")
        now = utcnow()
        start, end = body.start_at, body.end_at
        self._check_times(start, end, now)
        closes = body.registration_closes_at or start - DEFAULT_CLOSE_BEFORE
        self._check_closes(closes, start)
        courts = await self._check_courts(body.venue_id, body.court_ids)
        self._check_capacity(body.capacity, len(courts))
        bookings = None
        if body.booking_ids:  # F07 UC-07-04: session created from held court slots
            from app.services.venues.booking import BookingService

            if body.rrule:
                raise validation_error("booking_ids", "Buổi lặp chưa tạo được từ giữ chỗ.")
            bookings = await BookingService(self.db).attach_to_session(
                body.booking_ids, user_id, club_id, body.venue_id, start, end
            )
            missing = {b.court_id for b in bookings} - {c.id for c in courts}
            if missing:
                raise validation_error("court_ids", "Phải gồm các sân đã giữ chỗ.")
        total = sum(e.amount for e in body.expenses)
        self._check_money(body.cost_split, body.fixed_fee, body.fund_subsidy, total)
        fields: dict[str, Any] = {k: getattr(body, k) for k in _TEMPLATE_FIELDS}
        fields["venue_id"] = body.venue_id
        court_ids = [c.id for c in courts]
        series: SessionSeries | None = None
        if body.rrule:
            dtstart = local_date(start)
            rule = parse_rrule(body.rrule, dtstart)
            template = {
                **{k: v for k, v in fields.items() if k != "venue_id"},
                "venue_id": str(body.venue_id),
                "court_ids": [str(c) for c in court_ids],
                "expenses": [e.model_dump() for e in body.expenses],
                "dtstart": dtstart.isoformat(),
                "start_time": start.astimezone(VN_TZ).time().isoformat(),
                "duration_s": int((end - start).total_seconds()),
                "close_before_s": int((start - closes).total_seconds()),
            }
            series = SessionSeries(
                club_id=club_id,
                rrule=body.rrule.strip().upper(),
                template=template,
                until=rule.until,
                exdates=[],
                created_by=user_id,
            )
            self.db.add(series)
            await self.db.flush()
            horizon = max(dtstart, local_date(now)) + timedelta(days=MATERIALIZE_DAYS - 1)
            created = await self.materialize(series, horizon, now=now)
            if not created or created[0].occurrence_date != dtstart:
                raise AppError(
                    422, "RRULE_INVALID", "Ngày bắt đầu phải là một ngày lặp của quy tắc."
                )
            first = created[0]
        else:
            first = await self._create_one(
                club_id,
                user_id,
                fields,
                start=start,
                end=end,
                closes=closes,
                court_ids=court_ids,
                expenses=body.expenses,
                strict_hold=True,
            )
            if bookings:
                from app.services.venues.booking import BookingService

                await BookingService(self.db).link_session(bookings, first.id, club_id)
        await AuditService(self.db).record(
            club_id,
            actor,
            "session.create",
            "session",
            first.id,
            None,
            {
                "title": first.title,
                "start_at": first.start_at,
                "capacity": first.capacity,
                "series_id": series.id if series else None,
                "rrule": series.rrule if series else None,
            },
        )
        return first

    async def _create_one(
        self,
        club_id: uuid.UUID,
        created_by: uuid.UUID,
        fields: dict[str, Any],
        *,
        start: datetime,
        end: datetime,
        closes: datetime,
        court_ids: Sequence[uuid.UUID],
        expenses: Sequence[ExpenseIn],
        series_id: uuid.UUID | None = None,
        strict_hold: bool = False,
    ) -> Session:
        s = Session(
            club_id=club_id,
            series_id=series_id,
            occurrence_date=local_date(start),
            created_by=created_by,
            start_at=start,
            end_at=end,
            registration_closes_at=closes,
            status="open",
            version=1,
            **fields,
        )
        self.db.add(s)
        await self.db.flush()
        for cid in court_ids:
            self.db.add(SessionCourt(session_id=s.id, court_id=cid))
        for e in expenses:
            self.db.add(
                SessionExpense(session_id=s.id, category=e.category, label=e.label, amount=e.amount)
            )
        await self.db.flush()
        # BR-10-04: every session gets its own code.
        await create_session_invite(self.db, s, created_by)
        # BR-05-20…22: hold Σ expenses; a one-off session fails with FUND_INSUFFICIENT_AVAILABLE,
        # occurrences generated ahead for a series just go without a hold.
        await sync_session_hold(self.db, s, sum(e.amount for e in expenses), strict=strict_hold)
        publish(
            self.db,
            "session.created",
            "session",
            s.id,
            {
                "club_id": str(club_id),
                "start_at": start.isoformat(),
                "series_id": str(series_id) if series_id else None,
            },
        )
        return s

    async def materialize(
        self, series: SessionSeries, horizon: date, *, now: datetime | None = None
    ) -> list[Session]:
        """Creates the missing occurrences of a weekly series up to ``horizon`` (BR-05-04).
        Idempotent: skips existing days, ``exdates`` and anything before
        ``materialized_until``."""
        now = now or utcnow()
        t = series.template
        dtstart = date.fromisoformat(t["dtstart"])
        rule = parse_rrule(series.rrule, dtstart)
        existing = set(
            (
                await self.db.scalars(
                    select(Session.occurrence_date).where(Session.series_id == series.id)
                )
            ).all()
        )
        skip = set(series.exdates or []) | existing
        court_ids = list(
            (
                await self.db.scalars(
                    select(Court.id).where(Court.id.in_([uuid.UUID(c) for c in t["court_ids"]]))
                )
            ).all()
        )
        expenses = [ExpenseIn(**e) for e in t.get("expenses", [])]
        fields = {k: t.get(k) for k in _TEMPLATE_FIELDS}
        fields["venue_id"] = uuid.UUID(t["venue_id"]) if t.get("venue_id") else None
        start_time = time.fromisoformat(t["start_time"])
        created: list[Session] = []
        for d in occurrences(rule, dtstart, until=horizon):
            if d in skip or (series.materialized_until and d <= series.materialized_until):
                continue
            start = at_local(d, start_time)
            if start <= now or not court_ids:
                continue
            created.append(
                await self._create_one(
                    series.club_id,
                    series.created_by,
                    dict(fields),
                    start=start,
                    end=start + timedelta(seconds=int(t["duration_s"])),
                    closes=start - timedelta(seconds=int(t["close_before_s"])),
                    court_ids=court_ids,
                    expenses=expenses,
                    series_id=series.id,
                )
            )
        if series.materialized_until is None or horizon > series.materialized_until:
            series.materialized_until = horizon
        await self.db.flush()
        return created

    # ---------------------------------------------------------------- read side
    async def build(
        self, sessions: Sequence[Session], viewer_id: uuid.UUID, *, now: datetime | None = None
    ) -> list[SessionOut]:
        now = now or utcnow()
        if not sessions:
            return []
        ids = [s.id for s in sessions]
        counts: dict[uuid.UUID, Counter[str]] = {i: Counter() for i in ids}
        for sid, st, n in (
            await self.db.execute(
                select(SessionRegistration.session_id, SessionRegistration.status, func.count())
                .where(SessionRegistration.session_id.in_(ids))
                .group_by(SessionRegistration.session_id, SessionRegistration.status)
            )
        ).all():
            counts[sid][st] = int(n)
        totals = {
            sid: int(t)
            for sid, t in (
                await self.db.execute(
                    select(SessionExpense.session_id, func.sum(SessionExpense.amount))
                    .where(SessionExpense.session_id.in_(ids))
                    .group_by(SessionExpense.session_id)
                )
            ).all()
        }
        venue_ids = {s.venue_id for s in sessions if s.venue_id}
        venues = {
            v.id: v
            for v in (await self.db.scalars(select(Venue).where(Venue.id.in_(venue_ids)))).all()
        }
        courts: dict[uuid.UUID, list[CourtBrief]] = {i: [] for i in ids}
        for sid, cid, name in (
            await self.db.execute(
                select(SessionCourt.session_id, Court.id, Court.name)
                .join(Court, Court.id == SessionCourt.court_id)
                .where(SessionCourt.session_id.in_(ids))
            )
        ).all():
            courts[sid].append(CourtBrief(id=cid, name=name))
        club_ids = {s.club_id for s in sessions if s.club_id}
        clubs = dict(
            (await self.db.execute(select(Club.id, Club.name).where(Club.id.in_(club_ids)))).all()
        )
        policy = dict(
            (
                await self.db.execute(
                    select(ClubFinancePolicy.club_id, ClubFinancePolicy.cancel_free_hours).where(
                        ClubFinancePolicy.club_id.in_(club_ids)
                    )
                )
            ).all()
        )
        mine = {
            r.session_id: r
            for r in (
                await self.db.scalars(
                    select(SessionRegistration).where(
                        SessionRegistration.session_id.in_(ids),
                        SessionRegistration.user_id == viewer_id,
                        SessionRegistration.status != "cancelled",
                    )
                )
            ).all()
        }
        out: list[SessionOut] = []
        for s in sessions:
            c = counts[s.id]
            held = c["registered"] + c["checked_in"]
            v = venues.get(s.venue_id) if s.venue_id else None
            hours = s.cancel_free_hours
            if hours is None:
                hours = int(policy.get(s.club_id, DEFAULT_CANCEL_FREE_HOURS)) if s.club_id else 4
            total = totals.get(s.id, 0)
            cs = sorted(courts[s.id], key=lambda x: (len(x.name), x.name))
            mreg = mine.get(s.id)
            out.append(
                SessionOut(
                    id=s.id,
                    club_id=s.club_id,
                    club_name=clubs.get(s.club_id) if s.club_id else None,
                    series_id=s.series_id,
                    occurrence_date=s.occurrence_date,
                    created_by=s.created_by,
                    title=s.title,
                    venue=VenueBrief(
                        id=v.id, name=v.name, address=v.address, district_code=v.district_code
                    )
                    if v
                    else None,
                    courts=cs,
                    start_at=s.start_at,
                    end_at=s.end_at,
                    capacity=s.capacity,
                    audience=s.audience,
                    elo_min=s.elo_min,
                    elo_max=s.elo_max,
                    allow_waitlist=s.allow_waitlist,
                    waitlist_max=s.waitlist_max,
                    guests_need_approval=s.guests_need_approval,
                    shuttle_type=s.shuttle_type,
                    fund_subsidy=s.fund_subsidy,
                    cost_split=s.cost_split,
                    fixed_fee=s.fixed_fee,
                    registration_closes_at=s.registration_closes_at,
                    cancel_free_hours=hours,
                    cancel_free_until=s.start_at - timedelta(hours=hours),
                    status=eff_status(s, held, now),
                    cancel_reason=s.cancel_reason,
                    ranked_default=s.ranked_default,
                    event_types=list(s.event_types or []),
                    notes=s.notes,
                    version=s.version,
                    registered_count=held,
                    checked_in_count=c["checked_in"],
                    waitlist_count=c["waitlisted"],
                    pending_count=c["pending_approval"],
                    slots_left=max(0, s.capacity - held),
                    expenses_total=total,
                    est_fee_per_head=self._estimate(s, total, v, len(cs)),
                    my_registration=await registration_out(self.db, mreg) if mreg else None,
                )
            )
        return out

    @staticmethod
    def _estimate(s: Session, total: int, v: Venue | None, n_courts: int) -> int | None:
        """BR-05-23 before settlement: per capacity, from the expenses or (none entered yet)
        from the venue's CANON prices."""
        if s.cost_split == "fixed":
            return s.fixed_fee
        if total <= 0:
            if v is None:
                return None
            court = estimate_court_cost(
                start_at=s.start_at,
                end_at=s.end_at,
                courts=n_courts,
                price_regular=v.price_regular,
                price_peak=v.price_peak,
                peak=(v.open_hours or {}).get("peak"),
            )
            if court is None:
                return None
            total = court
        return per_head(total, min(s.fund_subsidy, total), s.capacity)[0]

    async def detail(self, session_id: uuid.UUID, user_id: uuid.UUID) -> SessionDetailOut:
        s, _ = await self.viewable(session_id, user_id)
        return await self.detail_of(s, user_id)

    async def detail_of(self, s: Session, user_id: uuid.UUID) -> SessionDetailOut:
        out = (await self.build([s], user_id))[0]
        items = await self._expenses(s.id)
        return SessionDetailOut(**out.model_dump(), expenses=items)

    async def _expenses(self, session_id: uuid.UUID) -> list[ExpenseOut]:
        rows = (
            await self.db.scalars(
                select(SessionExpense)
                .where(SessionExpense.session_id == session_id)
                .order_by(SessionExpense.created_at, SessionExpense.id)
            )
        ).all()
        return [
            ExpenseOut(id=e.id, category=e.category, label=e.label, amount=e.amount) for e in rows
        ]

    async def list_club(
        self, club_id: uuid.UUID, user_id: uuid.UUID, from_: date | None, to: date | None
    ) -> list[SessionOut]:
        ctx = await self.perms.context(club_id, user_id)
        ctx.require("session.view")
        lo, hi = date_window(from_, to)
        q = select(Session).where(
            Session.club_id == club_id, Session.start_at >= lo, Session.start_at < hi
        )
        if not ctx.is_member:
            q = q.where(Session.audience != "club_members", Session.status != "draft")
        elif not ctx.is_admin:
            q = q.where(or_(Session.status != "draft", Session.created_by == user_id))
        rows = (await self.db.scalars(q.order_by(Session.start_at, Session.id))).all()
        return await self.build(rows, user_id)

    async def list_me(
        self,
        user_id: uuid.UUID,
        from_: date | None,
        to: date | None,
        *,
        filter_: Literal["all", "registered", "available"] = "all",
        club_id: uuid.UUID | None = None,
    ) -> list[SessionOut]:
        """BR-05-01: my clubs' sessions + open games whose Elo range contains my rating
        (+ sessions I am on the roster of)."""
        lo, hi = date_window(from_, to)
        my_clubs = select(ClubMember.club_id).where(
            ClubMember.user_id == user_id, ClubMember.status == "active"
        )
        my_regs = select(SessionRegistration.session_id).where(
            SessionRegistration.user_id == user_id, SessionRegistration.status != "cancelled"
        )
        pr = await RatingService(self.db).current_rating(user_id)
        open_game = [Session.audience != "club_members", Session.status.in_(("open", "full"))]
        if pr is None:
            open_game += [Session.elo_min.is_(None), Session.elo_max.is_(None)]
        else:
            open_game += [
                or_(Session.elo_min.is_(None), Session.elo_min <= pr.rating),
                or_(Session.elo_max.is_(None), Session.elo_max >= pr.rating),
            ]
        q = select(Session).where(
            Session.start_at >= lo,
            Session.start_at < hi,
            Session.status != "draft",
            or_(Session.club_id.in_(my_clubs), Session.id.in_(my_regs), and_(*open_game)),
        )
        if club_id is not None:
            q = q.where(Session.club_id == club_id)
        rows = (await self.db.scalars(q.order_by(Session.start_at, Session.id))).all()
        out = await self.build(rows, user_id)
        if filter_ == "registered":
            out = [
                o
                for o in out
                if o.my_registration is not None
                and o.my_registration.status in ("registered", "checked_in", "waitlisted")
            ]
        elif filter_ == "available":
            out = [o for o in out if o.status == "open" and o.slots_left > 0]
        return out

    # ------------------------------------------------------------------ update
    async def update(
        self,
        session_id: uuid.UUID,
        user_id: uuid.UUID,
        body: SessionPatch,
        actor: AuditActor,
        *,
        if_match: int | None = None,
    ) -> Session:
        s = await self.get(session_id, lock=True)
        ctx = await self.context(s, user_id)
        require_own(ctx, s, "session.update")
        if if_match is not None and if_match != s.version:
            raise AppError(
                409,
                "VERSION_CONFLICT",
                "Buổi vừa được người khác sửa. Hãy tải lại.",
                {"version": s.version},
            )
        now = utcnow()
        held = await slots.holders(self.db, s.id)
        eff = eff_status(s, held, now)
        if eff in LOCKED_STATUSES:
            raise session_locked(eff)
        ch = body.model_dump(exclude_unset=True)
        nullable = {"elo_min", "elo_max", "shuttle_type", "fixed_fee", "notes"}
        for k, v in list(ch.items()):
            if v is None and k not in nullable and k != "cancel_free_hours":
                ch.pop(k)
        before = {k: getattr(s, k) for k in ch if k != "court_ids" and hasattr(s, k)}
        start = ch.get("start_at", s.start_at)
        end = ch.get("end_at", s.end_at)
        if "start_at" in ch or "end_at" in ch:
            self._check_times(start, end, now)
        closes = ch.get("registration_closes_at", s.registration_closes_at)
        if "start_at" in ch and "registration_closes_at" not in ch and s.registration_closes_at:
            closes = start - (s.start_at - s.registration_closes_at)  # keep the offset
        if closes is not None:
            self._check_closes(closes, start)
        venue_id = ch.get("venue_id", s.venue_id)
        court_ids: list[uuid.UUID] | None = ch.get("court_ids")
        if "venue_id" in ch and court_ids is None:
            raise validation_error("court_ids", "Đổi sân thì phải chọn lại sân con.")
        if court_ids is not None:
            if venue_id is None:
                raise validation_error("venue_id", "Chưa chọn sân.")
            n_courts = len(await self._check_courts(venue_id, court_ids))
        else:
            n_courts = len(
                (
                    await self.db.scalars(
                        select(SessionCourt.court_id).where(SessionCourt.session_id == s.id)
                    )
                ).all()
            )
        capacity = ch.get("capacity", s.capacity)
        self._check_capacity(capacity, max(n_courts, 1))
        if capacity < held:
            raise AppError(
                409,
                "CAPACITY_BELOW_REGISTERED",
                f"Đã có {held} người giữ slot, không thể giảm xuống {capacity}.",
                {"registered": held, "capacity": capacity},
            )
        lo, hi = ch.get("elo_min", s.elo_min), ch.get("elo_max", s.elo_max)
        if lo is not None and hi is not None and lo > hi:
            raise validation_error("elo_min", "elo_min phải nhỏ hơn hoặc bằng elo_max")
        total = int(
            await self.db.scalar(
                select(func.coalesce(func.sum(SessionExpense.amount), 0)).where(
                    SessionExpense.session_id == s.id
                )
            )
            or 0
        )
        self._check_money(
            ch.get("cost_split", s.cost_split), ch.get("fixed_fee", s.fixed_fee), 0, total
        )
        for k, v in ch.items():
            if k != "court_ids":
                setattr(s, k, v)
        s.registration_closes_at = closes
        if court_ids is not None:
            await self.db.execute(delete(SessionCourt).where(SessionCourt.session_id == s.id))
            for cid in dict.fromkeys(court_ids):
                self.db.add(SessionCourt(session_id=s.id, court_id=cid))
        s.version += 1
        await self.db.flush()
        await sync_session_invites(self.db, s)
        await slots.promote(self.db, s, now)  # more capacity → fill from the waitlist
        await slots.refresh_status(self.db, s)
        if {"start_at", "end_at", "venue_id", "court_ids"} & ch.keys():
            # UC-05-03 step 3 → F11 session_changed; opens the 24 h free-cancel window (BR-05-15).
            s.changed_at = now
            publish(self.db, "session.changed", "session", s.id, {"fields": sorted(ch)})
        await AuditService(self.db).record(
            club_id_of(s),
            actor,
            "session.update",
            "session",
            s.id,
            before,
            {k: v for k, v in ch.items()},
        )
        return s

    async def cancel(
        self, session_id: uuid.UUID, user_id: uuid.UUID, reason: str, actor: AuditActor
    ) -> Session:
        s = await self.get(session_id, lock=True)
        ctx = await self.context(s, user_id)
        require_own(ctx, s, "session.cancel")
        now = utcnow()
        eff = eff_status(s, await slots.holders(self.db, s.id), now)
        if eff in LOCKED_STATUSES:
            raise session_locked(eff)
        regs = (
            await self.db.scalars(
                select(SessionRegistration).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.status != "cancelled",
                )
            )
        ).all()
        for r in regs:
            r.status, r.cancelled_at, r.cancel_fee_waived = "cancelled", now, True
            r.cancelled_by, r.cancel_reason, r.waitlist_pos = user_id, reason, None
        before_status = s.status
        s.status, s.cancel_reason = "cancelled", reason
        s.version += 1
        await self.db.flush()
        await revoke_target_invites(self.db, "session", s.id)
        await sync_session_hold(self.db, s, 0)  # BR-05-20 / EC-06
        from app.services.venues.booking import BookingService

        await BookingService(self.db).release_session(s.id, user_id)  # F07 BR-07-14
        await AuditService(self.db).record(
            club_id_of(s),
            actor,
            "session.cancel",
            "session",
            s.id,
            {"status": before_status},
            {"status": "cancelled", "reason": reason, "registrations_cancelled": len(regs)},
        )
        publish(
            self.db,
            "session.cancelled",
            "session",
            s.id,
            {"reason": reason, "user_ids": [str(r.user_id) for r in regs if r.user_id]},
        )
        return s

    async def finish(self, session_id: uuid.UUID, user_id: uuid.UUID) -> Session:
        s = await self.get(session_id, lock=True)
        ctx = await self.context(s, user_id)
        require_own(ctx, s, "session.update")
        now = utcnow()
        eff = eff_status(s, await slots.holders(self.db, s.id), now)
        if eff not in ("ongoing", "finished") or s.status in ("finished", "settled"):
            raise AppError(409, "SESSION_NOT_ONGOING", "Buổi chưa diễn ra hoặc đã kết thúc.")
        await self.mark_finished(s, now)
        return s

    async def mark_finished(self, s: Session, now: datetime) -> int:
        """finished + BR-05-26 no_show for everyone still ``registered``. Returns no-shows."""
        s.status = "finished"
        s.version += 1
        regs = (
            await self.db.scalars(
                select(SessionRegistration).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.status == "registered",
                )
            )
        ).all()
        for r in regs:
            r.status = "no_show"
        # Waitlist / pending requests never got a slot: close them, no fee.
        for r in (
            await self.db.scalars(
                select(SessionRegistration).where(
                    SessionRegistration.session_id == s.id,
                    SessionRegistration.status.in_(("waitlisted", "pending_approval")),
                )
            )
        ).all():
            r.status, r.cancelled_at, r.cancel_fee_waived, r.waitlist_pos = (
                "cancelled",
                now,
                True,
                None,
            )
        await self.db.flush()
        await expire_target_invites(self.db, s.id)
        publish(self.db, "session.finished", "session", s.id, {"no_show": len(regs)})
        return len(regs)

    # ---------------------------------------------------------------- expenses
    async def put_expenses(
        self, session_id: uuid.UUID, user_id: uuid.UUID, body: ExpensesPut, actor: AuditActor
    ) -> SettlementPreviewOut:
        s = await self.get(session_id, lock=True)
        ctx = await self.context(s, user_id)
        ctx.require("session.cost.edit")
        if s.status == "settled":
            raise AppError(409, "SESSION_ALREADY_SETTLED", "Buổi đã tất toán.")
        if s.status == "cancelled":
            raise session_locked("cancelled")
        if body.version is not None and body.version != s.version:
            raise AppError(
                409,
                "VERSION_CONFLICT",
                "Chi phí vừa được người khác sửa. Hãy tải lại.",
                {"version": s.version},
            )
        total = sum(i.amount for i in body.items)
        cost_split = body.cost_split or s.cost_split
        fixed_fee = body.fixed_fee if body.fixed_fee is not None else s.fixed_fee
        self._check_money(cost_split, fixed_fee, body.fund_subsidy, total)
        before = {"total": await self._total(s.id), "fund_subsidy": s.fund_subsidy}
        await self.db.execute(delete(SessionExpense).where(SessionExpense.session_id == s.id))
        for i in body.items:
            self.db.add(
                SessionExpense(session_id=s.id, category=i.category, label=i.label, amount=i.amount)
            )
        s.fund_subsidy, s.cost_split, s.fixed_fee = body.fund_subsidy, cost_split, fixed_fee
        s.version += 1
        await self.db.flush()
        await sync_session_hold(self.db, s, total)  # BR-05-21/22
        await AuditService(self.db).record(
            club_id_of(s),
            actor,
            "session.expenses.update",
            "session",
            s.id,
            before,
            {"total": total, "fund_subsidy": body.fund_subsidy, "cost_split": cost_split},
        )
        prev = await self._preview(s)
        publish(
            self.db,
            "session.expenses_updated",
            "session",
            s.id,
            {"total": prev.total, "per_head_est": prev.per_head},
        )
        return prev

    async def _total(self, session_id: uuid.UUID) -> int:
        return int(
            await self.db.scalar(
                select(func.coalesce(func.sum(SessionExpense.amount), 0)).where(
                    SessionExpense.session_id == session_id
                )
            )
            or 0
        )

    async def preview(self, session_id: uuid.UUID, user_id: uuid.UUID) -> SettlementPreviewOut:
        s, _ = await self.viewable(session_id, user_id)
        return await self._preview(s)

    async def _preview(self, s: Session) -> SettlementPreviewOut:
        """BR-05-23 / UC-05-09: before anyone checked in, the count is the capacity (estimate);
        afterwards the chargeable people of ``cost_split``."""
        items = await self._expenses(s.id)
        total = sum(i.amount for i in items)
        subsidy = s.fund_subsidy
        c = await slots.status_counts(self.db, s.id)
        eff = eff_status(s, c["registered"] + c["checked_in"], utcnow())
        actual = eff in ("ongoing", "finished", "settled") or c["checked_in"] > 0
        basis: Literal["capacity_estimate", "checked_in", "registered"]
        if not actual:
            basis, n = "capacity_estimate", s.capacity
        elif s.cost_split == "equal_registered":  # A2: checked_in + no_show (+ still registered)
            basis, n = "registered", c["checked_in"] + c["no_show"] + c["registered"]
        else:
            basis, n = "checked_in", c["checked_in"]
        if s.cost_split == "fixed":
            fee = s.fixed_fee or 0
            collected = fee * n
            remainder = collected - max(0, total - subsidy)
        else:
            fee, remainder = per_head(total, subsidy, n)
            collected = fee * n
        return SettlementPreviewOut(
            total=total,
            subsidy=subsidy,
            net=total - subsidy,
            cost_split=s.cost_split,
            basis=basis,
            estimated=not actual,
            chargeable_count=n,
            per_head=fee,
            collected=collected,
            remainder_to_fund=remainder,
            fund_covers=total - collected,
            items=items,
        )
