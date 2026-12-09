"""F09 media upload contract (UC-09-02 steps 3–6) and F02 avatar (UC-02-02 step 2)."""

import uuid
from datetime import datetime

from pydantic import BaseModel, Field, model_validator

from app.models.enums import MediaKind, MediaPurpose, MediaStatus


class MediaUploadIn(BaseModel):
    kind: MediaKind
    mime: str = Field(max_length=64)
    size_bytes: int = Field(gt=0)
    duration_ms: int | None = Field(default=None, ge=0)
    sha256: str | None = Field(default=None, pattern=r"^[0-9a-fA-F]{64}$")
    purpose: MediaPurpose = "post"
    # Club the post will belong to: ``feed.post`` is checked there (required for posts).
    club_id: uuid.UUID | None = None

    @model_validator(mode="after")
    def _club_for_posts(self) -> "MediaUploadIn":
        if self.purpose == "post" and self.club_id is None:
            raise ValueError("club_id is required for post media")
        return self


class UploadPart(BaseModel):
    part_number: int
    url: str


class UploadTarget(BaseModel):
    method: str = "PUT"
    url: str | None = None  # single PUT (images, small videos)
    headers: dict[str, str] = {}
    expires_at: datetime
    part_size: int | None = None
    parts: list[UploadPart] = []  # multipart (videos), 8 MB each


class MediaOut(BaseModel):
    id: uuid.UUID
    kind: MediaKind
    purpose: MediaPurpose
    status: MediaStatus
    mime: str
    size_bytes: int
    width: int | None = None
    height: int | None = None
    duration_ms: int | None = None
    url: str | None = None  # image 2048 px WebP / video MP4 720p
    small_url: str | None = None  # image 1080 px WebP
    thumbnail_url: str | None = None
    hls_url: str | None = None
    failure_reason: str | None = None
    created_at: datetime


class MediaUploadOut(BaseModel):
    media: MediaOut
    upload: UploadTarget


class AvatarUploadIn(BaseModel):
    """F02 ``POST /me/avatar:upload-url``: an image upload with ``purpose='avatar'``."""

    mime: str = Field(max_length=64)
    size_bytes: int = Field(gt=0)
    sha256: str | None = Field(default=None, pattern=r"^[0-9a-fA-F]{64}$")
    kind: MediaKind = "image"

    def as_upload(self) -> MediaUploadIn:
        return MediaUploadIn(
            kind=self.kind,
            mime=self.mime,
            size_bytes=self.size_bytes,
            sha256=self.sha256,
            purpose="avatar",
        )


class AvatarIn(BaseModel):
    media_id: uuid.UUID
