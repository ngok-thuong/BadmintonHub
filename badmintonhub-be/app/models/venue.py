"""Venue module core tables (ERD §5, module M8): venues, courts. Booking tables are P1."""

import uuid
from typing import Any

from geoalchemy2 import Geography
from sqlalchemy import CheckConstraint, ForeignKey, Index, Integer, Numeric, String, Text
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, Timestamped, new_id
from app.models.enums import COURT_SURFACES, check_in


class Venue(Timestamped, Base):
    __tablename__ = "venues"
    __table_args__ = (Index("ix_venues_location", "location", postgresql_using="gist"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    name: Mapped[str] = mapped_column(String(120))
    address: Mapped[str] = mapped_column(String(200))
    district_code: Mapped[str | None] = mapped_column(String(32))
    location: Mapped[Any] = mapped_column(Geography("POINT", srid=4326, spatial_index=False))
    open_hours: Mapped[dict[str, Any] | None] = mapped_column(JSONB)
    amenities: Mapped[list[str]] = mapped_column(ARRAY(Text), default=list, server_default="{}")
    phone: Mapped[str | None] = mapped_column(String(20))
    rating_avg: Mapped[float | None] = mapped_column(Numeric(2, 1))
    review_count: Mapped[int] = mapped_column(Integer, default=0)
    is_partner: Mapped[bool] = mapped_column(default=False)
    # CANON prices (pricing_rules arrive with booking, P1); used for session cost estimates.
    price_regular: Mapped[int | None] = mapped_column(Integer)
    price_peak: Mapped[int | None] = mapped_column(Integer)


class Court(Timestamped, Base):
    __tablename__ = "courts"
    __table_args__ = (CheckConstraint(check_in("surface", COURT_SURFACES), name="surface"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=new_id)
    venue_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("venues.id", ondelete="CASCADE"), index=True
    )
    name: Mapped[str] = mapped_column(String(40))
    surface: Mapped[str] = mapped_column(String(8), default="pvc")
    active: Mapped[bool] = mapped_column(default=True)
