"""Venue CSV import for platform admins (F07 UC-07-08, ``POST /admin/venues/import``).

Columns (header row required, UTF-8)::

    name,address,district_code,lat,lng,courts,price_regular,price_peak,peak_from,peak_to,
    open,close,phone,is_partner,amenities

``amenities`` is ``;``-separated. A row matching an existing venue (same name + address,
case-insensitive) updates it; a price change closes the running rules yesterday and starts new
ones today, so existing bookings keep their snapshot price (BR-07-06).
"""

import csv
import io
import json
from dataclasses import dataclass, field
from datetime import time, timedelta

import structlog
from geoalchemy2 import Geography
from sqlalchemy import cast, func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import AppError
from app.models import Court, PricingRule, User, Venue
from app.schemas.booking import ImportReport, ImportRowError
from app.services.venues.booking import local_day

log = structlog.get_logger("platform_admin")

REQUIRED = ("name", "address", "lat", "lng", "courts", "price_regular", "price_peak")
MAX_ROWS = 2000


def require_platform_admin(user: User) -> None:
    """``platform.venue.manage``: no platform roles table yet, the admins are configured by
    email (``PLATFORM_ADMIN_EMAILS``)."""
    allowed = {e.strip().lower() for e in settings.platform_admin_emails.split(",") if e.strip()}
    if not user.email or user.email.lower() not in allowed:
        raise AppError(
            403,
            "PERMISSION_DENIED",
            "Bạn không có quyền quản trị dữ liệu sân.",
            {"permission": "platform.venue.manage"},
        )


def _hhmm(raw: str) -> time:
    h, m = raw.strip().split(":")
    t = time(int(h), int(m))
    if t.minute % 30:
        raise ValueError
    return t


@dataclass
class Row:
    n: int
    name: str
    address: str
    district_code: str | None
    lat: float
    lng: float
    courts: int
    price_regular: int
    price_peak: int
    peak_from: time
    peak_to: time
    open: time
    close: time
    phone: str | None
    is_partner: bool
    amenities: list[str] = field(default_factory=list)


def parse(text: str) -> tuple[list[Row], list[ImportRowError]]:
    rows: list[Row] = []
    errors: list[ImportRowError] = []
    reader = csv.DictReader(io.StringIO(text.lstrip("﻿")))
    missing = [c for c in REQUIRED if c not in (reader.fieldnames or [])]
    if missing:
        return [], [
            ImportRowError(row=1, field=c, code="MISSING_COLUMN", message="Thiếu cột")
            for c in missing
        ]
    seen: set[tuple[str, str]] = set()
    for i, raw in enumerate(reader, start=2):
        if i - 1 > MAX_ROWS:
            errors.append(
                ImportRowError(row=i, field="", code="TOO_MANY_ROWS", message="Tối đa 2000 dòng")
            )
            break
        r = {k: (v or "").strip() for k, v in raw.items() if k}

        def err(f: str, code: str, msg: str, _i: int = i) -> None:
            errors.append(ImportRowError(row=_i, field=f, code=code, message=msg))

        bad = False
        for c in REQUIRED:
            if not r.get(c):
                err(c, "REQUIRED", "Bắt buộc")
                bad = True
        if bad:
            continue
        try:
            lat, lng = float(r["lat"]), float(r["lng"])
            if not (-90 <= lat <= 90 and -180 <= lng <= 180):
                raise ValueError
        except ValueError:
            err("lat", "INVALID_LOCATION", "Toạ độ không hợp lệ")
            continue
        try:
            courts, regular, peak = int(r["courts"]), int(r["price_regular"]), int(r["price_peak"])
            if not (1 <= courts <= 40) or regular <= 0 or peak <= 0:
                raise ValueError
        except ValueError:
            err("courts", "INVALID_NUMBER", "Số sân / giá không hợp lệ")
            continue
        if peak <= regular:
            err("price_peak", "PEAK_NOT_HIGHER", "Giá cao điểm phải cao hơn giá thường")
            continue
        try:
            pf, pt = _hhmm(r.get("peak_from") or "17:00"), _hhmm(r.get("peak_to") or "21:00")
            op, cl = _hhmm(r.get("open") or "05:00"), _hhmm(r.get("close") or "23:00")
        except ValueError:
            err("open", "INVALID_TIME", "Giờ phải dạng HH:MM theo mốc 30 phút")
            continue
        if not (op < pf < pt <= cl):
            err("peak_from", "PRICING_GAP", "Khung cao điểm phải nằm trong giờ mở cửa")
            continue
        key = (r["name"].lower(), r["address"].lower())
        if key in seen:
            err("name", "DUPLICATE_ROW", "Trùng dòng phía trên")
            continue
        seen.add(key)
        rows.append(
            Row(
                n=i,
                name=r["name"][:120],
                address=r["address"][:200],
                district_code=r.get("district_code") or None,
                lat=lat,
                lng=lng,
                courts=courts,
                price_regular=regular,
                price_peak=peak,
                peak_from=pf,
                peak_to=pt,
                open=op,
                close=cl,
                phone=(r.get("phone") or None),
                is_partner=(r.get("is_partner") or "").lower() in ("1", "true", "yes", "x"),
                amenities=[a.strip() for a in (r.get("amenities") or "").split(";") if a.strip()],
            )
        )
    return rows, errors


