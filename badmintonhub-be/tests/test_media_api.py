"""F09 media (UC-09-02 steps 3–6, BR-09-07…12): presign, signed blob URLs, complete checks,
processing (simulated and real ffmpeg), sweep, managed-provider webhook, F02 avatar."""

import hashlib
import hmac
import json
import shutil
import subprocess
from datetime import timedelta
from pathlib import Path

import pytest
from sqlalchemy import select, update

from app.core.config import settings
from app.core.db import utcnow
from app.models import PlayerProfile, PostMedia
from app.services.media import storage
from app.services.media.validate import sniff
from app.workers.jobs.feed import sweep_media
from tests.feed_helpers import API, JPEG, MP4, PNG, feed_club, ok_post, post, upload

has_ffmpeg = shutil.which("ffmpeg") is not None and shutil.which("ffprobe") is not None
needs_ffmpeg = pytest.mark.skipif(not has_ffmpeg, reason="ffmpeg not installed")


def test_magic_bytes():
    assert sniff(JPEG) == "image/jpeg" and sniff(PNG) == "image/png"
    assert sniff(b"RIFF\x00\x00\x00\x00WEBPVP8 ") == "image/webp"
    assert sniff(b"\x00\x00\x00\x18ftypheic") == "image/heic"
    assert sniff(MP4) == "video/mp4" and sniff(b"\x00\x00\x00\x14ftypqt  ") == "video/quicktime"
    assert sniff(b"GIF89a") is None and sniff(b"<html>") is None


async def test_image_upload_complete_ready_and_signed_read(client, sessionmaker):
    w = await feed_club(sessionmaker)
    m = await upload(client, w["bp"]["h"], w["club"])
    assert m["status"] == "ready" and m["kind"] == "image"
    assert m["url"] and m["thumbnail_url"] and "/media/blob/" in m["url"]
    # Absolute: a relative URL would resolve against the web app origin, not the API.
    assert m["url"].startswith("http") and m["thumbnail_url"].startswith("http")
    r = await client.get(m["url"])
    assert r.status_code == 200 and r.content == JPEG
    # tampered signature / someone else's media
    assert (await client.get(m["url"].replace("s=", "s=0"))).status_code == 403
    r = await client.get(f"{API}/media/{m['id']}", headers=w["vd"]["h"])
    assert r.status_code == 404 and r.json()["code"] == "NOT_FOUND"
    r = await client.get(f"{API}/media/{m['id']}", headers=w["bp"]["h"])
    assert r.status_code == 200 and r.json()["status"] == "ready"
    # complete is idempotent
    r = await client.post(f"{API}/media/uploads/{m['id']}/complete", headers=w["bp"]["h"])
    assert r.status_code == 200 and r.json()["status"] == "ready"


async def test_declared_limits_and_permissions(client, sessionmaker):
    w = await feed_club(sessionmaker)
    h, url = w["bp"]["h"], f"{API}/media/uploads"
    base = {"kind": "image", "mime": "image/jpeg", "club_id": w["club"]}
    r = await client.post(url, headers=h, json={**base, "size_bytes": 11 * 1024 * 1024})
    assert r.status_code == 413 and r.json()["code"] == "MEDIA_TOO_LARGE"
    r = await client.post(url, headers=h, json={**base, "mime": "image/gif", "size_bytes": 10})
    assert r.status_code == 415 and r.json()["code"] == "MEDIA_UNSUPPORTED_TYPE"
    video = {"kind": "video", "mime": "video/mp4", "club_id": w["club"], "size_bytes": 1000}
    r = await client.post(url, headers=h, json={**video, "duration_ms": 75_000})
    assert r.status_code == 422 and r.json()["code"] == "MEDIA_DURATION_EXCEEDED"
    r = await client.post(url, headers=h, json={**video, "size_bytes": 201 * 1024 * 1024})
    assert r.status_code == 413
    r = await client.post(url, headers=w["pa"]["h"], json={**base, "size_bytes": 10})
    assert r.status_code == 403 and r.json()["code"] == "NOT_A_MEMBER"
    r = await client.post(
        url, headers=h, json={"kind": "image", "mime": "image/jpeg", "size_bytes": 9}
    )
    assert r.status_code == 422  # club_id required for post media


