import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict

NotificationFilter = Literal["all", "session_match", "fund", "club"]


class NotificationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    category: str
    type: str
    title: str
    body: str
    data: dict[str, Any]
    read_at: datetime | None
    created_at: datetime
    club_id: uuid.UUID | None
    priority: str
    action_state: str | None


class UnreadCountOut(BaseModel):
    """F11 §7: per-tab unread counts (BR-11-19)."""

    total: int
    session_match: int
    fund: int
    club: int


class ReadAllIn(BaseModel):
    filter: NotificationFilter = "all"
    before: datetime | None = None  # BR-11-20: only notifications created before this instant


class ReadAllOut(BaseModel):
    updated: int
    unread: UnreadCountOut


class NotificationActionOut(BaseModel):
    """UC-11-03: the updated notification plus the source module's own response (e.g. the
    member count after an approval) so the card can show "Đã duyệt · CLB có 25 thành viên"."""

    notification: NotificationOut
    action_state: str
    result: dict[str, Any]
