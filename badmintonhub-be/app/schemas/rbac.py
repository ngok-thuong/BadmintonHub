"""Roles / access / audit DTOs (F04 §7)."""

import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field

from app.models.enums import ClubRole, Standing

AuditCategory = Literal["roles", "members", "expense", "pro", "login"]


class PermissionOut(BaseModel):
    key: str
    group: str
    roles: list[str]
    restricted_allowed: bool
    guest: bool
    step_up: str | None
    overridable: bool
    override: str


class MyPermissionsOut(BaseModel):
    club_id: uuid.UUID
    member_id: uuid.UUID | None
    role: ClubRole | None
    role_label: str | None
    standing: Standing | None
    scope: dict[str, Any]
    permissions: list[str]


class RoleOption(BaseModel):
    role: ClubRole
    label: str
    selectable: bool
    lock_reason: Literal["requires_transfer", "debt_outstanding", "self"] | None = None
    default_scope: dict[str, Any]


class AccessOut(BaseModel):
    member_id: uuid.UUID
    user_id: uuid.UUID
    display_name: str | None
    role: ClubRole
    role_label: str
    scope: dict[str, Any]
    standing: Standing
    permissions: list[str]
    version: int = Field(description="Gửi lại trong If-Match khi PUT")
    roles: list[RoleOption]
    granted_at: datetime | None
    granted_by: uuid.UUID | None


class AccessPut(BaseModel):
    role: ClubRole
    scope: dict[str, Any] | None = None
    reason: str | None = Field(default=None, max_length=200)


class AuditOut(BaseModel):
    id: uuid.UUID
    seq: int
    code: str
    action: str
    category: AuditCategory | None
    target_type: str
    target_id: uuid.UUID | None
    actor_id: uuid.UUID | None
    actor_name: str | None
    before: dict[str, Any] | None
    after: dict[str, Any] | None
    auth_method: str
    step_up_id: uuid.UUID | None
    device: str | None
    ip_masked: str | None
    hash_short: str | None
    created_at: datetime


class ChainLink(BaseModel):
    id: uuid.UUID
    seq: int
    hash_short: str | None


class AuditDetailOut(AuditOut):
    hash: str | None
    prev_hash: str | None
    previous: ChainLink | None
    next: ChainLink | None


class AuditVerifyIn(BaseModel):
    to_seq: int | None = Field(default=None, ge=1)


class AuditVerifyOut(BaseModel):
    valid: bool
    checked: int
    broken_at_seq: int | None
    checkpoint_date: str | None = None
