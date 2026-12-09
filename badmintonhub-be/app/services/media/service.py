"""MediaService (MODULES §media): presign, verify on complete, process (worker), read URLs."""

import hashlib
import hmac
import json
import math
import uuid
from datetime import timedelta
from decimal import Decimal

import structlog
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.config import settings
from app.core.db import new_id, utcnow
from app.core.errors import AppError
from app.core.events import publish
from app.models import Post, PostMedia
from app.schemas.media import MediaOut, MediaUploadIn, MediaUploadOut, UploadPart, UploadTarget
from app.services.media import processing, storage, validate
from app.services.rbac.permissions import PermissionService

log = structlog.get_logger("media")
BLOCK_SCORE = 0.9  # BR-09-20


def media_not_found() -> AppError:
    return AppError(404, "NOT_FOUND", "Không tìm thấy tệp media.")


def read_url(key: str | None) -> str | None:
    if not key:
        return None
    ttl = settings.media_read_ttl_seconds
    if key.endswith(".m3u8"):
        return storage.url_for(key, "get", ttl, prefix=key.rsplit("/", 1)[0])
    return storage.url_for(key, "get", ttl)


def media_out(m: PostMedia) -> MediaOut:
    ready = m.status == "ready"
    return MediaOut(
        id=m.id,
        kind=m.kind,
        purpose=m.purpose,
        status=m.status,
        mime=m.mime,
        size_bytes=m.size_bytes,
        width=m.width,
        height=m.height,
        duration_ms=m.duration_ms,
        url=read_url(m.display_key) if ready else None,
        small_url=read_url(m.small_key) if ready else None,
        thumbnail_url=read_url(m.thumbnail_key) if ready else None,
        hls_url=read_url(m.hls_key) if ready else None,
        failure_reason=m.failure_reason,
        created_at=m.created_at,
    )


