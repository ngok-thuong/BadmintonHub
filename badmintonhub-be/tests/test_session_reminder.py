"""F05 UC-05-11 / F11 ``session_reminder``: lead time from F02 BR-02-19, BR-11-07 quiet hours,
once per (user, session, start time), re-remind after a move, cancelled sessions skipped.

The job takes ``now`` so the clock is injected; sessions start hours after the real clock so the
relay's own "not started yet" check holds."""

import uuid
from datetime import UTC, datetime, timedelta

from sqlalchemy import delete, select, update

from app.models import Notification, SessionRegistration
from app.services.notifications.settings import remind_before_min, reminder_due_at
from app.workers.jobs.platform import relay_outbox
from app.workers.jobs.sessions import send_reminders
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues, set_session

VN = timedelta(hours=7)


def vn(y, mo, d, h, mi=0) -> datetime:
    return datetime(y, mo, d, h, mi, tzinfo=UTC) - VN


# --------------------------------------------------------------------- timing rule
def test_due_time_follows_setting_and_quiet_hours():
    start = vn(2026, 11, 26, 19, 30)
    # F02 acceptance: "Nhắc trước 4 giờ", 19:30 -> 15:30
    assert reminder_due_at(start, {"remind_before_min": 240}, None) == vn(2026, 11, 26, 15, 30)
    assert reminder_due_at(start, None, None) == vn(2026, 11, 26, 17, 30)  # default 120
    assert reminder_due_at(start, {"remind_before_min": 30}, None) == vn(2026, 11, 26, 19, 0)
    # BR-11-07: 06:00 with 2 h = 04:00 (quiet) -> 21:00 the evening before
    early = vn(2026, 11, 27, 6, 0)
    assert reminder_due_at(early, {}, "Asia/Ho_Chi_Minh") == vn(2026, 11, 26, 21, 0)
    # 00:30 with 2 h = 22:30 (quiet) -> 21:00 the same evening
    assert reminder_due_at(vn(2026, 11, 27, 0, 30), {}, None) == vn(2026, 11, 26, 21, 0)
    off = {"quiet_hours": {"enabled": False}}
    assert reminder_due_at(early, off, None) == vn(2026, 11, 27, 4, 0)
    # a custom window covering 21:00 keeps the plain instant (high priority goes out anyway)
    wide = {"quiet_hours": {"enabled": True, "start": "20:00", "end": "06:00"}}
    assert reminder_due_at(early, wide, None) == vn(2026, 11, 27, 4, 0)
    assert remind_before_min({"remind_before_min": 45}) == 120
    assert remind_before_min({"remind_before_min": 60}) == 60


# ----------------------------------------------------------------------- the job
async def _world(client, sm, n=2):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    users = []
    for i in range(n):
        u = await fast_user(sm, f"Người {i + 1}")
        await add_to_club(sm, club_id, u["id"])
        users.append(u)
    # the next 19:30 VN at least 5 h away: every reminder instant is in the (real) future and
    # outside the default quiet hours
    now = datetime.now(UTC)
    local = (now + VN).replace(hour=19, minute=30, second=0, microsecond=0)
    start = local - VN
    if start < now + timedelta(hours=5):
        start += timedelta(days=1)
    j = await new_session(client, sm, cn["h"], club_id, start=start)
    for u in users:
        assert (await register(client, u["h"], j["id"])).status_code == 201
    await relay_outbox(sm)
    return cn, users, j, start


async def _reminders(sm, user_id) -> list[Notification]:
    async with sm() as s:
        rows = await s.scalars(
            select(Notification).where(
                Notification.user_id == uuid.UUID(str(user_id)),
                Notification.type == "session_reminder",
            )
        )
        return list(rows.all())


async def _set_remind(client, h, minutes):
    r = await client.patch(
        "/api/v1/me/settings", headers=h, json={"notify": {"remind_before_min": minutes}}
    )
    assert r.status_code == 200, r.text


