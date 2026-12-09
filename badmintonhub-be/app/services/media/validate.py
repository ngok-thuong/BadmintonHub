"""Upload limits and magic-byte sniffing (F09 BR-09-07…10, F02 UC-02-02 step 2)."""

from app.core.errors import AppError

MB = 1024 * 1024
IMAGE_MIMES = ("image/jpeg", "image/png", "image/heic", "image/heif", "image/webp")
VIDEO_MIMES = ("video/mp4", "video/quicktime")
IMAGE_MAX_BYTES = 10 * MB  # BR-09-09
AVATAR_MAX_BYTES = 5 * MB  # F02 UC-02-02
VIDEO_MAX_BYTES = 200 * MB  # BR-09-08
VIDEO_MAX_MS = 60_000
VIDEO_TOLERANCE_MS = 500  # ffprobe tolerance (BR-09-08)
PART_BYTES = 8 * MB  # BR-09-10 multipart part size
MAX_IMAGES = 10
EXT = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/heic": "heic",
    "image/heif": "heic",
    "image/webp": "webp",
    "video/mp4": "mp4",
    "video/quicktime": "mov",
}

_HEIF_BRANDS = {b"heic", b"heix", b"hevc", b"heim", b"heis", b"hevx", b"mif1", b"msf1"}
_MP4_BRANDS = {
    b"isom",
    b"iso2",
    b"iso4",
    b"iso5",
    b"iso6",
    b"mp41",
    b"mp42",
    b"avc1",
    b"M4V ",
    b"dash",
    b"MSNV",
}


def unsupported() -> AppError:
    return AppError(
        415,
        "MEDIA_UNSUPPORTED_TYPE",
        "Định dạng không được hỗ trợ. Ảnh: JPEG, PNG, HEIC, WebP. Video: MP4, MOV.",
    )


def check_declared(
    kind: str, mime: str, size_bytes: int, duration_ms: int | None, purpose: str
) -> None:
    allowed = IMAGE_MIMES if kind == "image" else VIDEO_MIMES
    if mime not in allowed or (purpose == "avatar" and kind != "image"):
        raise unsupported()
    cap = (
        AVATAR_MAX_BYTES
        if purpose == "avatar"
        else IMAGE_MAX_BYTES
        if kind == "image"
        else VIDEO_MAX_BYTES
    )
    if size_bytes > cap:
        raise AppError(
            413,
            "MEDIA_TOO_LARGE",
            f"Tệp vượt quá {cap // MB} MB.",
            {"max_bytes": cap},
        )
    if kind == "video" and duration_ms is not None and duration_ms > VIDEO_MAX_MS:
        raise duration_exceeded()


def duration_exceeded() -> AppError:
    return AppError(422, "MEDIA_DURATION_EXCEEDED", "Video tối đa 60 giây.")


def sniff(head: bytes) -> str | None:
    """MIME from the first bytes of the object (BR-09-10: never trust the declared type)."""
    if head.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return "image/webp"
    if head[4:8] == b"ftyp":
        brand = head[8:12]
        if brand in _HEIF_BRANDS:
            return "image/heic"
        if brand == b"qt  ":
            return "video/quicktime"
        if brand in _MP4_BRANDS or brand.startswith(b"3gp"):
            return "video/mp4"
        return None
    if head[4:8] in (b"moov", b"mdat", b"wide", b"free", b"skip"):
        return "video/quicktime"
    return None


def same_family(declared: str, sniffed: str | None) -> bool:
    if sniffed is None:
        return False
    if declared in ("image/heic", "image/heif"):
        return sniffed == "image/heic"
    if declared in VIDEO_MIMES:
        return sniffed in VIDEO_MIMES  # MOV and MP4 share the ISO container
    return declared == sniffed
