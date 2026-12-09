"""Slot grid + pricing (F07 BR-07-04/05/07). Times are interpreted in Asia/Ho_Chi_Minh;
a slot is 30 minutes and costs ``price_per_hour / 2`` of the rule covering it."""

import uuid
from collections.abc import Sequence
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta

from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models import PricingRule, Venue
from app.services.sessions.rules import VN_TZ

SLOT = timedelta(minutes=30)
MAX_LENGTH = timedelta(hours=3)  # BR-07-07
DEFAULT_OPEN = ("05:00", "23:00")


def invalid_slot(msg: str = "Khung giờ phải theo mốc 30 phút.") -> AppError:
    return AppError(422, "INVALID_SLOT", msg)


def outside_open_hours() -> AppError:
    return AppError(422, "SLOT_OUTSIDE_OPEN_HOURS", "Khung giờ nằm ngoài giờ mở cửa của sân.")


def parse_hhmm(raw: str) -> time:
    h, m = raw.split(":")[:2]
    return time(int(h) % 24, int(m))


def open_hours(v: Venue) -> tuple[time, time]:
    """(open, close) local times; ``close`` 00:00 never happens in the data (23:00 max)."""
    daily = (v.open_hours or {}).get("daily") or DEFAULT_OPEN
    return parse_hhmm(daily[0]), parse_hhmm(daily[1])


def local_dt(d: date, t: time) -> datetime:
    return datetime.combine(d, t, tzinfo=VN_TZ)


def on_grid(dt: datetime) -> bool:
    loc = dt.astimezone(VN_TZ)
    return loc.second == 0 and loc.microsecond == 0 and loc.minute % 30 == 0


def weekday_bit(d: date) -> int:
    return 1 << (d.isoweekday() - 1)


@dataclass(frozen=True)
class SlotPrice:
    start_at: datetime
    is_peak: bool
    price: int


@dataclass
class PriceBook:
    """The rules of one venue, enough to price any slot on the days it was loaded for."""

    venue: Venue
    rules: list[PricingRule]

    def rule_for(self, start: datetime) -> PricingRule | None:
        loc = start.astimezone(VN_TZ)
        d, t = loc.date(), loc.time()
        hits = [
            r
            for r in self.rules
            if r.weekday_mask & weekday_bit(d)
            and r.valid_from <= d
            and (r.valid_to is None or d <= r.valid_to)
            and r.start_time <= t < r.end_time
        ]
        # BR-07-04 says exactly one; with an overlap the most recent valid_from wins.
        return max(hits, key=lambda r: r.valid_from) if hits else None

    def slot(self, start: datetime) -> SlotPrice | None:
        r = self.rule_for(start)
        if r is None:
            return None
        return SlotPrice(start, r.is_peak, int(r.price_per_hour) // 2)

    def price_range(self, start: datetime, end: datetime) -> list[SlotPrice]:
        """Validates one court range (BR-07-07) and prices it slot by slot."""
        if end <= start or not on_grid(start) or not on_grid(end):
            raise invalid_slot()
        if end - start > MAX_LENGTH:
            raise AppError(422, "BOOKING_TOO_LONG", "Mỗi sân giữ tối đa 3 giờ một lần.")
        o, c = open_hours(self.venue)
        ls, le = start.astimezone(VN_TZ), end.astimezone(VN_TZ)
        day = ls.date()
        if not (local_dt(day, o) <= ls and le <= local_dt(day, c)):
            raise outside_open_hours()
        out: list[SlotPrice] = []
        t = start
        while t < end:
            sp = self.slot(t)
            if sp is None:
                raise outside_open_hours()
            out.append(sp)
            t += SLOT
        return out

    def day_slots(self, d: date) -> list[datetime]:
        o, c = open_hours(self.venue)
        t, end = local_dt(d, o), local_dt(d, c)
        out = []
        while t < end:
            out.append(t)
            t += SLOT
        return out

    def today_table(self, d: date) -> list[PricingRule]:
        """Rules in force on ``d`` sorted by start (venue detail price table)."""
        return sorted(
            (
                r
                for r in self.rules
                if r.weekday_mask & weekday_bit(d)
                and r.valid_from <= d
                and (r.valid_to is None or d <= r.valid_to)
            ),
            key=lambda r: r.start_time,
        )


async def load_price_books(
    db: AsyncSession, venues: Sequence[Venue], first: date, last: date
) -> dict[uuid.UUID, PriceBook]:
    ids = [v.id for v in venues]
    rules = (
        await db.scalars(
            select(PricingRule).where(
                PricingRule.venue_id.in_(ids),
                PricingRule.valid_from <= last,
                or_(PricingRule.valid_to.is_(None), PricingRule.valid_to >= first),
            )
        )
    ).all()
    books = {v.id: PriceBook(v, []) for v in venues}
    for r in rules:
        books[r.venue_id].rules.append(r)
    return books


async def price_book(db: AsyncSession, venue: Venue, first: date, last: date) -> PriceBook:
    return (await load_price_books(db, [venue], first, last))[venue.id]


def discounted(base: int, pct: int) -> tuple[int, int]:
    """BR-07-15: (discount, total) with the total rounded down to the đồng."""
    total = base * (100 - pct) // 100
    return base - total, total
