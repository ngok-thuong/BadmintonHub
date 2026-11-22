"""Pure F05 rules: BR-05-23 fee table, weekly recurrence (BR-05-04), derived status."""

from datetime import UTC, date, datetime, timedelta

import pytest

from app.core.errors import AppError
from app.services.sessions.rules import (
    effective_status,
    estimate_court_cost,
    occurrences,
    parse_rrule,
    per_head,
)


@pytest.mark.parametrize(
    ("total", "subsidy", "n", "fee", "surplus"),
    [
        (670_000, 150_000, 8, 65_000, 0),  # estimate / 8 checked in
        (670_000, 150_000, 7, 75_000, 5_000),
        (670_000, 150_000, 6, 87_000, 2_000),
        (670_000, 0, 8, 84_000, 2_000),
        (670_000, 670_000, 8, 0, 0),  # A3: subsidy covers everything
        (670_000, 150_000, 0, 0, 0),  # nobody chargeable
    ],
)
def test_per_head_canon_table(total, subsidy, n, fee, surplus) -> None:
    assert per_head(total, subsidy, n) == (fee, surplus)


def test_parse_rrule() -> None:
    d = date(2026, 11, 19)  # Thursday
    r = parse_rrule("FREQ=WEEKLY;BYDAY=TH", d)
    assert r.byday == (3,) and r.count is None and r.until is None
    assert list(occurrences(r, d, until=d + timedelta(days=27))) == [
        date(2026, 11, 19),
        date(2026, 11, 26),
        date(2026, 12, 3),
        date(2026, 12, 10),
    ]
    r = parse_rrule("FREQ=WEEKLY;BYDAY=TU,TH,SA,SU;UNTIL=20261124", d)
    assert list(occurrences(r, d, until=d + timedelta(days=60))) == [
        date(2026, 11, 19),
        date(2026, 11, 21),
        date(2026, 11, 22),
        date(2026, 11, 24),
    ]
    r = parse_rrule("FREQ=WEEKLY;BYDAY=TH;COUNT=2;INTERVAL=2", d)
    assert list(occurrences(r, d, until=d + timedelta(days=90))) == [
        date(2026, 11, 19),
        date(2026, 12, 3),
    ]
    for bad in (
        "FREQ=DAILY",
        "FREQ=WEEKLY;BYDAY=XX",
        "FREQ=WEEKLY;BYMONTH=1",
        "FREQ=WEEKLY;COUNT=2;UNTIL=20261201",
        "FREQ=WEEKLY;UNTIL=20261101",
        "garbage",
    ):
        with pytest.raises(AppError) as e:
            parse_rrule(bad, d)
        assert e.value.code == "RRULE_INVALID"


def test_effective_status() -> None:
    start = datetime(2026, 11, 19, 12, 30, tzinfo=UTC)  # 19:30 +07
    kw = {
        "holders": 7,
        "capacity": 8,
        "start_at": start,
        "end_at": start + timedelta(hours=2),
        "closes_at": start - timedelta(hours=1),
    }
    assert effective_status("open", now=start - timedelta(hours=3), **kw) == "open"
    assert effective_status("open", now=start - timedelta(minutes=59), **kw) == "closed"
    assert effective_status("full", now=start + timedelta(minutes=1), **kw) == "ongoing"
    assert effective_status("ongoing", now=start + timedelta(hours=3), **kw) == "finished"
    assert effective_status("cancelled", now=start, **kw) == "cancelled"
    kw["holders"] = 8
    assert effective_status("open", now=start - timedelta(hours=3), **kw) == "full"


def test_court_cost_peak_split() -> None:
    start = datetime(2026, 11, 19, 13, 30, tzinfo=UTC)  # 20:30 → 22:30 local
    cost = estimate_court_cost(
        start_at=start,
        end_at=start + timedelta(hours=2),
        courts=2,
        price_regular=90_000,
        price_peak=120_000,
        peak=["17:00", "22:00"],
    )
    # 1.5 h peak + 0.5 h regular per court
    assert cost == 2 * (3 * 60_000 + 45_000)
