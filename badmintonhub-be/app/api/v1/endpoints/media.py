"""F09 media (UC-09-02 steps 3–6) and F02 avatar (UC-02-02 step 2).

``/media/blob/...`` is the local-storage stand-in for the object store (D-09-01): the signed
query string is the only credential, exactly like an S3 presigned URL."""

import mimetypes
import uuid
from collections.abc import AsyncIterator
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Request, Response, status
from fastapi.responses import FileResponse

from app.core.config import settings
from app.core.deps import DbSession, Onboarded
from app.core.errors import AppError
from app.models import PlayerProfile
from app.schemas.media import AvatarIn, AvatarUploadIn, MediaOut, MediaUploadIn, MediaUploadOut
from app.services.media import storage
from app.services.media.service import MediaService, media_not_found


async def set_origin(request: Request) -> None:
    storage.request_origin.set(str(request.base_url).rstrip("/"))


router = APIRouter(tags=["media"], dependencies=[Depends(set_origin)])


@router.post("/media/uploads", response_model=MediaUploadOut, status_code=status.HTTP_201_CREATED)
async def create_upload(body: MediaUploadIn, auth: Onboarded, db: DbSession) -> MediaUploadOut:
    out = await MediaService(db).create_upload(auth.user.id, body)
    await db.commit()
    return out


@router.post("/media/uploads/{media_id}/complete", response_model=MediaOut)
async def complete_upload(media_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MediaOut:
    out = await MediaService(db).complete(media_id, auth.user.id)
    await db.commit()
    return out


@router.get("/media/{media_id}", response_model=MediaOut)
async def get_media(media_id: uuid.UUID, auth: Onboarded, db: DbSession) -> MediaOut:
    return await MediaService(db).get(media_id, auth.user.id)


# ---------------------------------------------------------------- F02 avatar
@router.post(
    "/me/avatar:upload-url", response_model=MediaUploadOut, status_code=status.HTTP_201_CREATED
)
async def avatar_upload_url(body: AvatarUploadIn, auth: Onboarded, db: DbSession) -> MediaUploadOut:
    """F02 alias of ``POST /media/uploads`` with ``purpose='avatar'``."""
    out = await MediaService(db).create_upload(auth.user.id, body.as_upload())
    await db.commit()
    return out


@router.put("/me/avatar", response_model=dict[str, str | None])
async def set_avatar(body: AvatarIn, auth: Onboarded, db: DbSession) -> dict[str, str | None]:
    svc = MediaService(db)
    m = await svc.own(body.media_id, auth.user.id)
    if m.purpose != "avatar" or m.status != "ready" or not m.small_key:
        raise AppError(409, "MEDIA_NOT_READY", "Ảnh chưa xử lý xong.")
    key = f"avatars/{auth.user.id}/{m.id}.webp"
    svc.st.copy(m.small_key, key)
    p = await db.get(PlayerProfile, auth.user.id)
    if p is None:
        raise media_not_found()
    old, p.avatar_key = p.avatar_key, key
    await db.commit()
    if old and old != key and old.startswith("avatars/"):
        svc.st.delete(old)
    return {"avatar_key": key, "avatar_url": public_url(key)}


@router.delete("/me/avatar", status_code=status.HTTP_204_NO_CONTENT)
async def delete_avatar(auth: Onboarded, db: DbSession) -> Response:
    p = await db.get(PlayerProfile, auth.user.id)
    if p is not None and p.avatar_key:
        old, p.avatar_key = p.avatar_key, None
        await db.commit()
        if old.startswith("avatars/"):
            storage.storage().delete(old)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


def public_url(key: str) -> str:
    base = (settings.media_base_url or storage.request_origin.get()).rstrip("/")
    return f"{base}{settings.api_v1_prefix}/media/public/{key}"


@router.get("/media/public/{key:path}", include_in_schema=False)
async def public_blob(key: str) -> Response:
    """``media-public`` bucket stand-in: avatars only (ASYNC-INTEGRATIONS §7)."""
    if not key.startswith("avatars/") or ".." in key:
        raise media_not_found()
    p = storage.storage().path(key)
    if not p.is_file():
        raise media_not_found()
    return FileResponse(
        p, media_type="image/webp", headers={"Cache-Control": "public, max-age=86400"}
    )


# ------------------------------------------------------- signed blob (dev S3)
@router.put("/media/blob/{key:path}", include_in_schema=False, status_code=200)
async def put_blob(
    key: str,
    request: Request,
    e: Annotated[int, Query()],
    s: Annotated[str, Query(max_length=64)],
    part: Annotated[int | None, Query(ge=1, le=100)] = None,
) -> Response:
    storage.verify("put", key, e, s)
    if not key.startswith("uploads/"):
        raise AppError(403, "MEDIA_URL_INVALID", "Đường dẫn media không hợp lệ.")
    target = f"{key}.part{part}" if part else key

    async def chunks() -> AsyncIterator[bytes]:
        async for c in request.stream():
            if c:
                yield c

    n = await storage.storage().put_stream(target, chunks(), settings.media_blob_max_bytes)
    return Response(status_code=200, headers={"ETag": f'"{n}"'})


@router.get("/media/blob/{key:path}", include_in_schema=False)
async def get_blob(
    key: str,
    e: Annotated[int, Query()],
    s: Annotated[str, Query(max_length=64)],
    p: Annotated[str | None, Query(max_length=512)] = None,
) -> Response:
    storage.verify("get", key, e, s, prefix=p)
    st = storage.storage()
    path = st.path(key)
    if not path.is_file():
        raise media_not_found()
    headers = {"Cache-Control": "private, max-age=3600"}
    if key.endswith(".m3u8"):
        # segments are referenced relatively: carry the prefix signature on every line
        q = f"e={e}&s={s}&p={p}" if p else f"e={e}&s={s}"
        lines = [
            ln if (not ln or ln.startswith("#")) else f"{ln}?{q}"
            for ln in path.read_text().splitlines()
        ]
        return Response(
            "\n".join(lines) + "\n", media_type="application/vnd.apple.mpegurl", headers=headers
        )
    ctype = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    if path.suffix == ".ts":
        ctype = "video/mp2t"
    return FileResponse(path, media_type=ctype, headers=headers)


# ------------------------------------------------- managed provider webhook (Q-02)
@router.post("/webhooks/media/{provider}", include_in_schema=True)
async def media_webhook(provider: str, request: Request, db: DbSession) -> dict[str, str]:
    """Result of a managed transcode / moderation job, signed ``X-Signature: sha256=<hex>``
    (HMAC-SHA256 of the raw body with ``MEDIA_WEBHOOK_SECRET``). Self-hosted ffmpeg (the MVP
    choice) never calls it."""
    raw = await request.body()
    await MediaService(db).apply_webhook(provider, raw, request.headers.get("x-signature", ""))
    await db.commit()
    return {"status": "ok"}
