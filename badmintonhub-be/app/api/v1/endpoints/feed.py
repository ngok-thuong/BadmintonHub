"""F09 feed (F09 §7): club / public feeds, posts, pins, hide, reactions, comments, reports."""

import uuid
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Header, Query, Request, Response, status

from app.api.v1.endpoints.clubs import actor_of
from app.api.v1.endpoints.media import set_origin
from app.core.deps import DbSession, Onboarded, RedisDep
from app.core.idempotency import Idempotency
from app.core.pagination import PageParams, page_params
from app.schemas.feed import (
    CommentCreate,
    CommentOut,
    CommentPage,
    CommentUpdate,
    FeedPage,
    HideIn,
    PinIn,
    PostCreate,
    PostOut,
    PostUpdate,
    ReactionIn,
    ReactionState,
    ReactorPage,
    ReportIn,
    ReportOut,
    ReportPage,
    ResolveIn,
)
from app.services.social.interactions import CommentService, ReactionService
from app.services.social.posts import PostService
from app.services.social.reports import ReportService

router = APIRouter(tags=["feed"], dependencies=[Depends(set_origin)])

IdemKey = Annotated[str | None, Header(alias="Idempotency-Key", max_length=64)]
Page = Annotated[PageParams, Depends(page_params)]
FeedType = Literal["all", "moment", "announcement", "find_partner", "qa"]


# ------------------------------------------------------------------- feeds
@router.get("/clubs/{club_id}/feed", response_model=FeedPage)
async def club_feed(
    club_id: uuid.UUID, auth: Onboarded, db: DbSession, page: Page, type: FeedType = "all"
) -> FeedPage:
    return await PostService(db).club_feed(club_id, auth.user.id, type, page)


@router.get("/feed/public", response_model=FeedPage)
async def public_feed(
    auth: Onboarded, db: DbSession, page: Page, club_id: uuid.UUID | None = None
) -> FeedPage:
    return await PostService(db).public_feed(auth.user.id, club_id, page)


# ------------------------------------------------------------------- posts
@router.post("/clubs/{club_id}/posts", response_model=PostOut, status_code=status.HTTP_201_CREATED)
async def create_post(
    club_id: uuid.UUID,
    body: PostCreate,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    idempotency_key: IdemKey = None,
) -> object:
    idem = await Idempotency.begin(db, auth.user.id, idempotency_key, request, body)
    if idem.replay is not None:
        return idem.replay
    out = await PostService(db).create(club_id, auth.user.id, body)
    await idem.store(201, out)
    await db.commit()
    return out


@router.get("/posts/{post_id}", response_model=PostOut)
async def get_post(post_id: uuid.UUID, auth: Onboarded, db: DbSession) -> PostOut:
    return await PostService(db).get(post_id, auth.user.id)


@router.patch("/posts/{post_id}", response_model=PostOut)
async def update_post(
    post_id: uuid.UUID, body: PostUpdate, auth: Onboarded, db: DbSession
) -> PostOut:
    out = await PostService(db).update(post_id, auth.user.id, body)
    await db.commit()
    return out


