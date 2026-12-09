"""Club fixed weekly court holds (F07 UC-07-05, BR-07-15…17): one ``club_court_holds`` row per
court, bookings ``confirmed`` generated 8 weeks ahead with the 10% discount, extended daily."""

import uuid
from collections.abc import Sequence
from datetime import date, datetime, time, timedelta
from typing import Any

from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError, validation_error
from app.models import Booking, Club, ClubCourtHold, Court, Session, SessionCourt, Venue
from app.schemas.booking import CourtHoldCreate, CourtHoldCreateOut, CourtHoldOut
from app.services.rbac.audit import AuditActor, AuditService
from app.services.rbac.permissions import PermissionService
from app.services.sessions.rules import VN_TZ
from app.services.venues.booking import (
    LIVE,
    availability_event,
    court_unavailable,
    expire_holds,
    is_exclusion_violation,
    local_day,
    venue_not_bookable,
)
from app.services.venues.pricing import (
    PriceBook,
    discounted,
    local_dt,
    on_grid,
    open_hours,
    outside_open_hours,
    price_book,
)

HORIZON_WEEKS = 8  # BR-07-16
MIN_DAYS = 28  # BR-07-15 / HOLD_TOO_SHORT
DISCOUNT_PCT = 10


def hold_not_found() -> AppError:
    return AppError(404, "COURT_HOLD_NOT_FOUND", "Không tìm thấy lịch giữ sân.")


def occurrences(weekday: int, first: date, last: date) -> list[date]:
    d = first + timedelta(days=(weekday - first.isoweekday()) % 7)
    out = []
    while d <= last:
        out.append(d)
        d += timedelta(days=7)
    return out


