"""/clubs/{id}/members (F03 UC-03-08, 09)."""

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Request, Response, status

from app.api.v1.endpoints.auth import Otp
from app.api.v1.endpoints.clubs import actor_of
from app.core.deps import DbSession, Onboarded, StepUpToken
from app.core.pagination import Page, PageParams, page_params
from app.schemas.club import MemberFilter, MemberOut, MemberStatsOut, RemoveMemberIn
from app.services.clubs.members import MemberDirectoryService
from app.services.rbac.step_up import StepUpService

router = APIRouter(prefix="/clubs/{club_id}/members", tags=["members"])


@router.get("", response_model=Page[MemberOut])
async def list_members(
    club_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Annotated[PageParams, Depends(page_params)],
    filter_: Annotated[MemberFilter, Query(alias="filter")] = "all",
    q: Annotated[str | None, Query(max_length=50)] = None,
) -> Page[MemberOut]:
    res = await MemberDirectoryService(db).list(club_id, auth.user.id, filter_, q, page)
    await db.commit()
    return res


@router.get("/stats", response_model=MemberStatsOut)
async def member_stats(club_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MemberStatsOut:
    return await MemberDirectoryService(db).stats(club_id, auth.user.id)


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
async def leave_club(
    club_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> Response:
    await MemberDirectoryService(db).leave(club_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{member_id}:remove", status_code=status.HTTP_204_NO_CONTENT)
async def remove_member(
    club_id: uuid.UUID,
    member_id: uuid.UUID,
    body: RemoveMemberIn,
    auth: Onboarded,
    db: DbSession,
    otp: Otp,
    request: Request,
    step_up_token: StepUpToken = None,
) -> Response:
    await MemberDirectoryService(db).remove(
        club_id,
        member_id,
        auth.user,
        body,
        StepUpService(db, otp),
        step_up_token,
        actor_of(request, auth),
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
