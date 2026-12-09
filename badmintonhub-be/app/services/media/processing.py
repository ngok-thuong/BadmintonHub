"""Media worker steps (F09 UC-09-02 step 6): images lose EXIF / GPS and get a 2048 px and a
1080 px WebP; videos are measured with ffprobe (≤ 60,5 s), transcoded to H.264/AAC 720p (MP4 +
HLS) with a WebP thumbnail.

``settings.media_transcoder``: ``ffmpeg`` runs the real tools, ``simulate`` copies the original
and trusts the declared duration (no ffmpeg on the host, unit tests), ``auto`` picks ffmpeg when
it is on PATH (decision D-09-02).
"""

import asyncio
import json
import shutil
from dataclasses import dataclass, field
from pathlib import Path

from app.core.config import settings
from app.services.media.storage import LocalStorage
from app.services.media.validate import VIDEO_MAX_MS, VIDEO_TOLERANCE_MS


class ProcessingError(Exception):
    def __init__(self, reason: str) -> None:
        super().__init__(reason)
        self.reason = reason


@dataclass
class Result:
    display_key: str | None = None
    small_key: str | None = None
    hls_key: str | None = None
    thumbnail_key: str | None = None
    width: int | None = None
    height: int | None = None
    duration_ms: int | None = None
    frames: list[str] = field(default_factory=list)


def use_ffmpeg() -> bool:
    mode = settings.media_transcoder
    if mode == "simulate":
        return False
    has = shutil.which("ffmpeg") is not None and shutil.which("ffprobe") is not None
    if mode == "ffmpeg" and not has:
        raise ProcessingError("TRANSCODER_MISSING")
    return has


async def _run(*args: str, limit_s: float = 300) -> bytes:
    proc = await asyncio.create_subprocess_exec(
        *args, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE
    )
    try:
        out, _err = await asyncio.wait_for(proc.communicate(), limit_s)
    except TimeoutError:
        proc.kill()
        raise ProcessingError("TRANSCODE_TIMEOUT") from None
    if proc.returncode != 0:
        raise ProcessingError("TRANSCODE_FAILED")
    return out


async def probe(path: Path) -> dict[str, object]:
    out = await _run(
        "ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams",
        str(path),
    )  # fmt: skip
    data: dict[str, object] = json.loads(out or b"{}")
    return data


def _video_stream(info: dict[str, object]) -> dict[str, object]:
    streams = info.get("streams") or []
    assert isinstance(streams, list)
    for s in streams:
        if isinstance(s, dict) and s.get("codec_type") == "video":
            return s
    raise ProcessingError("NO_VIDEO_STREAM")


def _dims(s: dict[str, object]) -> tuple[int | None, int | None]:
    w, h = s.get("width"), s.get("height")
    return (int(str(w)) if w else None, int(str(h)) if h else None)


def _fit(px: int) -> str:
    return f"scale=w='min({px},iw)':h='min({px},ih)':force_original_aspect_ratio=decrease"


def _square(px: int) -> str:
    return f"scale=w={px}:h={px}:force_original_aspect_ratio=increase,crop={px}:{px}"


async def process_image(st: LocalStorage, key: str, base: str, *, square: bool = False) -> Result:
    """``square``: F02 avatar, one 512×512 WebP (UC-02-02 step 2)."""
    display, small = f"{base}/display.webp", f"{base}/small.webp"
    if not use_ffmpeg():
        st.copy(key, display)
        st.copy(key, small)
        return Result(display_key=display, small_key=small, thumbnail_key=small, frames=[small])
    src = st.path(key)
    steps = (
        ((512, display, _square(512)), (512, small, _square(512)))
        if square
        else (
            (2048, display, _fit(2048)),
            (1080, small, _fit(1080)),
        )
    )
    for _px, out, vf in steps:
        dst = st.path(out)
        dst.parent.mkdir(parents=True, exist_ok=True)
        # -map_metadata -1: EXIF (GPS included) is dropped (BR-09-09)
        await _run(
            "ffmpeg", "-y", "-v", "error", "-i", str(src), "-map_metadata", "-1",
            "-vf", vf, "-frames:v", "1", "-c:v", "libwebp", "-quality", "82", str(dst),
        )  # fmt: skip
    w, h = _dims(_video_stream(await probe(st.path(display))))
    return Result(
        display_key=display, small_key=small, thumbnail_key=small, width=w, height=h,
        frames=[small],
    )  # fmt: skip


async def process_video(st: LocalStorage, key: str, base: str, declared_ms: int | None) -> Result:
    limit = VIDEO_MAX_MS + VIDEO_TOLERANCE_MS
    if not use_ffmpeg():
        if declared_ms is not None and declared_ms > limit:
            raise ProcessingError("MEDIA_DURATION_EXCEEDED")
        mp4 = f"{base}/720p.mp4"
        st.copy(key, mp4)
        return Result(display_key=mp4, duration_ms=declared_ms)
    src = st.path(key)
    info = await probe(src)
    fmt = info.get("format") or {}
    assert isinstance(fmt, dict)
    duration_ms = int(float(str(fmt.get("duration") or 0)) * 1000)
    if duration_ms > limit:
        raise ProcessingError("MEDIA_DURATION_EXCEEDED")
    vs = _video_stream(info)
    w, h = _dims(vs)
    mp4, playlist, thumb = f"{base}/720p.mp4", f"{base}/hls/index.m3u8", f"{base}/thumb.webp"
    hls_dir = st.path(playlist).parent
    hls_dir.mkdir(parents=True, exist_ok=True)
    scale = "scale=-2:'min(720,ih)'"
    # EC-07: always H.264/AAC, never the HEVC original
    common = ["-map", "0:v:0", "-map", "0:a:0?", "-vf", scale, "-c:v", "libx264",
              "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p", "-c:a", "aac",
              "-b:a", "128k", "-map_metadata", "-1"]  # fmt: skip
    await _run("ffmpeg", "-y", "-v", "error", "-i", str(src), *common,
               "-movflags", "+faststart", str(st.path(mp4)))  # fmt: skip
    await _run(
        "ffmpeg", "-y", "-v", "error", "-i", str(st.path(mp4)), "-c", "copy",
        "-f", "hls", "-hls_time", "4", "-hls_playlist_type", "vod",
        "-hls_segment_filename", str(hls_dir / "seg%03d.ts"), str(st.path(playlist)),
    )  # fmt: skip
    at = "1" if duration_ms > 1500 else "0"
    await _run(
        "ffmpeg", "-y", "-v", "error", "-ss", at, "-i", str(src), "-frames:v", "1",
        "-vf", _fit(1080), "-c:v", "libwebp", "-quality", "80", str(st.path(thumb)),
    )  # fmt: skip
    # BR-09-20: 1 frame every 2 s goes to moderation; the stub scores only the thumbnail.
    out = await probe(st.path(mp4))
    ow, oh = _dims(_video_stream(out))
    return Result(
        display_key=mp4,
        hls_key=playlist,
        thumbnail_key=thumb,
        width=ow or w,
        height=oh or h,
        duration_ms=duration_ms,
        frames=[thumb],
    )


async def moderate(frames: list[str]) -> float:
    """BR-09-20 image moderation. No provider is wired (Q-02): a fixed stub score."""
    return float(settings.media_moderation_stub_score) if frames else 0.0
