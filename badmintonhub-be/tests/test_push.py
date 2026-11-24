"""F11 push: dispatcher decisions (quiet hours, prefs, limits, dead tokens) and the FCM client."""

import json
import uuid
from datetime import UTC, datetime, timedelta

import httpx
from sqlalchemy import select

from app.core.db import utcnow
from app.integrations.fcm import FcmPushSender, PushMessage, build_fcm_payload
from app.models import Device, Notification
from app.services.notifications.push import dispatch_due, purge_old
from tests.conftest import onboarded

API = "/api/v1"


# Fixed clock: 12:00 Vietnam time, outside the default 22:00-06:00 quiet window. Notes are created
# relative to it and dispatch_due gets ``now`` relative to it, so nothing depends on the wall clock.
NOON = datetime(2030, 1, 15, 5, 0, tzinfo=UTC)
NOW = NOON + timedelta(seconds=1)


async def _user_with_device(
    client, sms, phone="+84901111111", token="tok-1", tz="Asia/Ho_Chi_Minh"
):
    j = await onboarded(client, sms, phone)
    inst = uuid.uuid4()
    r = await client.put(
        f"{API}/me/devices/{inst}",
        headers=j["h"],
        json={"platform": "android", "push_token": token, "timezone": tz},
    )
    assert r.status_code == 200, r.text
    return j


async def _note(
    sessionmaker, user_id, *, category="session", priority="normal", key=None, age=0, at=NOON, **kw
):
    async with sessionmaker() as s:
        n = Notification(
            user_id=uuid.UUID(user_id),
            category=category,
            type=kw.pop("type", "session_updated"),
            title="T",
            body="B",
            data={"route": "/sessions/x"},
            priority=priority,
            collapse_key=key,
            created_at=at - timedelta(minutes=age),
            push_due_at=at - timedelta(minutes=age),
            **kw,
        )
        s.add(n)
        await s.commit()
        return n.id


def vn(h, m=0):
    """Same day as NOON at h:m Vietnam time as an aware UTC instant."""
    return NOON + timedelta(hours=h - 12, minutes=m)


async def _row(sessionmaker, nid) -> Notification:
    async with sessionmaker() as s:
        n = await s.get(Notification, nid)
        assert n is not None
        return n


async def test_sends_with_fcm_fields(client, sms, sessionmaker, push, redis):
    j = await _user_with_device(client, sms)
    nid = await _note(sessionmaker, j["user"]["id"], priority="high", key="session:1:remind")
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["sent"] == 1 and len(push.sent) == 1
    m = push.sent[0]
    assert m.token == "tok-1" and m.priority == "high" and m.channel_id == "session"
    assert m.data["notification_id"] == str(nid) and m.data["route"] == "/sessions/x"
    assert m.badge == 1 and m.collapse_key == "session:1:remind" and m.time_sensitive
    row = await _row(sessionmaker, nid)
    assert row.pushed_at is not None and row.push_due_at is None
    again = await dispatch_due(sessionmaker, push, redis)  # nothing left due
    assert again == {"sent": 0, "deferred": 0, "skipped": 0} and len(push.sent) == 1


async def test_quiet_hours_defer_normal_but_not_high(client, sms, sessionmaker, push, redis):
    j = await _user_with_device(client, sms)
    uid_ = j["user"]["id"]
    normal = await _note(sessionmaker, uid_, key="a")
    high = await _note(sessionmaker, uid_, priority="high", key="b")
    night = vn(23)
    out = await dispatch_due(sessionmaker, push, redis, now=night)
    assert out["sent"] == 1 and out["deferred"] == 1
    assert [m.priority for m in push.sent] == ["high"]
    n = await _row(sessionmaker, normal)
    assert n.pushed_at is None and n.push_due_at is not None and n.push_due_at > night
    assert (await _row(sessionmaker, high)).pushed_at is not None
    # at 06:00 the window is over: the deferred push leaves
    out = await dispatch_due(sessionmaker, push, redis, now=n.push_due_at + timedelta(minutes=1))
    assert out["sent"] == 1 and (await _row(sessionmaker, normal)).pushed_at is not None


async def test_deferred_pile_leaves_as_one_summary(client, sms, sessionmaker, push, redis):
    j = await _user_with_device(client, sms)
    for i in range(3):
        await _note(sessionmaker, j["user"]["id"], key=f"k{i}", age=480)
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["sent"] == 3 and len(push.sent) == 1
    assert (
        push.sent[0].body.startswith("3 thông báo")
        and push.sent[0].data["route"] == "/notifications"
    )


async def test_category_off_read_and_no_token_skip(client, sms, sessionmaker, push, redis):
    j = await _user_with_device(client, sms)
    await client.patch(f"{API}/me/settings", headers=j["h"], json={"notify": {"fund": False}})
    f = await _note(sessionmaker, j["user"]["id"], category="fund", type="dues_charged")
    sec = await _note(
        sessionmaker, j["user"]["id"], category="fund", type="security_new_login", priority="high"
    )
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["skipped"] == 1 and out["sent"] == 1  # security_* always pushes (BR-11-09)
    assert (await _row(sessionmaker, f)).push_due_at is None  # still in the app, never pushed
    assert (await _row(sessionmaker, sec)).pushed_at is not None
    j2 = await onboarded(client, sms, "+84902222222")  # no device
    await _note(sessionmaker, j2["user"]["id"])
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["skipped"] == 1 and len(push.sent) == 1