async def test_complete_checks_size_magic_and_expiry(client, sessionmaker):
    w = await feed_club(sessionmaker)
    h = w["bp"]["h"]
    # size mismatch → failed
    j = await upload(client, h, w["club"], complete=False)
    key = (await _media(sessionmaker, j["media"]["id"])).storage_key
    storage.storage().write_bytes(key, JPEG + b"extra")
    r = await client.post(f"{API}/media/uploads/{j['media']['id']}/complete", headers=h)
    assert r.status_code == 422 and r.json()["code"] == "MEDIA_SIZE_MISMATCH"
    assert (await _media(sessionmaker, j["media"]["id"])).status == "failed"
    # declared JPEG, actually a PNG → 415
    j = await upload(client, h, w["club"], PNG, complete=False)
    r = await client.post(f"{API}/media/uploads/{j['media']['id']}/complete", headers=h)
    assert r.status_code == 415 and r.json()["code"] == "MEDIA_UNSUPPORTED_TYPE"
    # nothing uploaded yet, then the URL expires
    r = await client.post(
        f"{API}/media/uploads",
        headers=h,
        json={"kind": "image", "mime": "image/jpeg", "size_bytes": 50, "club_id": w["club"]},
    )
    mid = r.json()["media"]["id"]
    r = await client.post(f"{API}/media/uploads/{mid}/complete", headers=h)
    assert r.status_code == 409 and r.json()["code"] == "MEDIA_NOT_UPLOADED"
    async with sessionmaker() as s:
        await s.execute(
            update(PostMedia)
            .where(PostMedia.id == mid)
            .values(upload_expires_at=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    r = await client.post(f"{API}/media/uploads/{mid}/complete", headers=h)
    assert r.status_code == 410 and r.json()["code"] == "MEDIA_UPLOAD_EXPIRED"


async def test_blob_put_rejects_expired_or_foreign_urls(client, sessionmaker):
    w = await feed_club(sessionmaker)
    j = await upload(client, w["bp"]["h"], w["club"], complete=False)
    url = j["upload"]["url"]
    other = url.replace("uploads/", "uploads/x", 1)
    assert (await client.put(other, content=JPEG)).status_code == 403
    expired = storage.url_for("uploads/a/b.jpg", "put", -10)
    r = await client.put(expired, content=JPEG)
    assert r.status_code == 410 and r.json()["code"] == "MEDIA_UPLOAD_EXPIRED"
    # a read URL cannot be used to write
    read = storage.url_for(j["media"]["id"], "get", 60)
    assert (await client.put(read, content=JPEG)).status_code == 403


async def test_video_multipart_simulated(client, sessionmaker, monkeypatch):
    from app.services.media import validate

    monkeypatch.setattr(validate, "PART_BYTES", 128)
    w = await feed_club(sessionmaker)
    j = await upload(client, w["bp"]["h"], w["club"], MP4, mime="video/mp4", kind="video",
                     duration_ms=9000, complete=False)  # fmt: skip
    assert j["upload"]["url"] is None and len(j["upload"]["parts"]) == 3
    r = await client.post(f"{API}/media/uploads/{j['media']['id']}/complete", headers=w["bp"]["h"])
    assert r.status_code == 200 and r.json()["status"] == "ready"
    assert r.json()["duration_ms"] == 9000


async def test_arq_mode_enqueues_and_job_processes(client, sessionmaker, monkeypatch):
    from app.services.media import service as media_service
    from app.workers.jobs.feed import process_media

    queued: list = []

    async def fake_enqueue(mid):
        queued.append(str(mid))

    monkeypatch.setattr(settings, "media_process", "arq")
    monkeypatch.setattr(media_service, "enqueue_process", fake_enqueue)
    w = await feed_club(sessionmaker)
    m = await upload(client, w["bp"]["h"], w["club"])
    assert m["status"] == "processing" and queued == [m["id"]]
    # BR-09-12: a post with processing media is visible to its author only
    p = await ok_post(client, w["bp"]["h"], w["club"], media_ids=[m["id"]])
    assert p["processing"] is True
    r = await client.get(f"{API}/posts/{p['id']}", headers=w["vd"]["h"])
    assert r.status_code == 404
    feed_ids = [
        x["id"]
        for x in (await client.get(f"{API}/clubs/{w['club']}/feed", headers=w["vd"]["h"])).json()[
            "items"
        ]
    ]
    assert p["id"] not in feed_ids
    assert await process_media(sessionmaker, m["id"]) == "ready"
    r = await client.get(f"{API}/posts/{p['id']}", headers=w["vd"]["h"])
    assert r.status_code == 200 and r.json()["processing"] is False


async def test_moderation_stub_blocks_media(client, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "media_moderation_stub_score", 0.95)
    w = await feed_club(sessionmaker)
    m = await upload(client, w["bp"]["h"], w["club"])
    assert m["status"] == "failed" and m["failure_reason"] == "CONTENT_BLOCKED"
    r = await post(client, w["bp"]["h"], w["club"], body="x", media_ids=[m["id"]])
    assert r.status_code == 422 and r.json()["code"] == "MEDIA_FAILED"


async def test_sweep_deletes_unattached_after_24h(client, sessionmaker):
    w = await feed_club(sessionmaker)
    keep = await upload(client, w["bp"]["h"], w["club"])
    await ok_post(client, w["bp"]["h"], w["club"], media_ids=[keep["id"]])
    orphan = await upload(client, w["bp"]["h"], w["club"])
    async with sessionmaker() as s:
        await s.execute(update(PostMedia).values(created_at=utcnow() - timedelta(hours=25)))
        await s.commit()
    key = (await _media(sessionmaker, orphan["id"])).storage_key
    assert storage.storage().size(key) is not None
    assert await sweep_media(sessionmaker) == 1
    assert storage.storage().size(key) is None
    async with sessionmaker() as s:
        assert await s.get(PostMedia, keep["id"]) is not None


async def test_webhook_signature_and_apply(client, sessionmaker, monkeypatch):
    monkeypatch.setattr(settings, "media_process", "arq")
    from app.services.media import service as media_service

    async def _noop(mid):
        return None

    monkeypatch.setattr(media_service, "enqueue_process", _noop)
    w = await feed_club(sessionmaker)
    m = await upload(client, w["bp"]["h"], w["club"], MP4, mime="video/mp4", kind="video",
                     duration_ms=9000)  # fmt: skip
    url = f"{API}/webhooks/media/mux"
    payload = {"media_id": m["id"], "status": "ready", "duration_ms": 9100,
               "hls_key": "x/hls/index.m3u8", "thumbnail_key": "x/t.webp"}  # fmt: skip
    body = json.dumps(payload).encode()
    r = await client.post(url, content=body)
    assert r.status_code == 503
    monkeypatch.setattr(settings, "media_webhook_secret", "whsec")
    r = await client.post(url, content=body, headers={"X-Signature": "sha256=bad"})
    assert r.status_code == 401 and r.json()["code"] == "WEBHOOK_SIGNATURE_INVALID"
    sig = hmac.new(b"whsec", body, hashlib.sha256).hexdigest()
    r = await client.post(url, content=body, headers={"X-Signature": f"sha256={sig}"})
    assert r.status_code == 200
    got = await _media(sessionmaker, m["id"])
    assert got.status == "ready" and got.duration_ms == 9100 and got.hls_key


async def test_avatar_upload_flow(client, sessionmaker):
    w = await feed_club(sessionmaker)
    h = w["bp"]["h"]
    r = await client.post(
        f"{API}/me/avatar:upload-url",
        headers=h,
        json={"kind": "image", "mime": "image/jpeg", "size_bytes": 6 * 1024 * 1024},
    )
    assert r.status_code == 413  # avatar ≤ 5 MB
    m = await upload(client, h, None, purpose="avatar")
    assert m["purpose"] == "avatar" and m["status"] == "ready"
    r = await client.put(f"{API}/me/avatar", headers=h, json={"media_id": m["id"]})
    assert r.status_code == 200, r.text
    key, url = r.json()["avatar_key"], r.json()["avatar_url"]
    assert key.startswith("avatars/") and url.endswith(key)
    assert (await client.get(url)).status_code == 200
    async with sessionmaker() as s:
        assert (await s.get(PlayerProfile, w["bp"]["id"])).avatar_key == key
    assert (await client.get(f"{API}/media/public/uploads/x.jpg")).status_code == 404
    assert (await client.delete(f"{API}/me/avatar", headers=h)).status_code == 204
    assert (await client.get(url)).status_code == 404


# ------------------------------------------------------------------ real ffmpeg
def _ffmpeg(tmp: Path, name: str, *args: str) -> bytes:
    out = tmp / name
    subprocess.run(["ffmpeg", "-y", "-v", "error", *args, str(out)], check=True)
    return out.read_bytes()


@needs_ffmpeg
async def test_ffmpeg_image_resized_webp_without_metadata(
    client, sessionmaker, monkeypatch, tmp_path
):
    monkeypatch.setattr(settings, "media_transcoder", "ffmpeg")
    data = _ffmpeg(tmp_path, "wide.jpg", "-f", "lavfi", "-i", "color=c=red:s=3000x1000",
                   "-frames:v", "1", "-metadata", "comment=GPS 10.7,106.6")  # fmt: skip
    w = await feed_club(sessionmaker)
    m = await upload(client, w["bp"]["h"], w["club"], data)
    assert m["status"] == "ready" and m["width"] == 2048 and m["height"] in (682, 683)
    body = (await client.get(m["url"])).content
    assert body[:4] == b"RIFF" and body[8:12] == b"WEBP" and b"GPS" not in body
    a = await upload(client, w["bp"]["h"], None, data, purpose="avatar")
    assert (a["width"], a["height"]) == (512, 512)


@needs_ffmpeg
async def test_ffmpeg_video_hls_and_duration_limit(client, sessionmaker, monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "media_transcoder", "ffmpeg")
    w = await feed_club(sessionmaker)
    short = _ffmpeg(tmp_path, "s.mp4", "-f", "lavfi", "-i", "testsrc=s=320x240:d=3:r=10",
                    "-f", "lavfi", "-i", "sine=d=3", "-shortest", "-c:v", "libx264",
                    "-preset", "ultrafast", "-c:a", "aac")  # fmt: skip
    m = await upload(client, w["bp"]["h"], w["club"], short, mime="video/mp4", kind="video",
                     duration_ms=3000)  # fmt: skip
    assert m["status"] == "ready", m
    assert 2500 <= m["duration_ms"] <= 3500 and m["hls_url"] and m["thumbnail_url"]
    playlist = await client.get(m["hls_url"])
    assert playlist.status_code == 200 and "#EXTM3U" in playlist.text
    seg = next(ln for ln in playlist.text.splitlines() if ln and not ln.startswith("#"))
    seg_url = m["hls_url"].split("index.m3u8")[0] + seg
    assert (await client.get(seg_url)).status_code == 200
    # KB2: the client claims 30 s, ffprobe measures 62 s → failed MEDIA_DURATION_EXCEEDED
    long = _ffmpeg(tmp_path, "l.mp4", "-f", "lavfi", "-i", "color=c=black:s=64x64:d=62:r=5",
                   "-c:v", "libx264", "-preset", "ultrafast")  # fmt: skip
    m = await upload(client, w["bp"]["h"], w["club"], long, mime="video/mp4", kind="video",
                     duration_ms=30_000)  # fmt: skip
    assert m["status"] == "failed" and m["failure_reason"] == "MEDIA_DURATION_EXCEEDED"


async def _media(sm, media_id) -> PostMedia:
    async with sm() as s:
        m = await s.scalar(select(PostMedia).where(PostMedia.id == media_id))
        assert m is not None
        return m