class CourtHoldService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)

    # ------------------------------------------------------------------- read
    async def list_holds(self, club_id: uuid.UUID, user_id: uuid.UUID) -> list[CourtHoldOut]:
        ctx = await self.perms.context(club_id, user_id)
        ctx.require("club.view")
        holds = (
            await self.db.scalars(
                select(ClubCourtHold)
                .where(ClubCourtHold.club_id == club_id)
                .order_by(
                    ClubCourtHold.status,
                    ClubCourtHold.weekday,
                    ClubCourtHold.start_time,
                    ClubCourtHold.created_at,
                )
            )
        ).all()
        return await self.out(holds)

    async def out(self, holds: Sequence[ClubCourtHold]) -> list[CourtHoldOut]:
        if not holds:
            return []
        now = utcnow()
        venues = {
            v.id: v
            for v in (
                await self.db.scalars(
                    select(Venue).where(Venue.id.in_({h.venue_id for h in holds}))
                )
            )
        }
        courts = dict(
            (
                await self.db.execute(
                    select(Court.id, Court.name).where(Court.id.in_({h.court_id for h in holds}))
                )
            ).all()
        )
        clubs = dict(
            (
                await self.db.execute(
                    select(Club.id, Club.name).where(Club.id.in_({h.club_id for h in holds}))
                )
            ).all()
        )
        stats = {
            hid: (int(n), first)
            for hid, n, first in (
                await self.db.execute(
                    select(Booking.club_court_hold_id, func.count(), func.min(Booking.start_at))
                    .where(
                        Booking.club_court_hold_id.in_([h.id for h in holds]),
                        Booking.status == "confirmed",
                        Booking.start_at > now,
                    )
                    .group_by(Booking.club_court_hold_id)
                )
            ).all()
        }
        today = local_day(now)
        out = []
        for h in holds:
            v = venues[h.venue_id]
            base = self._base_price(
                await price_book(self.db, v, today, today + timedelta(days=7)), h, today
            )
            n, first = stats.get(h.id, (0, None))
            out.append(
                CourtHoldOut(
                    id=h.id,
                    club_id=h.club_id,
                    club_name=clubs.get(h.club_id, ""),
                    venue_id=h.venue_id,
                    venue_name=v.name,
                    court_id=h.court_id,
                    court_name=courts.get(h.court_id, ""),
                    weekday=h.weekday,
                    start_time=h.start_time.strftime("%H:%M"),
                    end_time=h.end_time.strftime("%H:%M"),
                    discount_pct=h.discount_pct,
                    valid_from=h.valid_from,
                    valid_to=h.valid_to,
                    status=h.status,
                    price_base=base,
                    price_per_session=discounted(base, h.discount_pct)[1],
                    upcoming_bookings=n,
                    next_date=local_day(first) if first else None,
                )
            )
        return out

    @staticmethod
    def _base_price(book: PriceBook, h: ClubCourtHold, around: date) -> int:
        d = occurrences(h.weekday, around, around + timedelta(days=6))[0]
        try:
            slots = book.price_range(local_dt(d, h.start_time), local_dt(d, h.end_time))
        except AppError:
            return 0
        return sum(s.price for s in slots)

    # ----------------------------------------------------------------- create
    async def create(
        self, club_id: uuid.UUID, user_id: uuid.UUID, body: CourtHoldCreate, actor: AuditActor
    ) -> CourtHoldCreateOut:
        ctx = await self.perms.context(club_id, user_id)
        ctx.require("venue.hold.manage")
        if len(set(body.court_ids)) != len(body.court_ids):
            raise validation_error("court_ids", "Sân bị lặp.")
        courts = (await self.db.scalars(select(Court).where(Court.id.in_(body.court_ids)))).all()
        if len(courts) != len(body.court_ids) or any(not c.active for c in courts):
            raise validation_error("court_ids", "Sân không tồn tại hoặc đang tạm ngưng.")
        venue_ids = {c.venue_id for c in courts}
        if len(venue_ids) != 1 or (body.venue_id and body.venue_id not in venue_ids):
            raise validation_error("court_ids", "Các sân phải cùng một cơ sở.")
        v = await self.db.get(Venue, venue_ids.pop())
        if v is None or v.status != "active":
            raise AppError(404, "VENUE_NOT_FOUND", "Không tìm thấy sân.")
        if not v.is_partner:
            raise venue_not_bookable()
        now = utcnow()
        today = local_day(now)
        if body.valid_from < today:
            raise validation_error("valid_from", "Ngày bắt đầu không được ở quá khứ.")
        if (body.valid_to - body.valid_from).days < MIN_DAYS:
            raise AppError(
                422,
                "HOLD_TOO_SHORT",
                "Lịch giữ sân cố định tối thiểu 4 tuần.",
                {"min_days": MIN_DAYS},
            )
        self._check_times(v, body.start_time, body.end_time)
        horizon = min(body.valid_to, today + timedelta(weeks=HORIZON_WEEKS))
        dates = [
            d
            for d in occurrences(body.weekday, body.valid_from, horizon)
            if local_dt(d, body.start_time) > now
        ]
        book = await price_book(self.db, v, body.valid_from, max(horizon, body.valid_from))
        await expire_holds(self.db, now=now, court_ids=body.court_ids)
        conflicts: list[dict[str, Any]] = []
        plan: list[tuple[Court, date]] = []
        for c in sorted(courts, key=lambda c: c.name):
            for d in dates:
                s, e = local_dt(d, body.start_time), local_dt(d, body.end_time)
                if await self._busy(c.id, s, e):
                    conflicts.append(
                        {"date": d.isoformat(), "court_id": str(c.id), "court": c.name}
                    )
                else:
                    plan.append((c, d))
        if conflicts and not body.skip_conflicts:
            err = court_unavailable(None, [])
            err.details = {
                "conflicts": sorted({x["date"] for x in conflicts}),
                "courts": conflicts,
            }
            err.message = "Một số tuần đã có người đặt. Gửi lại với skip_conflicts để bỏ qua."
            raise err
        holds: dict[uuid.UUID, ClubCourtHold] = {}
        for c in courts:
            h = ClubCourtHold(
                club_id=club_id,
                court_id=c.id,
                venue_id=v.id,
                weekday=body.weekday,
                start_time=body.start_time,
                end_time=body.end_time,
                discount_pct=DISCOUNT_PCT,
                valid_from=body.valid_from,
                valid_to=body.valid_to,
                status="active",
                created_by=user_id,
                generated_until=horizon,
            )
            self.db.add(h)
            holds[c.id] = h
        await self.db.flush()
        created = await self._generate(
            [(holds[c.id], d) for c, d in plan], book, user_id, skip_conflicts=body.skip_conflicts
        )
        await AuditService(self.db).record(
            club_id,
            actor,
            "court_hold.create",
            "club_court_hold",
            next(iter(holds.values())).id,
            None,
            {
                "venue_id": v.id,
                "court_ids": [str(c) for c in body.court_ids],
                "weekday": body.weekday,
                "start_time": body.start_time.isoformat(),
                "end_time": body.end_time.isoformat(),
                "valid_from": body.valid_from,
                "valid_to": body.valid_to,
                "bookings": len(created),
            },
        )
        return CourtHoldCreateOut(
            holds=await self.out(list(holds.values())),
            bookings_created=len(created),
            skipped=conflicts,
        )

    @staticmethod
    def _check_times(v: Venue, a: time, b: time) -> None:
        if (
            a >= b
            or not on_grid(local_dt(date(2026, 1, 1), a))
            or not on_grid(local_dt(date(2026, 1, 1), b))
        ):
            raise AppError(422, "INVALID_SLOT", "Khung giờ phải theo mốc 30 phút.")
        o, c = open_hours(v)
        if a < o or b > c:
            raise outside_open_hours()

    async def _busy(self, court_id: uuid.UUID, s: datetime, e: datetime) -> bool:
        return (
            await self.db.scalar(
                select(Booking.id)
                .where(
                    Booking.court_id == court_id,
                    Booking.status.in_(LIVE),
                    Booking.start_at < e,
                    Booking.end_at > s,
                )
                .limit(1)
            )
        ) is not None

    async def _generate(
        self,
        plan: Sequence[tuple[ClubCourtHold, date]],
        book: PriceBook,
        user_id: uuid.UUID,
        *,
        skip_conflicts: bool,
    ) -> list[Booking]:
        """Each insert runs in a SAVEPOINT: losing a race on one week (EXCLUDE I-03) either
        aborts (creation) or just skips that week (daily job)."""
        now = utcnow()
        rows: list[Booking] = []
        for h, d in plan:
            s, e = local_dt(d, h.start_time), local_dt(d, h.end_time)
            try:
                base = sum(x.price for x in book.price_range(s, e))
            except AppError:
                continue
            disc, total = discounted(base, h.discount_pct)
            b = Booking(
                group_id=uuid.uuid4(),
                court_id=h.court_id,
                venue_id=h.venue_id,
                start_at=s,
                end_at=e,
                booked_by=user_id,
                club_id=h.club_id,
                club_court_hold_id=h.id,
                status="confirmed",
                price_base=base,
                discount_pct=h.discount_pct,
                discount_amount=disc,
                price_total=total,
                confirmed_at=now,
            )
            try:
                async with self.db.begin_nested():
                    self.db.add(b)
                    await self.db.flush()
            except IntegrityError as ex:
                if not is_exclusion_violation(ex):
                    raise
                if skip_conflicts:
                    continue
                raise court_unavailable(h.court_id, [{"date": d.isoformat()}]) from None
            rows.append(b)
        await self.db.flush()
        await self._link_sessions(rows)
        availability_event(self.db, "confirmed", rows, {"source": "court_hold"})
        return rows

    async def _link_sessions(self, rows: Sequence[Booking]) -> None:
        """BR-07-16 step 5: a club session on the same court and time gets the booking."""
        for b in rows:
            hit = (
                await self.db.execute(
                    select(SessionCourt)
                    .join(Session, Session.id == SessionCourt.session_id)
                    .where(
                        SessionCourt.court_id == b.court_id,
                        SessionCourt.booking_id.is_(None),
                        Session.club_id == b.club_id,
                        Session.status.notin_(("cancelled", "draft")),
                        Session.start_at >= b.start_at,
                        Session.end_at <= b.end_at,
                    )
                    .limit(1)
                )
            ).scalar_one_or_none()
            if hit is not None:
                hit.booking_id = b.id
                b.session_id = hit.session_id
        await self.db.flush()

    # ------------------------------------------------------------------- end
    async def end(
        self,
        club_id: uuid.UUID,
        hold_id: uuid.UUID,
        user_id: uuid.UUID,
        from_: date | None,
        actor: AuditActor,
    ) -> CourtHoldOut:
        ctx = await self.perms.context(club_id, user_id)
        ctx.require("venue.hold.manage")
        h = await self.db.scalar(
            select(ClubCourtHold)
            .where(ClubCourtHold.id == hold_id, ClubCourtHold.club_id == club_id)
            .with_for_update()
        )
        if h is None:
            raise hold_not_found()
        now = utcnow()
        start = max(from_ or local_day(now), local_day(now))
        before = {"valid_to": h.valid_to, "status": h.status}
        h.valid_to = min(h.valid_to, start - timedelta(days=1))
        if h.valid_to < h.valid_from or h.valid_to < local_day(now):
            h.status = "ended"
        cut = datetime.combine(start, time(0), tzinfo=VN_TZ)
        rows = list(
            (
                await self.db.scalars(
                    update(Booking)
                    .where(
                        Booking.club_court_hold_id == h.id,
                        Booking.status == "confirmed",
                        Booking.session_id.is_(None),
                        Booking.start_at >= cut,
                    )
                    .values(status="cancelled", cancelled_at=now, cancelled_by=user_id)
                    .returning(Booking)
                    .execution_options(synchronize_session=False)
                )
            ).all()
        )
        await self.db.flush()
        availability_event(self.db, "cancelled", rows)
        await AuditService(self.db).record(
            club_id,
            actor,
            "court_hold.end",
            "club_court_hold",
            h.id,
            before,
            {"valid_to": h.valid_to, "status": h.status, "cancelled_bookings": len(rows)},
        )
        return (await self.out([h]))[0]

    # -------------------------------------------------------------------- job
    async def extend_all(self, now: datetime | None = None) -> int:
        """Daily job: keep 8 weeks of bookings ahead for every active hold. A week taken in the
        meantime is skipped (and stays visible as missing in the club's list)."""
        now = now or utcnow()
        today = local_day(now)
        horizon = today + timedelta(weeks=HORIZON_WEEKS)
        holds = (
            await self.db.scalars(
                select(ClubCourtHold)
                .where(ClubCourtHold.status == "active")
                .with_for_update(skip_locked=True)
            )
        ).all()
        made = 0
        for h in holds:
            if h.valid_to < today:
                h.status = "ended"
                continue
            last = min(h.valid_to, horizon)
            first = max(h.valid_from, (h.generated_until or today) + timedelta(days=1), today)
            if first > last:
                continue
            v = await self.db.get(Venue, h.venue_id)
            if v is None:
                continue
            book = await price_book(self.db, v, first, last)
            plan = []
            for d in occurrences(h.weekday, first, last):
                s, e = local_dt(d, h.start_time), local_dt(d, h.end_time)
                if s > now and not await self._busy(h.court_id, s, e):
                    plan.append((h, d))
            made += len(await self._generate(plan, book, h.created_by, skip_conflicts=True))
            h.generated_until = last
        await self.db.flush()
        return made
