"""Fund API schemas, receivables part (F08 UC-08-08…11): manual charges, debts, reminders,
grace periods and waivers."""

import uuid
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.models.enums import GraceStatus
from app.schemas.fund import ChargeOut

Money = int


class ManualChargeIn(BaseModel):
    user_ids: list[uuid.UUID] = Field(min_length=1, max_length=200)
    kind: Literal["monthly_dues", "other"]
    title: str = Field(min_length=1, max_length=80)
    amount: Money = Field(ge=1_000, le=100_000_000)
    period: str | None = Field(default=None, pattern=r"^\d{4}-(0[1-9]|1[0-2])$")
    due_date: date


class GraceBriefOut(BaseModel):
    id: uuid.UUID
    guarantor_id: uuid.UUID
    guarantor_name: str
    covered_amount: Money
    starts_at: datetime
    ends_at: datetime


class DebtRowOut(BaseModel):
    user_id: uuid.UUID
    member_id: uuid.UUID | None
    name: str
    debt: Money
    open_charges: int
    oldest_due: date | None
    overdue: bool
    standing: str | None
    grace: GraceBriefOut | None
    left_club: bool  # EC-03: debt stays visible after leaving


class MyDebtOut(BaseModel):
    debt: Money
    credit: Money
    oldest_due: date | None
    overdue: bool
    standing: str | None
    grace: GraceBriefOut | None
    charges: list[ChargeOut]


class RemindIn(BaseModel):
    user_ids: list[uuid.UUID] = Field(min_length=1, max_length=100)


class RemindSkipOut(BaseModel):
    user_id: uuid.UUID
    code: Literal["REMINDER_RATE_LIMITED", "NO_DEBT"]


class RemindOut(BaseModel):
    sent: list[uuid.UUID]
    skipped: list[RemindSkipOut]


class GraceIn(BaseModel):
    commit: bool = False  # the chairman ticks it himself (BR-08-36)
    note: str | None = Field(default=None, max_length=300)


class GraceOut(BaseModel):
    id: uuid.UUID
    fund_id: uuid.UUID
    user_id: uuid.UUID
    guarantor_id: uuid.UUID
    covered_amount: Money
    starts_at: datetime
    ends_at: datetime
    status: GraceStatus
    note: str | None
    charge_ids: list[uuid.UUID]
    guarantor_charge_id: uuid.UUID | None
    closed_at: datetime | None
    standing: str | None


class WaiveIn(BaseModel):
    amount: Money | None = Field(default=None, ge=1)  # None = waive everything left
    reason: str = Field(min_length=10, max_length=300)
