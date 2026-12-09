"""Object storage for media (ASYNC-INTEGRATIONS §7, F09 BR-09-10).

``LocalStorage`` keeps objects under ``settings.media_local_dir`` and hands out HMAC-signed
URLs that the API serves itself (``/api/v1/media/blob/...``): a presigned PUT for uploads and a
signed GET for reads, both with an expiry. That is the dev / test / QA stand-in for S3 or MinIO
(decision D-09-01); the API never takes media bytes through a JSON endpoint and production
swaps in an S3 adapter with the same methods.
"""

import hashlib
import hmac
import shutil
import time
from collections.abc import AsyncIterator
from contextvars import ContextVar
from pathlib import Path
from urllib.parse import quote, urlencode

from app.core.config import settings
from app.core.errors import AppError

BLOB_PATH = "/media/blob/"
# Origin of the current request (set by a router dependency) for absolute media URLs.
request_origin: ContextVar[str] = ContextVar("media_request_origin", default="")


def _secret() -> bytes:
    return (settings.media_url_secret or settings.jwt_secret or "dev-media-secret").encode()


def sign(method: str, key: str, exp: int) -> str:
    msg = f"{method}:{key}:{exp}".encode()
    return hmac.new(_secret(), msg, hashlib.sha256).hexdigest()[:40]


def url_for(key: str, method: str, ttl_s: int, *, prefix: str | None = None) -> str:
    """Signed URL. ``prefix``: the signature covers every key under that directory (HLS
    playlists reference their segments relatively)."""
    exp = int(time.time()) + ttl_s
    scope = prefix if prefix is not None else key
    q = {"e": exp, "s": sign(method, scope, exp)}
    if prefix is not None:
        q["p"] = prefix
    base = (settings.media_base_url or request_origin.get()).rstrip("/")
    return f"{base}{settings.api_v1_prefix}{BLOB_PATH}{quote(key)}?{urlencode(q)}"


def verify(method: str, key: str, exp: int, sig: str, prefix: str | None = None) -> None:
    scope = key
    if prefix:
        if not key.startswith(prefix.rstrip("/") + "/"):
            raise AppError(403, "MEDIA_URL_INVALID", "Đường dẫn media không hợp lệ.")
        scope = prefix
    if not hmac.compare_digest(sign(method, scope, exp), sig or ""):
        raise AppError(403, "MEDIA_URL_INVALID", "Đường dẫn media không hợp lệ.")
    if exp < time.time():
        raise AppError(410, "MEDIA_UPLOAD_EXPIRED", "Đường dẫn đã hết hạn, hãy tải lại.")


class LocalStorage:
    def __init__(self, root: str | None = None) -> None:
        self.root = Path(root or settings.media_local_dir).resolve()

    def path(self, key: str) -> Path:
        p = (self.root / key).resolve()
        if self.root not in p.parents:
            raise AppError(403, "MEDIA_URL_INVALID", "Đường dẫn media không hợp lệ.")
        return p

    async def put_stream(self, key: str, chunks: AsyncIterator[bytes], max_bytes: int) -> int:
        p = self.path(key)
        p.parent.mkdir(parents=True, exist_ok=True)
        tmp = p.with_name(p.name + ".tmp")
        n = 0
        with tmp.open("wb") as f:
            async for c in chunks:
                n += len(c)
                if n > max_bytes:
                    f.close()
                    tmp.unlink(missing_ok=True)
                    raise AppError(413, "MEDIA_TOO_LARGE", "Tệp vượt quá dung lượng cho phép.")
                f.write(c)
        tmp.replace(p)
        return n

    def size(self, key: str) -> int | None:
        p = self.path(key)
        return p.stat().st_size if p.is_file() else None

    def head(self, key: str, n: int = 64) -> bytes:
        with self.path(key).open("rb") as f:
            return f.read(n)

    def parts(self, key: str) -> list[Path]:
        p = self.path(key)
        found = sorted(
            p.parent.glob(p.name + ".part*"),
            key=lambda x: int(x.name.rsplit(".part", 1)[1] or 0),
        )
        return [f for f in found if f.name.rsplit(".part", 1)[1].isdigit()]

    def assemble(self, key: str) -> int | None:
        """Multipart upload: concatenates ``key.part1..N`` into ``key``."""
        parts = self.parts(key)
        if not parts:
            return self.size(key)
        out = self.path(key)
        with out.open("wb") as f:
            for part in parts:
                with part.open("rb") as src:
                    shutil.copyfileobj(src, f)
                part.unlink()
        return out.stat().st_size

    def write_bytes(self, key: str, data: bytes) -> None:
        p = self.path(key)
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(data)

    def copy(self, src: str, dst: str) -> None:
        d = self.path(dst)
        d.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(self.path(src), d)

    def delete(self, key: str) -> None:
        p = self.path(key)
        if p.is_dir():
            shutil.rmtree(p, ignore_errors=True)
        else:
            p.unlink(missing_ok=True)
            for part in self.parts(key):
                part.unlink(missing_ok=True)


def storage() -> LocalStorage:
    if settings.media_storage != "local":
        raise RuntimeError(f"media storage {settings.media_storage!r} is not wired yet")
    return LocalStorage()