class MediaService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.st = storage.storage()

    # ------------------------------------------------------------------ presign
    async def create_upload(self, user_id: uuid.UUID, body: MediaUploadIn) -> MediaUploadOut:
        if body.purpose == "post":
            assert body.club_id is not None
            (await PermissionService(self.db).context(body.club_id, user_id)).require("feed.post")
        validate.check_declared(
            body.kind, body.mime, body.size_bytes, body.duration_ms, body.purpose
        )
        now = utcnow()
        mid = new_id()
        ext = validate.EXT[body.mime]
        key = f"uploads/{user_id}/{now:%Y}/{now:%m}/{mid}.{ext}"
        multipart = body.kind == "video"
        parts = math.ceil(body.size_bytes / validate.PART_BYTES) if multipart else 1
        m = PostMedia(
            id=mid,
            uploader_id=user_id,
            club_id=body.club_id,
            purpose=body.purpose,
            kind=body.kind,
            mime=body.mime,
            size_bytes=body.size_bytes,
            sha256=body.sha256.lower() if body.sha256 else None,
            status="uploading",
            storage_key=key,
            duration_ms=body.duration_ms,
            parts=parts,
            upload_expires_at=now + timedelta(seconds=settings.media_upload_ttl_seconds),
        )
        self.db.add(m)
        await self.db.flush()
        return MediaUploadOut(media=media_out(m), upload=self._target(m))

    def _target(self, m: PostMedia) -> UploadTarget:
        ttl = settings.media_upload_ttl_seconds
        url = storage.url_for(m.storage_key, "put", ttl)
        headers = {"Content-Type": m.mime}
        if m.kind != "video":
            return UploadTarget(url=url, headers=headers, expires_at=m.upload_expires_at)
        return UploadTarget(
            headers=headers,
            expires_at=m.upload_expires_at,
            part_size=validate.PART_BYTES,
            parts=[UploadPart(part_number=i, url=f"{url}&part={i}") for i in range(1, m.parts + 1)],
        )

    # ----------------------------------------------------------------- complete
    async def own(
        self, media_id: uuid.UUID, user_id: uuid.UUID, *, lock: bool = False
    ) -> PostMedia:
        q = select(PostMedia).where(PostMedia.id == media_id)
        if lock:
            q = q.with_for_update()
        m = await self.db.scalar(q)
        if m is None or m.uploader_id != user_id:
            raise media_not_found()
        return m

    async def _fail(self, m: PostMedia, reason: str) -> None:
        m.status, m.failure_reason = "failed", reason
        await self.db.flush()

    async def complete(self, media_id: uuid.UUID, user_id: uuid.UUID) -> MediaOut:
        m = await self.own(media_id, user_id, lock=True)
        if m.status != "uploading":
            return media_out(m)  # idempotent retry
        size = self.st.assemble(m.storage_key)
        if size is None:
            if m.upload_expires_at < utcnow():
                await self._fail(m, "MEDIA_UPLOAD_EXPIRED")
                raise AppError(
                    410, "MEDIA_UPLOAD_EXPIRED", "Liên kết tải lên đã hết hạn.", persist=True
                )
            raise AppError(409, "MEDIA_NOT_UPLOADED", "Chưa nhận được tệp, hãy tải lên lại.")
        if size != m.size_bytes:
            await self._fail(m, "MEDIA_SIZE_MISMATCH")
            raise AppError(
                422,
                "MEDIA_SIZE_MISMATCH",
                "Dung lượng tệp không khớp.",
                {"expected": m.size_bytes, "received": size},
                persist=True,
            )
        if not validate.same_family(m.mime, validate.sniff(self.st.head(m.storage_key))):
            await self._fail(m, "MEDIA_UNSUPPORTED_TYPE")
            err = validate.unsupported()
            err.persist = True
            raise err
        m.status = "processing"
        await self.db.flush()
        if settings.media_process == "inline":
            await self.process(m)
        else:
            await enqueue_process(m.id)
        return media_out(m)

    async def get(self, media_id: uuid.UUID, user_id: uuid.UUID) -> MediaOut:
        return media_out(await self.own(media_id, user_id))

    # ------------------------------------------------------------------ process
    async def process(self, m: PostMedia) -> None:
        """Worker step (UC-09-02 step 6). Never raises: the outcome is the media status."""
        if m.status != "processing":
            return
        base = m.storage_key.rsplit(".", 1)[0]
        try:
            if m.kind == "image":
                res = await processing.process_image(
                    self.st, m.storage_key, base, square=m.purpose == "avatar"
                )
            else:
                res = await processing.process_video(self.st, m.storage_key, base, m.duration_ms)
            score = await processing.moderate(res.frames)
        except processing.ProcessingError as e:
            log.info("media_failed", media_id=str(m.id), reason=e.reason)
            m.status, m.failure_reason = "failed", e.reason
        else:
            m.display_key, m.small_key = res.display_key, res.small_key
            m.hls_key, m.thumbnail_key = res.hls_key, res.thumbnail_key
            m.width, m.height = res.width, res.height
            m.duration_ms = res.duration_ms if res.duration_ms is not None else m.duration_ms
            m.moderation_score = Decimal(str(round(score, 3)))
            if score >= BLOCK_SCORE:
                m.status, m.failure_reason = "failed", "CONTENT_BLOCKED"
            else:
                m.status = "ready"
        m.processed_at = utcnow()
        self._publish(m)
        await self.db.flush()

    def _publish(self, m: PostMedia) -> None:
        publish(
            self.db,
            f"media.{m.status}",
            "media",
            m.id,
            {
                "uploader_id": str(m.uploader_id),
                "post_id": str(m.post_id) if m.post_id else None,
                "club_id": str(m.club_id) if m.club_id else None,
                "kind": m.kind,
                "purpose": m.purpose,
                "reason": m.failure_reason,
            },
        )

    async def apply_webhook(self, provider: str, raw: bytes, signature: str) -> None:
        secret = settings.media_webhook_secret
        if not secret:
            raise AppError(503, "WEBHOOK_DISABLED", "Webhook media chưa được cấu hình.")
        want = hmac.new(secret.encode(), raw, hashlib.sha256).hexdigest()
        if not hmac.compare_digest(signature.removeprefix("sha256="), want):
            raise AppError(401, "WEBHOOK_SIGNATURE_INVALID", "Chữ ký không hợp lệ.")
        try:
            data = json.loads(raw)
            media_id = uuid.UUID(str(data["media_id"]))
        except (ValueError, KeyError, TypeError):
            raise AppError(422, "VALIDATION_ERROR", "Dữ liệu webhook không hợp lệ.") from None
        m = await self.db.scalar(
            select(PostMedia).where(PostMedia.id == media_id).with_for_update()
        )
        if m is None:
            raise media_not_found()
        if m.status != "processing":
            return  # replay
        log.info("media_webhook", provider=provider, media_id=str(m.id))
        for k in ("display_key", "small_key", "hls_key", "thumbnail_key"):
            if isinstance(data.get(k), str):
                setattr(m, k, data[k])
        for k in ("width", "height", "duration_ms"):
            if isinstance(data.get(k), int):
                setattr(m, k, data[k])
        score = float(data.get("moderation_score") or 0)
        m.moderation_score = Decimal(str(round(score, 3)))
        if data.get("status") == "failed" or score >= BLOCK_SCORE:
            m.status = "failed"
            m.failure_reason = str(data.get("failure_reason") or "CONTENT_BLOCKED")[:48]
        elif (m.duration_ms or 0) > validate.VIDEO_MAX_MS + validate.VIDEO_TOLERANCE_MS:
            m.status, m.failure_reason = "failed", "MEDIA_DURATION_EXCEEDED"
        else:
            m.status = "ready"
        m.processed_at = utcnow()
        self._publish(m)
        await self.db.flush()


async def enqueue_process(media_id: uuid.UUID) -> None:
    from app.services.identity.email_delivery import _arq_pool

    pool = await _arq_pool()
    await pool.enqueue_job("media_process", str(media_id), _job_id=f"media:{media_id}")


async def process_job(sm: async_sessionmaker[AsyncSession], media_id: str) -> str:
    async with sm() as db:
        m = await db.scalar(
            select(PostMedia).where(PostMedia.id == uuid.UUID(media_id)).with_for_update()
        )
        if m is None:
            return "missing"
        await MediaService(db).process(m)
        await db.commit()
        return m.status


async def sweep_orphans(sm: async_sessionmaker[AsyncSession]) -> int:
    """BR-09-11 / NFR-09-04: post uploads never attached after 24 h are deleted."""
    cutoff = utcnow() - timedelta(hours=24)
    st = storage.storage()
    async with sm() as db:
        rows = (
            await db.scalars(
                select(PostMedia).where(
                    PostMedia.post_id.is_(None),
                    PostMedia.purpose == "post",
                    PostMedia.created_at < cutoff,
                )
            )
        ).all()
        # NFR-09-04: files of posts deleted more than 30 days ago
        old = (
            await db.scalars(
                select(PostMedia)
                .join(Post, Post.id == PostMedia.post_id)
                .where(
                    Post.status == "deleted",
                    Post.deleted_at < utcnow() - timedelta(days=30),
                )
            )
        ).all()
        for m in [*rows, *old]:
            st.delete(m.storage_key)
            st.delete(m.storage_key.rsplit(".", 1)[0])
            await db.delete(m)
        await db.commit()
        return len(rows) + len(old)
