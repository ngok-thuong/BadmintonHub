"""Court booking (F07 UC-07-03/04): availability grid, quote, hold → confirm / cancel, lazy
and scheduled hold expiry. No money moves here: ``price_total`` is a reference (BR-07-13)."""

import uuid
from collections.abc import Iterable, Sequence
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from typing import Any

from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import Booking, Club, ClubCourtHold, Court, Venue
from app.schemas.booking import (
    AvailabilityDayOut,
    AvailabilityOut,
    BookingCreate,
    BookingGroupOut,
    BookingOut,
    CourtSlotsOut,
    QuoteIn,
    QuoteItemOut,
    QuoteOut,
    SlotOut,
    SlotPriceOut,
)
from app.services.rbac.permissions import PermissionService, permission_denied
from app.services.sessions.rules import VN_TZ
from app.services.venues.pricing import (
    SLOT,
    PriceBook,
    SlotPrice,
    invalid_slot,
    open_hours,
    price_book,
)

HOLD_TTL = timedelta(minutes=10)  # BR-07-09
MAX_ACTIVE_HOLDS = 3  # BR-07-10
MAX_DAYS = 7
LIVE = ("held", "confirmed")


def venue_not_found() -> AppError:
    return AppError(404, "VENUE_NOT_FOUND", "Không tìm thấy sân.")


def venue_not_bookable() -> AppError:
    return AppError(
        409, "VENUE_NOT_BOOKABLE", "Sân này chưa nhận đặt qua app. Hãy gọi sân để đặt trước."
    )


def booking_not_found() -> AppError:
    return AppError(404, "BOOKING_NOT_FOUND", "Không tìm thấy lượt đặt sân.")


def booking_expired() -> AppError:
    return AppError(
        410, "BOOKING_EXPIRED", "Giữ chỗ đã hết hạn. Hãy giữ lại khung giờ.", persist=True
    )


def court_unavailable(court_id: uuid.UUID | None, conflicts: list[dict[str, Any]]) -> AppError:
    return AppError(
        409,
        "COURT_UNAVAILABLE",
        "Sân đã có người giữ trong khung giờ này.",
        {"court_id": str(court_id) if court_id else None, "conflicts": conflicts},
    )


def is_exclusion_violation(e: IntegrityError) -> bool:
    orig = e.orig
    code = getattr(orig, "sqlstate", None) or getattr(orig, "pgcode", None)
    return code == "23P01" or "ex_bookings_court_period" in str(orig)


def local_day(dt: datetime) -> date:
    return dt.astimezone(VN_TZ).date()


def availability_event(
    db: AsyncSession, kind: str, rows: Sequence[Booking], extra: dict[str, Any] | None = None
) -> None:
    """``booking.<kind>`` domain event; the realtime handler turns it into
    ``availability.changed`` on ``venue:{id}:availability:{date}`` (F07 §7.2)."""
    if not rows:
        return
    by_group: dict[uuid.UUID, list[Booking]] = {}
    for b in rows:
        by_group.setdefault(b.group_id, []).append(b)
    for gid, items in by_group.items():
        first = items[0]
        publish(
            db,
            f"booking.{kind}",
            "booking",
            gid,
            {
                "venue_id": str(first.venue_id),
                "booked_by": str(first.booked_by),
                "club_id": str(first.club_id) if first.club_id else None,
                "items": [
                    {
                        "booking_id": str(b.id),
                        "court_id": str(b.court_id),
                        "date": local_day(b.start_at).isoformat(),
                        "start_at": b.start_at.isoformat(),
                        "end_at": b.end_at.isoformat(),
                        "status": b.status,
                    }
                    for b in items
                ],
                **(extra or {}),
            },
        )


async def expire_holds(
    db: AsyncSession,
    *,
    now: datetime | None = None,
    court_ids: Iterable[uuid.UUID] | None = None,
    user_id: uuid.UUID | None = None,
) -> list[Booking]:
    """BR-07-09: held → expired once ``hold_expires_at`` passed (lazy inside the booking
    transaction, plus the minute job). Returns the rows it changed."""
    now = now or utcnow()
    conds = [Booking.status == "held", Booking.hold_expires_at <= now]
    if court_ids is not None:
        conds.append(Booking.court_id.in_(list(court_ids)))
    if user_id is not None:
        conds.append(Booking.booked_by == user_id)
    rows = list(
        (
            await db.scalars(
                update(Booking)
                .where(*conds)
                .values(status="expired", hold_expires_at=None)
                .returning(Booking)
                .execution_options(synchronize_session=False)
            )
        ).all()
    )
    availability_event(db, "expired", rows)
    return rows