@router.delete("/posts/{post_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_post(
    post_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> Response:
    await PostService(db).delete(post_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/posts/{post_id}/hide", response_model=PostOut)
async def hide_post(
    post_id: uuid.UUID, body: HideIn, auth: Onboarded, db: DbSession, request: Request
) -> PostOut:
    out = await PostService(db).hide(post_id, auth.user.id, body, actor_of(request, auth))
    await db.commit()
    return out


@router.post("/posts/{post_id}/unhide", response_model=PostOut)
async def unhide_post(
    post_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> PostOut:
    out = await PostService(db).unhide(post_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return out


@router.post("/posts/{post_id}/pin", response_model=PostOut)
async def pin_post(
    post_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    request: Request,
    body: PinIn | None = None,
) -> PostOut:
    out = await PostService(db).pin(post_id, auth.user.id, body or PinIn(), actor_of(request, auth))
    await db.commit()
    return out


@router.delete("/posts/{post_id}/pin", response_model=PostOut)
async def unpin_post(
    post_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> PostOut:
    out = await PostService(db).unpin(post_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return out


# --------------------------------------------------------------- reactions
@router.put("/reactions", response_model=ReactionState)
async def put_reaction(
    body: ReactionIn, auth: Onboarded, db: DbSession, redis: RedisDep
) -> ReactionState:
    out = await ReactionService(db, redis).put(auth.user.id, body)
    await db.commit()
    return out


@router.delete("/reactions", response_model=ReactionState)
async def delete_reaction(
    auth: Onboarded,
    db: DbSession,
    target_type: Literal["post", "comment"],
    target_id: uuid.UUID,
) -> ReactionState:
    out = await ReactionService(db).remove(auth.user.id, target_type, target_id)
    await db.commit()
    return out


@router.get("/posts/{post_id}/reactions", response_model=ReactorPage)
async def post_reactions(
    post_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Page,
    kind: Literal["like", "fire", "shuttle", "haha"] | None = None,
) -> ReactorPage:
    return await ReactionService(db).reactors(post_id, auth.user.id, kind, page)


# ---------------------------------------------------------------- comments
@router.get("/posts/{post_id}/comments", response_model=CommentPage)
async def list_comments(
    post_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Page,
    sort: Literal["top", "new"] = "top",
) -> CommentPage:
    return await CommentService(db).page(post_id, auth.user.id, sort, page)


@router.get("/comments/{comment_id}/replies", response_model=CommentPage)
async def list_replies(
    comment_id: uuid.UUID, auth: Onboarded, db: DbSession, page: Page
) -> CommentPage:
    return await CommentService(db).replies(comment_id, auth.user.id, page)


@router.post(
    "/posts/{post_id}/comments", response_model=CommentOut, status_code=status.HTTP_201_CREATED
)
async def create_comment(
    post_id: uuid.UUID, body: CommentCreate, auth: Onboarded, db: DbSession, redis: RedisDep
) -> CommentOut:
    out = await CommentService(db, redis).create(post_id, auth.user.id, body)
    await db.commit()
    return out


@router.patch("/comments/{comment_id}", response_model=CommentOut)
async def update_comment(
    comment_id: uuid.UUID, body: CommentUpdate, auth: Onboarded, db: DbSession
) -> CommentOut:
    out = await CommentService(db).update(comment_id, auth.user.id, body.body)
    await db.commit()
    return out


@router.delete("/comments/{comment_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_comment(
    comment_id: uuid.UUID, auth: Onboarded, db: DbSession, request: Request
) -> Response:
    await CommentService(db).delete(comment_id, auth.user.id, actor_of(request, auth))
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/comments/{comment_id}/hide", response_model=CommentOut)
async def hide_comment(
    comment_id: uuid.UUID, body: HideIn, auth: Onboarded, db: DbSession, request: Request
) -> CommentOut:
    out = await CommentService(db).hide(
        comment_id, auth.user.id, body.reason_code, actor_of(request, auth)
    )
    await db.commit()
    return out


# ----------------------------------------------------------------- reports
@router.post("/reports", response_model=ReportOut, status_code=status.HTTP_201_CREATED)
async def create_report(body: ReportIn, auth: Onboarded, db: DbSession) -> ReportOut:
    out = await ReportService(db).create(auth.user.id, body)
    await db.commit()
    return out


@router.get("/clubs/{club_id}/reports", response_model=ReportPage)
async def report_queue(
    club_id: uuid.UUID,
    auth: Onboarded,
    db: DbSession,
    page: Page,
    status_: Annotated[
        Literal["open", "reviewed", "actioned", "dismissed", "all"], Query(alias="status")
    ] = "open",
) -> ReportPage:
    return await ReportService(db).queue(club_id, auth.user.id, status_, page)


@router.post("/reports/{report_id}/resolve", response_model=ReportOut)
async def resolve_report(
    report_id: uuid.UUID, body: ResolveIn, auth: Onboarded, db: DbSession, request: Request
) -> ReportOut:
    out = await ReportService(db).resolve(report_id, auth.user.id, body, actor_of(request, auth))
    await db.commit()
    return out
