"""Session jobs (ASYNC-INTEGRATIONS §1) called directly, each run twice to prove idempotency."""

import uuid
from datetime import datetime, timedelta

from sqlalchemy import func, select

from app.core.db import utcnow
from app.models import Invite, Session, SessionRegistration, SessionSeries
from app.services.sessions.rules import VN_TZ, local_date
from app.workers.jobs.sessions import (
    advance_sessions,
    close_registration,
    expire_invites,
    mark_no_show,
    materialize_series,
)
from tests.conftest import add_to_club, make_club
from tests.test_sessions_helpers import fast_user, new_session, register, seed_venues, set_session


async def _setup(client, sm, **over):
    await seed_venues(sm)
    cn = await fast_user(sm, "Minh Hoàng", 1500)
    club_id = await make_club(sm, cn["id"])
    j = await new_session(client, sm, cn["h"], club_id, **over)
    return club_id, cn, j


async def _status(sm, sid) -> str:
    async with sm() as s:
        x = await s.get(Session, uuid.UUID(sid))
        assert x is not None
        return x.status


async def test_close_registration_job(client, sessionmaker):
    _, cn, j = await _setup(client, sessionmaker)
    assert await close_registration(sessionmaker) == 0
    await set_session(sessionmaker, j["id"], registration_closes_at=utcnow() - timedelta(seconds=1))
    assert await close_registration(sessionmaker) == 1
    assert await close_registration(sessionmaker) == 0
    assert await _status(sessionmaker, j["id"]) == "closed"
    r = await register(client, cn["h"], j["id"])
    assert r.status_code == 409 and r.json()["code"] == "REGISTRATION_CLOSED"


async def test_advance_ongoing_finished_and_no_show(client, sessionmaker):
    club_id, cn, j = await _setup(client, sessionmaker)
    other = await fast_user(sessionmaker, "Hải Nam")
    await add_to_club(sessionmaker, club_id, other["id"])
    await register(client, cn["h"], j["id"])
    await register(client, other["h"], j["id"])
    now = utcnow()
    await set_session(
        sessionmaker,
        j["id"],
        start_at=now - timedelta(minutes=10),
        end_at=now + timedelta(minutes=50),
        registration_closes_at=now - timedelta(hours=1),
    )
    assert (await advance_sessions(sessionmaker))["ongoing"] == 1
    assert (await advance_sessions(sessionmaker))["ongoing"] == 0
    assert await _status(sessionmaker, j["id"]) == "ongoing"
    r = await client.post(
        f"/api/v1/sessions/{j['id']}/check-in", headers=cn["h"], json={"method": "manual"}
    )
    assert r.status_code == 200
    later = now + timedelta(hours=1)
    res = await advance_sessions(sessionmaker, now=later)
    assert res == {"ongoing": 0, "finished": 1, "no_show": 1}
    assert (await advance_sessions(sessionmaker, now=later))["finished"] == 0
    async with sessionmaker() as s:
        st = dict(
            (
                await s.execute(
                    select(SessionRegistration.user_id, SessionRegistration.status).where(
                        SessionRegistration.session_id == uuid.UUID(j["id"])
                    )
                )
            ).all()
        )
        inv = await s.scalar(select(Invite).where(Invite.target_id == uuid.UUID(j["id"])))
    assert st[uuid.UUID(cn["id"])] == "checked_in" and st[uuid.UUID(other["id"])] == "no_show"
    assert inv is not None and inv.expires_at is not None and inv.expires_at <= later
    assert await mark_no_show(sessionmaker, now=later) == 0


async def test_materialize_series_job_is_idempotent(client, sessionmaker):
    _, cn, _ = await _setup(client, sessionmaker)
    async with sessionmaker() as s:
        club_id = await s.scalar(select(Session.club_id))
    today = local_date(utcnow())
    first = today + timedelta(days=(1 - today.weekday()) % 7 or 7)  # next Tuesday
    start = datetime.combine(first, datetime.min.time(), VN_TZ).replace(hour=19, minute=30)
    j = await new_session(
        client, sessionmaker, cn["h"], club_id, start=start, rrule="FREQ=WEEKLY;BYDAY=TU,SA"
    )

    async def count() -> int:
        async with sessionmaker() as s:
            return int(
                await s.scalar(
                    select(func.count()).where(Session.series_id == uuid.UUID(j["series_id"]))
                )
                or 0
            )

    n0 = await count()
    assert n0 >= 7  # two days a week, 4 weeks
    assert await materialize_series(sessionmaker) == 0  # nothing new today
    # two weeks later the horizon moves: new occurrences appear once
    # (a future-start series is materialized 4 weeks from its first day, so anchor on ``first``;
    # anchoring on ``today`` made the count depend on the weekday the suite runs on)
    later = first + timedelta(days=14)
    added = await materialize_series(sessionmaker, today=later)
    assert added == 4
    assert await materialize_series(sessionmaker, today=later) == 0
    assert await count() == n0 + 4
    async with sessionmaker() as s:
        series = await s.get(SessionSeries, uuid.UUID(j["series_id"]))
        assert series is not None
        assert series.materialized_until == later + timedelta(days=27)
        days = (
            await s.scalars(select(Session.occurrence_date).where(Session.series_id == series.id))
        ).all()
        assert all(d.weekday() in (1, 5) for d in days)
        n_inv = await s.scalar(
            select(func.count()).where(
                Invite.target_id.in_(select(Session.id).where(Session.series_id == series.id))
            )
        )
        assert n_inv == n0 + 4


async def test_series_count_limit_and_exdates(client, sessionmaker):
    _, cn, _ = await _setup(client, sessionmaker)
    async with sessionmaker() as s:
        club_id = await s.scalar(select(Session.club_id))
    today = local_date(utcnow())
    first = today + timedelta(days=(4 - today.weekday()) % 7 or 7)  # next Friday
    start = datetime.combine(first, datetime.min.time(), VN_TZ).replace(hour=18)
    j = await new_session(
        client, sessionmaker, cn["h"], club_id, start=start, rrule="FREQ=WEEKLY;BYDAY=FR;COUNT=2"
    )
    async with sessionmaker() as s:
        series = await s.get(SessionSeries, uuid.UUID(j["series_id"]))
        assert series is not None
        series.exdates = [first + timedelta(weeks=1)]
        await s.commit()
    assert await materialize_series(sessionmaker, today=today + timedelta(days=30)) == 0
    async with sessionmaker() as s:
        n = await s.scalar(select(func.count()).where(Session.series_id == series.id))
    assert n == 2  # COUNT=2 materialised at creation; nothing more ever


async def test_expire_invites_job(client, sessionmaker):
    _, cn, j = await _setup(client, sessionmaker)
    assert await expire_invites(sessionmaker) == 0
    await set_session(sessionmaker, j["id"], status="finished")
    assert await expire_invites(sessionmaker) == 1
    assert await expire_invites(sessionmaker) == 0
    async with sessionmaker() as s:
        inv = await s.scalar(select(Invite).where(Invite.target_id == uuid.UUID(j["id"])))
    assert inv is not None and inv.revoked_at is None and inv.expires_at <= utcnow()