@dataclass
class PricedItem:
    court: Court
    start: datetime
    end: datetime
    slots: list[SlotPrice]

    @property
    def price(self) -> int:
        return sum(s.price for s in self.slots)

    @property
    def has_peak(self) -> bool:
        return any(s.is_peak for s in self.slots)


class BookingService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.perms = PermissionService(db)

    # ---------------------------------------------------------------- helpers
    async def venue(self, venue_id: uuid.UUID, *, bookable: bool = False) -> Venue:
        v = await self.db.get(Venue, venue_id)
        if v is None or v.status != "active":
            raise venue_not_found()
        if bookable and not v.is_partner:
            raise venue_not_bookable()
        return v

    async def courts_of(self, venue_id: uuid.UUID) -> list[Court]:
        from app.services.venues.service import court_key

        rows = (
            await self.db.scalars(
                select(Court).where(Court.venue_id == venue_id, Court.active.is_(True))
            )
        ).all()
        return sorted(rows, key=lambda c: court_key(c.name))

    async def conflicts(
        self, court_id: uuid.UUID, start: datetime, end: datetime
    ) -> list[dict[str, Any]]:
        rows = (
            await self.db.execute(
                select(Booking.start_at, Booking.end_at).where(
                    Booking.court_id == court_id,
                    Booking.status.in_(LIVE),
                    Booking.start_at < end,
                    Booking.end_at > start,
                )
            )
        ).all()
        return [
            {
                "start_at": s.astimezone(VN_TZ).isoformat(),
                "end_at": e.astimezone(VN_TZ).isoformat(),
            }
            for s, e in rows
        ]

    async def out(self, rows: Sequence[Booking]) -> list[BookingOut]:
        if not rows:
            return []
        venues = dict(
            (
                await self.db.execute(
                    select(Venue.id, Venue.name).where(Venue.id.in_({b.venue_id for b in rows}))
                )
            ).all()
        )
        courts = dict(
            (
                await self.db.execute(
                    select(Court.id, Court.name).where(Court.id.in_({b.court_id for b in rows}))
                )
            ).all()
        )
        club_ids = {b.club_id for b in rows if b.club_id}
        clubs = (
            dict(
                (
                    await self.db.execute(select(Club.id, Club.name).where(Club.id.in_(club_ids)))
                ).all()
            )
            if club_ids
            else {}
        )
        return [
            BookingOut(
                id=b.id,
                group_id=b.group_id,
                venue_id=b.venue_id,
                venue_name=venues.get(b.venue_id, ""),
                court_id=b.court_id,
                court_name=courts.get(b.court_id, ""),
                start_at=b.start_at,
                end_at=b.end_at,
                status=b.status,
                booked_by=b.booked_by,
                club_id=b.club_id,
                club_name=clubs.get(b.club_id) if b.club_id else None,
                session_id=b.session_id,
                club_court_hold_id=b.club_court_hold_id,
                price_base=b.price_base,
                discount_pct=b.discount_pct,
                discount_amount=b.discount_amount,
                price_total=b.price_total,
                hold_expires_at=b.hold_expires_at,
                created_at=b.created_at,
            )
            for b in rows
        ]

    async def group_out(self, rows: Sequence[Booking]) -> BookingGroupOut:
        statuses = {b.status for b in rows}
        return BookingGroupOut(
            group_id=rows[0].group_id,
            status=statuses.pop() if len(statuses) == 1 else "mixed",
            price_total=sum(b.price_total for b in rows),
            hold_expires_at=min(
                (b.hold_expires_at for b in rows if b.hold_expires_at), default=None
            ),
            server_now=utcnow(),
            items=await self.out(sorted(rows, key=lambda b: (b.start_at, str(b.court_id)))),
        )

    # ----------------------------------------------------------- availability
    async def availability(
        self, venue_id: uuid.UUID, user_id: uuid.UUID, day: date | None, days: int = 1
    ) -> AvailabilityOut:
        v = await self.venue(venue_id, bookable=True)
        now = utcnow()
        first = day or local_day(now)
        last = first + timedelta(days=days - 1)
        book = await price_book(self.db, v, first, last)
        courts = await self.courts_of(v.id)
        o, c = open_hours(v)
        lo = datetime.combine(first, o, tzinfo=VN_TZ)
        hi = datetime.combine(last, c, tzinfo=VN_TZ)
        rows = (
            await self.db.scalars(
                select(Booking).where(
                    Booking.venue_id == v.id,
                    Booking.status.in_(LIVE),
                    Booking.start_at < hi,
                    Booking.end_at > lo,
                    # a lapsed hold no longer blocks anybody (lazy expiry, BR-07-09)
                    or_(Booking.status == "confirmed", Booking.hold_expires_at > now),
                )
            )
        ).all()
        hold_ids = {b.club_court_hold_id for b in rows if b.club_court_hold_id}
        hold_clubs: dict[uuid.UUID, str] = {}
        if hold_ids:
            hold_clubs = dict(
                (
                    await self.db.execute(
                        select(ClubCourtHold.id, Club.name)
                        .join(Club, Club.id == ClubCourtHold.club_id)
                        .where(ClubCourtHold.id.in_(hold_ids))
                    )
                ).all()
            )
        by_court: dict[uuid.UUID, list[Booking]] = {}
        for b in rows:
            by_court.setdefault(b.court_id, []).append(b)
        out_days: list[AvailabilityDayOut] = []
        for k in range(days):
            d = first + timedelta(days=k)
            starts = book.day_slots(d)
            court_out: list[CourtSlotsOut] = []
            free = 0
            for court in courts:
                slots: list[SlotOut] = []
                for t in starts:
                    sp = book.slot(t)
                    end = t + SLOT
                    hit = next(
                        (
                            b
                            for b in by_court.get(court.id, [])
                            if b.start_at < end and b.end_at > t
                        ),
                        None,
                    )
                    mine = hit is not None and hit.booked_by == user_id
                    status = "free"
                    label = None
                    if t < now:
                        status = "past"
                    elif hit is not None:
                        if hit.club_court_hold_id is not None:
                            status = "club_hold"
                            name = hold_clubs.get(hit.club_court_hold_id)
                            label = f"{name} · giữ cố định" if name else None
                        else:
                            status = "booked"
                    elif sp is None:
                        status = "past"  # not priced = not bookable (BR-07-04 gap)
                    if status == "free":
                        free += 1
                    slots.append(
                        SlotOut(
                            start_at=t,
                            end_at=end,
                            status=status,
                            is_peak=bool(sp and sp.is_peak),
                            price=sp.price if sp else 0,
                            mine=mine,
                            booking_id=hit.id if mine and hit else None,
                            label=label,
                        )
                    )
                court_out.append(CourtSlotsOut(court_id=court.id, name=court.name, slots=slots))
            out_days.append(
                AvailabilityDayOut(
                    date=d,
                    open=o.strftime("%H:%M"),
                    close=c.strftime("%H:%M"),
                    free_count=free,
                    courts=court_out,
                )
            )
        return AvailabilityOut(
            venue_id=v.id,
            server_now=now,
            hold_minutes=int(HOLD_TTL.total_seconds() // 60),
            days=out_days,
        )

    # ------------------------------------------------------------------ quote
    async def _price(self, body: QuoteIn) -> tuple[Venue, PriceBook, list[PricedItem]]:
        court_ids = [i.court_id for i in body.items]
        if len(set(court_ids)) != len(court_ids):
            raise invalid_slot("Mỗi sân chỉ chọn một khung giờ liền mạch trong một lần giữ.")
        courts = {
            c.id: c for c in (await self.db.scalars(select(Court).where(Court.id.in_(court_ids))))
        }
        if len(courts) != len(court_ids) or any(not c.active for c in courts.values()):
            raise invalid_slot("Sân không tồn tại hoặc đang tạm ngưng.")
        venue_ids = {c.venue_id for c in courts.values()}
        if len(venue_ids) != 1:
            raise invalid_slot("Các sân phải cùng một cơ sở.")
        v = await self.venue(venue_ids.pop(), bookable=True)
        days = {local_day(i.start_at) for i in body.items}
        book = await price_book(self.db, v, min(days), max(days))
        items = [
            PricedItem(
                courts[i.court_id], i.start_at, i.end_at, book.price_range(i.start_at, i.end_at)
            )
            for i in body.items
        ]
        return v, book, items

    async def quote(self, body: QuoteIn) -> QuoteOut:
        v, _, items = await self._price(body)
        return QuoteOut(
            venue_id=v.id,
            items=[
                QuoteItemOut(
                    court_id=i.court.id,
                    court_name=i.court.name,
                    start_at=i.start,
                    end_at=i.end,
                    minutes=len(i.slots) * 30,
                    peak_minutes=sum(30 for s in i.slots if s.is_peak),
                    price=i.price,
                    slots=[
                        SlotPriceOut(start_at=s.start_at, is_peak=s.is_peak, price=s.price)
                        for s in i.slots
                    ],
                )
                for i in items
            ],
            price_total=sum(i.price for i in items),
            valid_until=utcnow() + HOLD_TTL,
        )

    # ------------------------------------------------------------------- hold
    async def create(self, user_id: uuid.UUID, body: BookingCreate) -> BookingGroupOut:
        now = utcnow()
        v, _, items = await self._price(body)
        if any(i.start < now for i in items):
            raise AppError(422, "BOOKING_IN_PAST", "Khung giờ đã qua.")
        if body.club_id is not None:
            ctx = await self.perms.context(body.club_id, user_id)
            ctx.require("booking.create")
            if any(i.has_peak for i in items):
                ctx.require("booking.peak_hold")  # BR-07-11 (restricted → MEMBER_RESTRICTED)
        total = sum(i.price for i in items)
        if body.expected_total is not None and body.expected_total != total:
            raise AppError(
                409,
                "PRICE_CHANGED",
                "Giá sân vừa thay đổi. Hãy xem lại tạm tính.",
                {"price_total": total},
            )
        await expire_holds(self.db, now=now, court_ids=[i.court.id for i in items])
        await expire_holds(self.db, now=now, user_id=user_id)
        active = await self.db.scalar(
            select(func.count(func.distinct(Booking.group_id))).where(
                Booking.booked_by == user_id, Booking.status == "held"
            )
        )
        if int(active or 0) >= MAX_ACTIVE_HOLDS:
            raise AppError(
                429,
                "HOLD_LIMIT_REACHED",
                "Bạn đang giữ tối đa 3 khung giờ. Hãy xác nhận hoặc huỷ bớt.",
                {"max": MAX_ACTIVE_HOLDS},
            )
        for i in items:
            found = await self.conflicts(i.court.id, i.start, i.end)
            if found:
                raise court_unavailable(i.court.id, found)
        group = uuid.uuid4()
        rows = [
            Booking(
                group_id=group,
                court_id=i.court.id,
                venue_id=v.id,
                start_at=i.start,
                end_at=i.end,
                booked_by=user_id,
                club_id=body.club_id,
                status="held",
                price_base=i.price,
                discount_pct=0,
                discount_amount=0,
                price_total=i.price,
                hold_expires_at=now + HOLD_TTL,
            )
            for i in items
        ]
        try:
            async with self.db.begin_nested():
                self.db.add_all(rows)
                await self.db.flush()
        except IntegrityError as e:  # lost the race to a concurrent hold (I-03)
            if not is_exclusion_violation(e):
                raise
            raise court_unavailable(None, []) from None
        availability_event(self.db, "held", rows)
        return await self.group_out(rows)

    async def _group(self, booking_id: uuid.UUID) -> list[Booking]:
        b = await self.db.get(Booking, booking_id)
        if b is None:
            raise booking_not_found()
        return list(
            (
                await self.db.scalars(
                    select(Booking)
                    .where(Booking.group_id == b.group_id)
                    .order_by(Booking.start_at)
                    .with_for_update()
                )
            ).all()
        )

    async def get(self, booking_id: uuid.UUID, user_id: uuid.UUID) -> BookingGroupOut:
        rows = await self._group(booking_id)
        if rows[0].booked_by != user_id and not await self._club_manager(rows[0], user_id):
            raise booking_not_found()
        return await self.group_out(rows)

    async def confirm(self, booking_id: uuid.UUID, user_id: uuid.UUID) -> BookingGroupOut:
        rows = await self._group(booking_id)
        if rows[0].booked_by != user_id:
            raise permission_denied("booking.confirm")
        now = utcnow()
        if all(b.status == "confirmed" for b in rows):
            return await self.group_out(rows)
        if any(b.status in ("cancelled", "expired") for b in rows):
            raise booking_expired()
        if any(b.hold_expires_at is not None and b.hold_expires_at <= now for b in rows):
            for b in rows:
                if b.status == "held":
                    b.status, b.hold_expires_at = "expired", None
            await self.db.flush()
            availability_event(self.db, "expired", rows)
            raise booking_expired()
        for b in rows:
            b.status, b.hold_expires_at, b.confirmed_at = "confirmed", None, now
        await self.db.flush()
        availability_event(self.db, "confirmed", rows)
        return await self.group_out(rows)

    async def _club_manager(self, b: Booking, user_id: uuid.UUID) -> bool:
        if b.club_id is None:
            return False
        ctx = await self.perms.context(b.club_id, user_id)
        return ctx.can("booking.create")

    async def cancel(self, booking_id: uuid.UUID, user_id: uuid.UUID) -> BookingGroupOut:
        rows = await self._group(booking_id)
        b0 = rows[0]
        if b0.booked_by != user_id and not await self._club_manager(b0, user_id):
            raise permission_denied("booking.cancel")
        if any(b.session_id is not None and b.status in LIVE for b in rows):
            raise AppError(
                409,
                "BOOKING_LINKED_TO_SESSION",
                "Khung giờ này đang gắn với một buổi giao lưu. Hãy huỷ buổi trước.",
                {"session_id": str(next(b.session_id for b in rows if b.session_id))},
            )
        now = utcnow()
        changed = [b for b in rows if b.status in LIVE]
        for b in changed:
            b.status, b.hold_expires_at = "cancelled", None
            b.cancelled_at, b.cancelled_by = now, user_id
        await self.db.flush()
        availability_event(self.db, "cancelled", changed)
        return await self.group_out(rows)

    # ------------------------------------------------------------------ lists
    async def list_mine(self, user_id: uuid.UUID, status: str | None) -> list[BookingOut]:
        now = utcnow()
        await expire_holds(self.db, now=now, user_id=user_id)
        q = select(Booking).where(Booking.booked_by == user_id)
        if status == "upcoming":
            q = q.where(Booking.status.in_(LIVE), Booking.end_at > now)
        elif status == "past":
            q = q.where(or_(Booking.end_at <= now, Booking.status.in_(("cancelled", "expired"))))
        elif status:
            q = q.where(Booking.status == status)
        if status in ("upcoming", "held"):
            q = q.order_by(Booking.start_at, Booking.id)
        else:
            q = q.order_by(Booking.start_at.desc(), Booking.id)
        rows = (await self.db.scalars(q.limit(100))).all()
        return await self.out(rows)

    # ---------------------------------------------------- sessions (UC-07-04)
    async def attach_to_session(
        self,
        booking_ids: Sequence[uuid.UUID],
        user_id: uuid.UUID,
        club_id: uuid.UUID,
        venue_id: uuid.UUID,
        start: datetime,
        end: datetime,
    ) -> list[Booking]:
        """Checks the holds a new session is created from (BR-07-14). The caller links them
        with :meth:`link_session` once the session row exists."""
        rows = list(
            (
                await self.db.scalars(
                    select(Booking).where(Booking.id.in_(list(booking_ids))).with_for_update()
                )
            ).all()
        )
        if len(rows) != len(set(booking_ids)):
            raise booking_not_found()
        now = utcnow()
        for b in rows:
            own = b.booked_by == user_id or (
                b.club_court_hold_id is not None and b.club_id == club_id
            )
            if not own:
                raise permission_denied("booking.use")
            if b.session_id is not None and b.status in LIVE:
                raise AppError(
                    409,
                    "BOOKING_LINKED_TO_SESSION",
                    "Khung giờ này đã gắn với một buổi khác.",
                    {"booking_id": str(b.id)},
                )
            if b.status in ("cancelled", "expired") or (
                b.status == "held" and b.hold_expires_at is not None and b.hold_expires_at <= now
            ):
                raise AppError(410, "BOOKING_EXPIRED", "Giữ chỗ đã hết hạn. Hãy giữ lại khung giờ.")
            if b.venue_id != venue_id or b.start_at > start or b.end_at < end:
                raise AppError(
                    422,
                    "BOOKING_MISMATCH",
                    "Giờ hoặc sân của buổi không khớp với khung giờ đã giữ.",
                    {"booking_id": str(b.id)},
                )
        return rows

    async def link_session(
        self, rows: Sequence[Booking], session_id: uuid.UUID, club_id: uuid.UUID
    ) -> None:
        from app.models import SessionCourt

        now = utcnow()
        for b in rows:
            b.session_id = session_id
            b.club_id = b.club_id or club_id
            if b.status == "held":
                b.status, b.hold_expires_at, b.confirmed_at = "confirmed", None, now
            await self.db.execute(
                update(SessionCourt)
                .where(SessionCourt.session_id == session_id, SessionCourt.court_id == b.court_id)
                .values(booking_id=b.id)
            )
        await self.db.flush()
        availability_event(self.db, "confirmed", rows, {"session_id": str(session_id)})

    async def release_session(self, session_id: uuid.UUID, user_id: uuid.UUID | None) -> None:
        """Session cancelled (BR-07-14): its own bookings are cancelled; occurrences of a
        fixed club hold stay with the club, just unlinked."""
        rows = (
            await self.db.scalars(
                select(Booking).where(Booking.session_id == session_id).with_for_update()
            )
        ).all()
        now = utcnow()
        cancelled: list[Booking] = []
        for b in rows:
            b.session_id = None
            if b.club_court_hold_id is None and b.status in LIVE:
                b.status, b.hold_expires_at = "cancelled", None
                b.cancelled_at, b.cancelled_by = now, user_id
                cancelled.append(b)
        await self.db.flush()
        availability_event(self.db, "cancelled", cancelled)


async def free_courts_tonight(
    db: AsyncSession, venues: Sequence[Venue], now: datetime | None = None
) -> dict[uuid.UUID, int]:
    """BR-07-03: courts with ≥ 60 continuous free minutes between 17:00 and 23:00 today (from
    now on). Only partner venues get a number."""
    now = now or utcnow()
    partners = [v for v in venues if v.is_partner]
    if not partners:
        return {}
    today = local_day(now)
    lo = datetime.combine(today, datetime.min.time(), tzinfo=VN_TZ).replace(hour=17)
    hi = lo.replace(hour=23)
    start = max(lo, now)
    # round up to the next 30-minute mark
    m = start.astimezone(VN_TZ)
    if m.minute % 30 or m.second or m.microsecond:
        m = m.replace(second=0, microsecond=0) + timedelta(minutes=30 - m.minute % 30)
    start = m
    ids = [v.id for v in partners]
    courts = (
        await db.execute(
            select(Court.id, Court.venue_id).where(Court.venue_id.in_(ids), Court.active.is_(True))
        )
    ).all()
    busy = (
        await db.execute(
            select(Booking.court_id, Booking.start_at, Booking.end_at).where(
                Booking.venue_id.in_(ids),
                Booking.status.in_(LIVE),
                Booking.start_at < hi,
                Booking.end_at > start,
                or_(Booking.status == "confirmed", Booking.hold_expires_at > now),
            )
        )
    ).all()
    by_court: dict[uuid.UUID, list[tuple[datetime, datetime]]] = {}
    for cid, s, e in busy:
        by_court.setdefault(cid, []).append((s, e))
    out = {vid: 0 for vid in ids}
    for cid, vid in courts:
        run, t = 0, start
        while t < hi:
            taken = any(s < t + SLOT and e > t for s, e in by_court.get(cid, []))
            run = 0 if taken else run + 1
            if run >= 2:
                out[vid] += 1
                break
            t += SLOT
    return out


def overlaps(court_id: uuid.UUID, start: datetime, end: datetime) -> Any:
    return and_(
        Booking.court_id == court_id,
        Booking.status.in_(LIVE),
        Booking.start_at < end,
        Booking.end_at > start,
    )