async def test_dead_token_cleared_and_rate_limits(client, sms, sessionmaker, push, redis):
    j = await _user_with_device(client, sms, token="dead-1")
    push.dead.add("dead-1")
    await _note(sessionmaker, j["user"]["id"])
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["skipped"] == 1
    async with sessionmaker() as s:
        dev = await s.scalar(select(Device).where(Device.user_id == uuid.UUID(j["user"]["id"])))
        assert dev.push_token is None  # BR-11-14

    j = await _user_with_device(client, sms, "+84903333333", token="ok-1")
    for _ in range(2):  # BR-11-08: one push per collapse key per 10 minutes
        await _note(sessionmaker, j["user"]["id"], key="same")
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["sent"] == 1 and out["skipped"] == 1
    for i in range(22):  # 20 normal pushes per user per day
        await _note(sessionmaker, j["user"]["id"], key=f"u{i}")
    out = await dispatch_due(sessionmaker, push, redis, now=NOW)
    assert out["sent"] == 19 and out["skipped"] == 3


async def test_purge_after_90_days(client, sms, sessionmaker):
    j = await onboarded(client, sms, "+84901111111")
    await _note(sessionmaker, j["user"]["id"], age=91 * 24 * 60, at=utcnow())
    await _note(sessionmaker, j["user"]["id"], at=utcnow())
    assert await purge_old(sessionmaker) == 1


# ----------------------------------------------------------------- FCM client
def _msg(**kw):
    return PushMessage(token="t", title="T", body="B", data={"type": "x"}, **kw)


def test_fcm_payload_shape():
    p = build_fcm_payload(
        _msg(
            priority="high",
            collapse_key="session:1:slots",
            thread_id="club:9",
            badge=3,
            time_sensitive=True,
        )
    )["message"]
    assert p["token"] == "t" and p["notification"] == {"title": "T", "body": "B"}
    assert p["android"]["priority"] == "HIGH" and p["android"]["collapse_key"] == "session:1:slots"
    assert p["apns"]["headers"] == {"apns-priority": "10", "apns-collapse-id": "session:1:slots"}
    aps = p["apns"]["payload"]["aps"]
    assert (
        aps["thread-id"] == "club:9"
        and aps["badge"] == 3
        and aps["interruption-level"] == "time-sensitive"
    )
    low = build_fcm_payload(_msg())["message"]
    assert low["android"]["priority"] == "NORMAL" and low["apns"]["headers"]["apns-priority"] == "5"


def _sender(tmp_path, handler, delays=(1, 4, 16)):
    f = tmp_path / "sa.json"
    f.write_text(json.dumps({"project_id": "proj-1"}))
    sleeps: list[float] = []

    async def sleep(s):
        sleeps.append(s)

    s = FcmPushSender(
        str(f),
        client=httpx.AsyncClient(transport=httpx.MockTransport(handler)),
        sleep=sleep,
        retry_delays=list(delays),
    )
    s._access_token = lambda: "tkn"  # type: ignore[method-assign]
    return s, sleeps


async def test_fcm_ok_and_retries_then_gives_up(tmp_path):
    seen = []

    def ok(req: httpx.Request):
        seen.append(req)
        return httpx.Response(200, json={"name": "m"})

    s, _ = _sender(tmp_path, ok)
    assert (await s.send(_msg())).ok
    assert str(seen[0].url) == "https://fcm.googleapis.com/v1/projects/proj-1/messages:send"
    assert seen[0].headers["authorization"] == "Bearer tkn"

    calls = {"n": 0}

    def flaky(req):
        calls["n"] += 1
        return httpx.Response(503) if calls["n"] < 3 else httpx.Response(200, json={})

    s, sleeps = _sender(tmp_path, flaky)
    assert (await s.send(_msg())).ok and sleeps == [1, 4]

    s, sleeps = _sender(tmp_path, lambda r: httpx.Response(429))
    res = await s.send(_msg())
    assert not res.ok and sleeps == [1, 4, 16]  # BR-11-14: 3 retries


async def test_fcm_dead_token_is_not_retried(tmp_path):
    body = {"error": {"status": "NOT_FOUND", "details": [{"errorCode": "UNREGISTERED"}]}}
    s, sleeps = _sender(tmp_path, lambda r: httpx.Response(404, json=body))
    res = await s.send(_msg())
    assert res.token_dead and res.error == "UNREGISTERED" and sleeps == []
    s, _ = _sender(
        tmp_path, lambda r: httpx.Response(400, json={"error": {"status": "INVALID_ARGUMENT"}})
    )
    assert (await s.send(_msg())).token_dead


def test_default_sender_is_noop_without_credentials():
    from app.integrations.fcm import NoopPushSender, _build

    _build.cache_clear()
    assert isinstance(_build(), NoopPushSender)
