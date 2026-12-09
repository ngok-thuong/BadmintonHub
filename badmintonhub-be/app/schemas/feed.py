"""F09 feed contract: posts, comments, reactions, reports (F09 §7)."""

import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.models.enums import (
    PostStatus,
    PostType,
    PostVisibility,
    ReportReason,
    ReportStatus,
)
from app.schemas.media import MediaOut

ReactionCounts = dict[str, int]  # like / fire / shuttle / haha


class FeedAuthor(BaseModel):
    id: uuid.UUID | None
    display_name: str
    avatar_key: str | None = None
    role: str | None = None  # chairman | treasurer | pro_committee | member (None: left)
    role_label: str | None = None
    rating: int | None = None
    tier: str | None = None
    deleted: bool = False  # UC-09-06 A6 "Người dùng đã xoá"


class PlayerMini(BaseModel):
    id: uuid.UUID
    display_name: str


class MatchCard(BaseModel):
    id: uuid.UUID
    event_type: str
    status: str  # EC-03: disputed / void still render, with a label
    team_a: list[PlayerMini]
    team_b: list[PlayerMini]
    winner_team: str | None
    score: str  # games won "2–1"
    games: list[str]  # "21–18"
    author_delta: int | None  # Elo change of the post author
    played_at: datetime | None
    venue_name: str | None


class SessionCard(BaseModel):
    id: uuid.UUID
    title: str
    start_at: datetime
    slots_taken: int
    slots_total: int
    price_per_person: int | None


class VenueRef(BaseModel):
    id: uuid.UUID
    name: str


class TaggedUser(BaseModel):
    id: uuid.UUID
    display_name: str
    is_member: bool  # EC-05: the chip stays, without a profile link


class PostCan(BaseModel):
    edit: bool = False
    delete: bool = False
    pin: bool = False
    hide: bool = False
    comment: bool = False
    react: bool = False
    report: bool = False


class PostOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID
    club_name: str
    type: PostType
    body: str | None
    status: PostStatus
    visibility: PostVisibility
    allow_comments: bool
    pinned: bool
    pinned_until: datetime | None
    created_at: datetime
    edited_at: datetime | None
    author: FeedAuthor
    media: list[MediaOut]
    processing: bool  # some media not ready yet (A3: only the author sees it)
    media_failed: bool
    match: MatchCard | None
    venue: VenueRef | None
    session: SessionCard | None
    tagged: list[TaggedUser]
    reaction_count: int
    reactions: ReactionCounts
    my_reaction: str | None
    comment_count: int
    hidden_reason: str | None = None  # A4: only author / moderator get hidden posts
    can: PostCan


class FeedPage(BaseModel):
    items: list[PostOut]
    next_cursor: str | None = None


class PostCreate(BaseModel):
    type: PostType = "moment"
    body: str | None = Field(default=None, max_length=5000)  # 1.000 checked by the service
    media_ids: list[uuid.UUID] = Field(default_factory=list, max_length=30)
    match_id: uuid.UUID | None = None
    venue_id: uuid.UUID | None = None
    session_id: uuid.UUID | None = None
    tagged_user_ids: list[uuid.UUID] = Field(default_factory=list, max_length=50)
    visibility: PostVisibility = "club"
    allow_comments: bool = True
    notify_members: bool = False


class PostUpdate(BaseModel):
    body: str | None = Field(default=None, max_length=5000)
    tagged_user_ids: list[uuid.UUID] | None = Field(default=None, max_length=50)
    venue_id: uuid.UUID | None = None
    allow_comments: bool | None = None
    visibility: PostVisibility | None = None


class HideIn(BaseModel):
    reason_code: str | None = Field(default=None, max_length=32)
    note: str | None = Field(default=None, max_length=300)


class PinIn(BaseModel):
    pinned_until: datetime | None = None


class ReactionIn(BaseModel):
    target_type: Literal["post", "comment"]
    target_id: uuid.UUID
    kind: str = Field(max_length=16)  # REACTION_KIND_INVALID instead of a schema error


class ReactionState(BaseModel):
    target_type: str
    target_id: uuid.UUID
    my_reaction: str | None
    reaction_count: int
    reactions: ReactionCounts


class ReactorOut(BaseModel):
    user: FeedAuthor
    kind: str
    created_at: datetime


class ReactorPage(BaseModel):
    items: list[ReactorOut]
    counts: ReactionCounts
    total: int
    next_cursor: str | None = None


class CommentCan(BaseModel):
    edit: bool = False
    delete: bool = False
    hide: bool = False
    report: bool = False
    reply: bool = False


class CommentOut(BaseModel):
    id: uuid.UUID
    post_id: uuid.UUID
    parent_id: uuid.UUID | None
    author: FeedAuthor
    is_post_author: bool
    body: str | None  # None when deleted ("Bình luận đã bị xoá") or hidden for others
    deleted: bool
    hidden: bool
    edited: bool
    reaction_count: int
    my_reaction: str | None
    reply_count: int
    replies: list["CommentOut"] = []
    more_replies: int = 0
    created_at: datetime
    can: CommentCan


class CommentPage(BaseModel):
    items: list[CommentOut]
    next_cursor: str | None = None
    total: int = 0  # posts.comment_count


class CommentCreate(BaseModel):
    body: str = Field(max_length=2000)  # 500 checked by the service (COMMENT_BODY_INVALID)
    parent_id: uuid.UUID | None = None


class CommentUpdate(BaseModel):
    body: str = Field(max_length=2000)


class ReportIn(BaseModel):
    target_type: Literal["post", "comment", "user"]
    target_id: uuid.UUID
    reason: Literal["spam", "harassment", "sensitive", "violence", "misinformation", "other"]
    note: str | None = Field(default=None, max_length=300)


class ReportTarget(BaseModel):
    type: str
    id: uuid.UUID
    post_id: uuid.UUID | None = None
    author: FeedAuthor | None = None
    excerpt: str | None = None
    status: str | None = None  # post / comment status (hidden after auto-hide)
    auto_hidden: bool = False
    report_count: int = 0  # distinct reporters, identities never exposed (BR-09-25)


class ReportOut(BaseModel):
    id: uuid.UUID
    club_id: uuid.UUID | None
    target: ReportTarget
    reason: ReportReason
    note: str | None
    status: ReportStatus
    resolution: str | None
    created_at: datetime
    handled_at: datetime | None
    # UC-09-07 step 3: offer to block the author (UC-02-07)
    suggest_block_user_id: uuid.UUID | None = None


class ReportPage(BaseModel):
    items: list[ReportOut]
    next_cursor: str | None = None


class ResolveIn(BaseModel):
    action: Literal["dismiss", "hide"]
    note: str | None = Field(default=None, max_length=300)
