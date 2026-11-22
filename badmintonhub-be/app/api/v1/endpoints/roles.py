"""Permissions catalogue, member access (roles / scope) and audit log reads (F04 §7)."""

import uuid
from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Request

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import IfMatch, actor_of
from app.core.deps import Current, DbSession, Onboarded, StepUpToken
from app.core.pagination import Page, PageParams, page_params
from app.schemas.rbac import (
    AccessOut,
    AccessPut,
    AuditCategory,
    AuditDetailOut,
    AuditOut,
    AuditVerifyIn,
    AuditVerifyOut,
    MyPermissionsOut,
    PermissionOut,
)
from app.services.rbac.roles import AuditReadService, RoleService, permission_catalogue
from app.services.rbac.step_up import StepUpService

router = APIRouter(tags=["roles"])


@router.get("/permissions", response_model=list[PermissionOut])
async def list_permissions(_: Current) -> list[PermissionOut]:
    return permission_catalogue()


@router.get("/clubs/{club_id}/permissions/me", response_model=MyPermissionsOut)
async def my_permissions(club_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MyPermissionsOut:
    return await RoleService(db).my_permissions(club_id, auth.user.id)


@router.get("/clubs/{club_id}/members/{member_id}/access", response_model=AccessOut)
async def get_access(
    club_id: uuid.UUID, member_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> AccessOut:
    return await RoleService(db).get_access(club_id, member_id, auth.user.id)


@router.put("/clubs/{club_id}/members/{member_id}/access", response_model=AccessOut)
async def put_access(
    club_id: uuid.UUID,
    member_id: uuid.UUID,
    body: AccessPut,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    if_match: IfMatch = None,
    step_up_token: StepUpToken = None,
) -> AccessOut:
    res = await RoleService(db).update_access(
        club_id,
        member_id,
        auth.user,
        body,
        if_match,
        StepUpService(db, otp),
        step_up_token,
        actor_of(request, auth),
    )
    await db.commit()
    return res


# ------------------------------------------------------------------- audit
@router.get("/clubs/{club_id}/audit-logs", response_model=Page[AuditOut])
async def list_audit_logs(
    club_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    category: AuditCategory | None = None,
    actor_id: uuid.UUID | None = None,
    target_id: uuid.UUID | None = None,
    from_: Annotated[datetime | None, Query(alias="from")] = None,
    to: datetime | None = None,
) -> Page[AuditOut]:
    return await AuditReadService(db).list(
        club_id,
        auth.user.id,
        category=category,
        actor_id=actor_id,
        target_id=target_id,
        from_=from_,
        to=to,
        page=page,
    )


@router.get("/clubs/{club_id}/audit-logs/{audit_id}", response_model=AuditDetailOut)
async def get_audit_log(
    club_id: uuid.UUID, audit_id: uuid.UUID, auth: Onboarded, db: DbSession
) -> AuditDetailOut:
    return await AuditReadService(db).detail(club_id, audit_id, auth.user.id)


@router.post("/clubs/{club_id}/audit-logs/verify", response_model=AuditVerifyOut)
async def verify_audit_chain(
    club_id: uuid.UUID, body: AuditVerifyIn, auth: Onboarded, db: DbSession
) -> AuditVerifyOut:
    return await AuditReadService(db).verify(club_id, auth.user.id, body.to_seq)
