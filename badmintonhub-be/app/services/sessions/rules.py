"""Pure session rules (F05): time zone, derived status, fees, weekly recurrence.

No I/O here so the numbers (BR-05-23) and the recurrence (BR-05-04) are unit-testable.
"""

import re
from collections.abc import Iterator
from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta, timezone
from typing import Any

from app.core.errors import AppError

# BR-05-02: Asia/Ho_Chi_Minh has no DST, a fixed +07:00 offset is exact and needs no tzdata.
VN_TZ = timezone(timedelta(hours=7), "Asia/Ho_Chi_Minh")

MAX_DURATION = timedelta(hours=6)  # UC-05-02 E3
MAX_CAPACITY = 24  # BR-05-03
DEFAULT_CLOSE_BEFORE = timedelta(hours=1)  # BR-05-05
DEFAULT_CANCEL_FREE_HOURS = 4  # BR-05-15
PROMOTION_STOP_BEFORE = timedelta(minutes=30)  # BR-05-09
PROMOTED_GRACE = timedelta(minutes=30)  # BR-05-17
CHECKIN_OPENS_BEFORE = timedelta(minutes=60)  # BR-05-25
MATERIALIZE_DAYS = 28  # BR-05-04: 4 weeks ahead
MAX_RANGE_DAYS = 93  # API-CONVENTIONS §3
ROUND_TO = 1000  # BR-05-23

HOLDER_STATUSES = ("registered", "checked_in")
LIVE_STATUSES = ("pending_approval", "registered", "waitlisted", "checked_in", "no_show")
LOCKED_STATUSES = ("ongoing", "finished", "settled", "cancelled")  # UC-05-03 E2


def effective_status(
    stored: str,
    *,
    holders: int,
    capacity: int,
    start_at: datetime,
    end_at: datetime,
    closes_at: datetime | None,
    now: datetime,
) -> str:
    """Status as the user should see it even if the minute jobs have not run yet (BR-05-06)."""
    if stored in ("open", "full", "closed"):
        if now >= end_at:
            return "finished"
        if now >= start_at:
            return "ongoing"
        if stored == "closed" or now >= (closes_at or start_at):
            return "closed"
        return "full" if holders >= capacity else "open"
    if stored == "ongoing" and now >= end_at:
        return "finished"
    return stored