async def test_reminder_sent_once_at_each_users_lead_time(client, sessionmaker):
    cn, (four_h, default), j, start = await _world(client, sessionmaker)
    await _set_remind(client, four_h["h"], 240)
    early = start - timedelta(minutes=241)
    assert await send_reminders(sessionmaker, now=early) == 0
    at4 = start - timedelta(minutes=240)
    assert await send_reminders(sessionmaker, now=at4) == 1  # only the 4 h user
    assert await send_reminders(sessionmaker, now=at4 + timedelta(seconds=30)) == 0  # re-run
    await relay_outbox(sessionmaker)
    (n,) = await _reminders(sessionmaker, four_h["id"])
    assert n.category == "session" and n.priority == "high"
    assert n.data["route"] == f"/sessions/{j['id']}" and n.collapse_key.endswith(":remind")
    assert (start + VN).strftime("%H:%M") in n.body and "Sân" in n.body
    assert await _reminders(sessionmaker, default["id"]) == []
    # default 120 min
    assert await send_reminders(sessionmaker, now=start - timedelta(minutes=120)) == 1
    await relay_outbox(sessionmaker)
    assert len(await _reminders(sessionmaker, default["id"])) == 1
    assert await _reminders(sessionmaker, cn["id"]) == []  # the creator holds no slot
    # deleting the notification does not bring it back (the registration remembers)
    async with sessionmaker() as s:
        await s.execute(delete(Notification).where(Notification.type == "session_reminder"))
        await s.commit()
    assert await send_reminders(sessionmaker, now=start - timedelta(minutes=10)) == 0
    # never once the session started
    assert await send_reminders(sessionmaker, now=start) == 0


async def test_moved_session_is_reminded_again_and_collapses(client, sessionmaker):
    cn, (u, _), j, start = await _world(client, sessionmaker)
    assert await send_reminders(sessionmaker, now=start - timedelta(minutes=120)) == 2
    await relay_outbox(sessionmaker)
    (first,) = await _reminders(sessionmaker, u["id"])
    moved = start + timedelta(hours=1)
    await set_session(sessionmaker, j["id"], start_at=moved, end_at=moved + timedelta(hours=2))
    assert await send_reminders(sessionmaker, now=start - timedelta(minutes=61)) == 0  # not yet
    assert await send_reminders(sessionmaker, now=moved - timedelta(minutes=120)) == 2
    await relay_outbox(sessionmaker)
    # BR-11-04: the unread reminder is rewritten in place for the new time
    (again,) = await _reminders(sessionmaker, u["id"])
    assert again.id == first.id and (moved + VN).strftime("%H:%M") in again.body
    assert again.body != first.body and again.created_at > first.created_at


async def test_cancelled_session_or_cancelled_after_the_job_is_skipped(client, sessionmaker):
    cn, (a, b), j, start = await _world(client, sessionmaker)
    assert await send_reminders(sessionmaker, now=start - timedelta(minutes=120)) == 2
    # cancelled between the job and the relay: the relay re-checks and drops it
    r = await client.post(
        f"/api/v1/sessions/{j['id']}/cancel", headers=cn["h"], json={"reason": "mưa"}
    )
    assert r.status_code == 200, r.text
    await relay_outbox(sessionmaker)
    assert await _reminders(sessionmaker, a["id"]) == []
    # and the job itself ignores a cancelled session even when the start moved
    async with sessionmaker() as s:
        await s.execute(update(SessionRegistration).values(reminded_start_at=None))
        await s.commit()
    assert await send_reminders(sessionmaker, now=start - timedelta(minutes=60)) == 0


async def test_slot_taken_after_the_reminder_time_is_not_nagged(client, sessionmaker):
    cn, (a, b), j, start = await _world(client, sessionmaker)
    due = start - timedelta(minutes=120)
    async with sessionmaker() as s:
        await s.execute(
            update(SessionRegistration)
            .where(SessionRegistration.user_id == uuid.UUID(a["id"]))
            .values(created_at=due + timedelta(minutes=5))
        )
        await s.commit()
    assert await send_reminders(sessionmaker, now=due + timedelta(minutes=10)) == 1  # only b
    async with sessionmaker() as s:
        reg = await s.scalar(
            select(SessionRegistration).where(SessionRegistration.user_id == uuid.UUID(a["id"]))
        )
        assert reg.reminded_start_at == start  # settled, not looked at again
    assert await send_reminders(sessionmaker, now=due + timedelta(minutes=11)) == 0


def test_cron_is_registered():
    from app.workers import WorkerSettings, session_reminders

    assert session_reminders in WorkerSettings.functions
    assert any(c.coroutine is session_reminders for c in WorkerSettings.cron_jobs)