def _rules(r: Row) -> list[tuple[time, time, int, bool]]:
    out = []
    if r.open < r.peak_from:
        out.append((r.open, r.peak_from, r.price_regular, False))
    out.append((r.peak_from, r.peak_to, r.price_peak, True))
    if r.peak_to < r.close:
        out.append((r.peak_to, r.close, r.price_regular, False))
    return out


async def import_csv(db: AsyncSession, user: User, text: str, dry_run: bool) -> ImportReport:
    require_platform_admin(user)
    rows, errors = parse(text)
    total = len(rows) + len({e.row for e in errors})
    report = ImportReport(dry_run=dry_run, rows=total, valid=len(rows), errors=errors)
    if dry_run:
        return report
    if errors:
        raise AppError(
            422,
            "IMPORT_INVALID",
            "File có dòng lỗi, chưa ghi gì. Hãy chạy thử (dry_run) để xem chi tiết.",
            {"errors": [e.model_dump() for e in errors[:100]]},
        )
    today = local_day(utcnow())
    for r in rows:
        v = await db.scalar(
            select(Venue).where(
                func.lower(Venue.name) == r.name.lower(),
                func.lower(Venue.address) == r.address.lower(),
            )
        )
        hours = {
            "daily": [r.open.strftime("%H:%M"), r.close.strftime("%H:%M")],
            "peak": [r.peak_from.strftime("%H:%M"), r.peak_to.strftime("%H:%M")],
        }
        point = cast(func.ST_SetSRID(func.ST_MakePoint(r.lng, r.lat), 4326), Geography(srid=4326))
        if v is None:
            v = Venue(
                name=r.name,
                address=r.address,
                district_code=r.district_code,
                location=point,
                open_hours=hours,
                amenities=r.amenities,
                phone=r.phone,
                review_count=0,
                is_partner=r.is_partner,
                price_regular=r.price_regular,
                price_peak=r.price_peak,
            )
            db.add(v)
            await db.flush()
            for k in range(1, r.courts + 1):
                db.add(Court(venue_id=v.id, name=f"Sân {k}", surface="pvc", active=True))
            report.created += 1
            changed_price = True
        else:
            changed_price = (
                v.price_regular,
                v.price_peak,
                json.dumps(v.open_hours, sort_keys=True),
            ) != (
                r.price_regular,
                r.price_peak,
                json.dumps(hours, sort_keys=True),
            )
            v.address, v.district_code, v.location = r.address, r.district_code, point
            v.open_hours, v.amenities, v.phone = hours, r.amenities, r.phone
            v.is_partner, v.price_regular, v.price_peak = (
                r.is_partner,
                r.price_regular,
                r.price_peak,
            )
            have = int(
                await db.scalar(
                    select(func.count()).select_from(Court).where(Court.venue_id == v.id)
                )
                or 0
            )
            for k in range(have + 1, r.courts + 1):
                db.add(Court(venue_id=v.id, name=f"Sân {k}", surface="pvc", active=True))
            report.updated += 1
            if changed_price:
                await db.execute(
                    update(PricingRule)
                    .where(
                        PricingRule.venue_id == v.id,
                        (PricingRule.valid_to.is_(None)) | (PricingRule.valid_to >= today),
                    )
                    .values(valid_to=today - timedelta(days=1))
                )
        if changed_price:
            for a, b, price, peak in _rules(r):
                db.add(
                    PricingRule(
                        venue_id=v.id,
                        weekday_mask=127,
                        start_time=a,
                        end_time=b,
                        price_per_hour=price,
                        is_peak=peak,
                        valid_from=today,
                    )
                )
    await db.flush()
    # BR-07-22: platform admin trail (not the clubs' audit_logs).
    log.info(
        "venue_import",
        admin_id=str(user.id),
        created=report.created,
        updated=report.updated,
        rows=report.rows,
    )
    return report