def per_head(total: int, subsidy: int, n: int) -> tuple[int, int]:
    """BR-05-23: ⌈(Σ − bù) / n / 1.000⌉ × 1.000 and the surplus that goes to the fund.

    Returns ``(per_head, remainder_to_fund)``; with nobody chargeable or nothing to split the
    fee is 0 (the fund carries the whole net)."""
    net = total - subsidy
    if net <= 0 or n <= 0:
        return 0, 0
    fee = -(-net // (n * ROUND_TO)) * ROUND_TO
    return fee, fee * n - net


def _hhmm(s: str) -> time:
    h, m = s.split(":")
    return time(int(h), int(m))


def estimate_court_cost(
    *,
    start_at: datetime,
    end_at: datetime,
    courts: int,
    price_regular: int | None,
    price_peak: int | None,
    peak: list[str] | None,
) -> int | None:
    """Court cost from the CANON venue prices: each 30′ slot costs half the hourly price,
    peak price inside ``open_hours.peak`` (F07 BR-07-05, simplified until pricing_rules)."""
    if price_regular is None and price_peak is None:
        return None
    regular = price_regular if price_regular is not None else price_peak
    peak_price = price_peak if price_peak is not None else regular
    assert regular is not None and peak_price is not None
    lo = hi = None
    if peak and len(peak) == 2:
        lo, hi = _hhmm(peak[0]), _hhmm(peak[1])
    total = 0
    t = start_at
    step = timedelta(minutes=30)
    while t < end_at:
        local = t.astimezone(VN_TZ).time()
        is_peak = lo is not None and hi is not None and lo <= local < hi
        total += (peak_price if is_peak else regular) // 2
        t += step
    return total * courts


# ------------------------------------------------------------------ recurrence
_DAYS = {"MO": 0, "TU": 1, "WE": 2, "TH": 3, "FR": 4, "SA": 5, "SU": 6}


@dataclass(frozen=True)
class WeeklyRule:
    byday: tuple[int, ...]  # Python weekdays, Monday = 0
    interval: int = 1
    until: date | None = None
    count: int | None = None


def rrule_invalid(msg: str = "Quy tắc lặp không hợp lệ (chỉ hỗ trợ hằng tuần).") -> AppError:
    return AppError(422, "RRULE_INVALID", msg)


def parse_rrule(raw: str, dtstart: date) -> WeeklyRule:
    """BR-05-04: ``FREQ=WEEKLY;BYDAY=TU,TH[;INTERVAL=n][;UNTIL=YYYYMMDD[THHMMSSZ]|;COUNT=n]``."""
    parts: dict[str, str] = {}
    for chunk in raw.strip().removeprefix("RRULE:").split(";"):
        if not chunk:
            continue
        if "=" not in chunk:
            raise rrule_invalid()
        k, v = chunk.split("=", 1)
        k = k.strip().upper()
        if k in parts:
            raise rrule_invalid()
        parts[k] = v.strip().upper()
    if parts.pop("FREQ", None) != "WEEKLY":
        raise rrule_invalid()
    byday_raw = parts.pop("BYDAY", None)
    if byday_raw:
        try:
            byday = tuple(sorted({_DAYS[d] for d in byday_raw.split(",")}))
        except KeyError:
            raise rrule_invalid() from None
    else:
        byday = (dtstart.weekday(),)
    interval = 1
    if "INTERVAL" in parts:
        iv = parts.pop("INTERVAL")
        if not iv.isdigit() or not 1 <= int(iv) <= 4:
            raise rrule_invalid()
        interval = int(iv)
    until: date | None = None
    count: int | None = None
    if "UNTIL" in parts and "COUNT" in parts:
        raise rrule_invalid()
    if "UNTIL" in parts:
        m = re.fullmatch(r"(\d{4})(\d{2})(\d{2})(T\d{6}Z?)?", parts.pop("UNTIL"))
        if not m:
            raise rrule_invalid()
        try:
            until = date(int(m[1]), int(m[2]), int(m[3]))
        except ValueError:
            raise rrule_invalid() from None
        if until < dtstart:
            raise rrule_invalid()
    if "COUNT" in parts:
        c = parts.pop("COUNT")
        if not c.isdigit() or not 1 <= int(c) <= 260:
            raise rrule_invalid()
        count = int(c)
    if parts:  # BYMONTH, BYSETPOS… are not supported
        raise rrule_invalid()
    return WeeklyRule(byday, interval, until, count)


def occurrences(rule: WeeklyRule, dtstart: date, *, until: date) -> Iterator[date]:
    """All occurrence dates from ``dtstart`` up to ``until`` (inclusive), deterministic, so the
    daily job can re-run it and skip dates that already exist (idempotent)."""
    week0 = dtstart - timedelta(days=dtstart.weekday())
    emitted = 0
    d = dtstart
    last = until if rule.until is None else min(until, rule.until)
    while d <= last:
        weeks = (d - timedelta(days=d.weekday()) - week0).days // 7
        if d.weekday() in rule.byday and weeks % rule.interval == 0:
            emitted += 1
            if rule.count is not None and emitted > rule.count:
                return
            yield d
        d += timedelta(days=1)


def at_local(day: date, t: time) -> datetime:
    return datetime.combine(day, t, VN_TZ).astimezone(UTC)


def local_date(dt: datetime) -> date:
    return dt.astimezone(VN_TZ).date()


def json_safe(v: Any) -> Any:
    if isinstance(v, datetime | date | time):
        return v.isoformat()
    return v
