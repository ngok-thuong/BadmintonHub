import asyncio
import os
import subprocess
import sys

# Must be set before app modules are imported.
# TEST_DATABASE_URL -> use that Postgres (CI service / docker compose); otherwise start a
# throwaway PostGIS container with testcontainers (ARCHITECTURE §11).
TEST_DB = os.environ.get("TEST_DATABASE_URL", "")
if not TEST_DB:
    import atexit

    from testcontainers.postgres import PostgresContainer

    _pg = PostgresContainer(
        "postgis/postgis:16-3.4", username="badminton", password="badminton", dbname="bh_test"
    )
    _pg.start()
    atexit.register(_pg.stop)
    TEST_DB = (
        f"postgresql+asyncpg://badminton:badminton@{_pg.get_container_host_ip()}:"
        f"{_pg.get_exposed_port(5432)}/bh_test"
    )
os.environ["JWT_SECRET"] = "test-secret-" + "x" * 40
os.environ["ENVIRONMENT"] = "test"
os.environ["DATABASE_URL"] = TEST_DB
# Phone OTP is off by default (F01 UC-01-08); the phone suites keep running with it on.
os.environ["LOGIN_METHODS"] = "email,password,google,facebook,phone"
os.environ["FCM_CREDENTIALS_FILE"] = ""  # push never leaves the process in tests
os.environ["EMAIL_MX_CHECK"] = "false"
os.environ["EMAIL_SENDER"] = "console"
# The developer's .env may hold real email settings (Gmail SMTP): pin the defaults.
os.environ["EMAIL_PROVIDER_ORDER"] = "resend,brevo"
os.environ["EMAIL_FROM"] = "SmashClub <no-reply@mail.smashclub.app>"
os.environ["EMAIL_DAILY_QUOTA"] = "100"
os.environ["EMAIL_TIMEOUT_SECONDS"] = "5"
for _k in ("SMTP_USERNAME", "SMTP_PASSWORD", "SMTP_FROM"):
    os.environ[_k] = ""
# F09 media: local storage in a throwaway directory, processed in the request, no ffmpeg
# unless a test asks for it (tests/test_media_api.py).
import tempfile  # noqa: E402

os.environ["MEDIA_STORAGE"] = "local"
os.environ["MEDIA_LOCAL_DIR"] = tempfile.mkdtemp(prefix="bh-media-")
os.environ["MEDIA_PROCESS"] = "inline"
os.environ["MEDIA_TRANSCODER"] = "simulate"
os.environ["MEDIA_BASE_URL"] = ""

from collections.abc import AsyncGenerator  # noqa: E402

import asyncpg  # noqa: E402
import fakeredis  # noqa: E402
import pytest  # noqa: E402
from httpx import ASGITransport, AsyncClient  # noqa: E402
from sqlalchemy import text  # noqa: E402
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine  # noqa: E402
from sqlalchemy.pool import NullPool  # noqa: E402

from app.core.config import settings  # noqa: E402
from app.core.db import AppSession, get_db  # noqa: E402
from app.core.errors import AppError  # noqa: E402
from app.core.redis import get_redis  # noqa: E402
from app.main import app  # noqa: E402
from app.services.identity.social import SocialProfile, get_social_verifiers  # noqa: E402

settings.jwt_secret = os.environ["JWT_SECRET"]

# seeded / system tables survive the per-test truncate
_KEEP = {"alembic_version", "spatial_ref_sys", "tier_definitions", "seasons"}


async def _ensure_database() -> None:
    dsn = TEST_DB.replace("postgresql+asyncpg://", "postgresql://")
    base, name = dsn.rsplit("/", 1)
    conn = await asyncpg.connect(base + "/postgres")
    try:
        if not await conn.fetchval("select 1 from pg_database where datname=$1", name):
            await conn.execute(f'create database "{name}"')
    finally:
        await conn.close()


@pytest.fixture(scope="session", autouse=True)
def _migrated_db() -> None:
    """Real Postgres (PostGIS) migrated with alembic — same schema as production."""
    asyncio.run(_ensure_database())
    subprocess.run(
        [sys.executable, "-m", "alembic", "upgrade", "head"],
        check=True,
        env={**os.environ, "DATABASE_URL": TEST_DB},
    )


class FakeVerifier:
    """Stands in for Google/Facebook server-side verification."""

    def __init__(self, provider: str) -> None:
        self.provider = provider
        self.profiles: dict[str, SocialProfile] = {}

    def add(self, token: str, **kw: object) -> None:
        base = {
            "provider": self.provider,
            "uid": "uid-1",
            "email": None,
            "email_verified": False,
            "name": None,
            "picture": None,
        }
        self.profiles[token] = SocialProfile(**{**base, **kw})  # type: ignore[arg-type]

    async def verify(self, token: str, nonce: str | None = None) -> SocialProfile:
        from app.core.errors import AppError

        if token not in self.profiles:
            raise AppError(401, "SOCIAL_TOKEN_INVALID", "bad token")
        return self.profiles[token]


@pytest.fixture
async def sessionmaker() -> AsyncGenerator[async_sessionmaker[AsyncSession], None]:
    engine = create_async_engine(TEST_DB, poolclass=NullPool)
    async with engine.begin() as conn:
        rows = await conn.execute(text("select tablename from pg_tables where schemaname='public'"))
        names = [r[0] for r in rows if r[0] not in _KEEP]
        if names:
            await conn.execute(
                text("truncate " + ",".join(f'"{n}"' for n in names) + " restart identity cascade")
            )
    yield async_sessionmaker(engine, class_=AppSession, expire_on_commit=False)
    await engine.dispose()


@pytest.fixture
def verifiers() -> dict[str, FakeVerifier]:
    return {
        "google": FakeVerifier("google"),
        "facebook": FakeVerifier("facebook"),
    }


@pytest.fixture
async def redis() -> AsyncGenerator[fakeredis.FakeAsyncRedis, None]:
    r = fakeredis.FakeAsyncRedis(decode_responses=True)
    yield r
    await r.aclose()


@pytest.fixture
async def client(sessionmaker, verifiers, redis) -> AsyncGenerator[AsyncClient, None]:

    async def _db() -> AsyncGenerator[AsyncSession, None]:
        async with sessionmaker() as s:
            try:
                yield s
            except AppError as e:  # mirror app.core.db.get_db
                if e.persist:
                    await s.commit()
                raise

    async def _redis() -> AsyncGenerator[object, None]:
        yield redis

    app.dependency_overrides[get_db] = _db
    app.dependency_overrides[get_redis] = _redis
    app.dependency_overrides[get_social_verifiers] = lambda: verifiers
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://t") as c:
        yield c
    app.dependency_overrides.clear()


# ---------------------------------------------------------------- OTP helpers
class FakeSender:
    """Captures OTP deliveries instead of sending SMS / Zalo."""

    def __init__(self) -> None:
        self.sent: list[tuple[str, str]] = []
        self.fail = False

    async def send(self, phone_e164: str, code: str) -> None:
        from app.integrations.sms import DeliveryError

        if self.fail:
            raise DeliveryError("boom")
        self.sent.append((phone_e164, code))

    @property
    def last_code(self) -> str:
        return self.sent[-1][1]


@pytest.fixture
def sms() -> FakeSender:
    return FakeSender()


@pytest.fixture(autouse=True)
def _senders(client, sms):  # `client` first: it clears dependency_overrides on teardown
    from app.integrations.sms import get_otp_senders

    app.dependency_overrides[get_otp_senders] = lambda: {"sms": sms, "zalo": sms}
    return sms


class FakeEmailProvider:
    """Stands in for Resend / Brevo. ``script`` holds exceptions (or None = success) consumed
    one per send; once empty every send succeeds. Delivered messages go to the shared log."""

    def __init__(self, name: str, log: list) -> None:
        self.name = name
        self.log = log
        self.sent: list = []  # EmailMessage
        self.calls = 0
        self.script: list = []

    async def send(self, msg) -> str:
        self.calls += 1
        if self.script:
            err = self.script.pop(0)
            if err is not None:
                raise err
        self.sent.append(msg)
        self.log.append(msg)
        return f"{self.name}-msg-{len(self.sent)}"


class EmailBox:
    """Both fake providers plus helpers to read the codes that were "delivered"."""

    def __init__(self) -> None:
        self.messages: list = []  # every delivered EmailMessage, in order
        self.resend = FakeEmailProvider("resend", self.messages)
        self.brevo = FakeEmailProvider("brevo", self.messages)
        self.sleeps: list[float] = []

    @property
    def providers(self) -> list:
        return [self.resend, self.brevo]

    def codes_for(self, email: str) -> list[str]:
        return [m.subject.split()[0] for m in self.messages if m.to == email]

    def last_code(self, email: str | None = None) -> str:
        msgs = [m for m in self.messages if email is None or m.to == email]
        assert msgs, "no email sent"
        return msgs[-1].subject.split()[0]

    async def sleep(self, s: float) -> None:
        self.sleeps.append(s)


@pytest.fixture
def mail() -> EmailBox:
    return EmailBox()


class FakeCaptcha:
    def __init__(self) -> None:
        self.valid = {"captcha-ok"}
        self.calls: list[str] = []

    async def verify(self, token: str, ip: str | None) -> bool:
        self.calls.append(token)
        return token in self.valid


@pytest.fixture
def captcha() -> FakeCaptcha:
    return FakeCaptcha()


@pytest.fixture(autouse=True)
def _email_dispatch(client, sessionmaker, redis, mail, captcha):
    from app.integrations.attestation import get_app_check_verifier, get_captcha_verifier
    from app.services.identity.email_delivery import InlineEmailDispatcher, get_email_dispatcher

    app.dependency_overrides[get_email_dispatcher] = lambda: InlineEmailDispatcher(
        sessionmaker, redis, mail.providers, sleep=mail.sleep
    )
    app.dependency_overrides[get_app_check_verifier] = lambda: None
    app.dependency_overrides[get_captcha_verifier] = lambda: captcha
    return mail


@pytest.fixture
def log_events():
    """Every structlog event dict emitted during the test (processor inserted in place, so
    loggers cached on first use see it too)."""
    import structlog

    events: list[dict] = []
    procs = structlog.get_config()["processors"]

    def _capture(_, __, ev):
        events.append(dict(ev))
        return ev

    procs.insert(0, _capture)
    yield events
    procs.remove(_capture)


async def email_login(client, mail, email="kiet@gmail.com", device=None) -> dict:
    """Full email OTP login; returns the AuthResponse JSON plus an ``h`` auth header dict."""
    body: dict = {"email": email}
    if device:
        body["device"] = device
    r = await client.post("/api/v1/auth/otp/request", json=body)
    assert r.status_code == 200, r.text
    v = {"challenge_id": r.json()["challenge_id"], "code": mail.last_code(email.strip().lower())}
    if device:
        v["device"] = device
    res = await client.post("/api/v1/auth/otp/verify", json=v)
    assert res.status_code == 200, res.text
    j = res.json()
    j["h"] = {"Authorization": f"Bearer {j['access_token']}"}
    return j


async def phone_login(client, sms, phone="+84901234567", device=None) -> dict:
    """Full OTP login; returns the AuthResponse JSON plus an ``h`` auth header dict."""
    r = await client.post("/api/v1/auth/otp/request", json={"phone_e164": phone})
    assert r.status_code == 200, r.text
    body = {"challenge_id": r.json()["challenge_id"], "code": sms.last_code}
    if device:
        body["device"] = device
    v = await client.post("/api/v1/auth/otp/verify", json=body)
    assert v.status_code == 200, v.text
    j = v.json()
    j["h"] = {"Authorization": f"Bearer {j['access_token']}"}
    return j


# ------------------------------------------------------------- Sprint 2-3 helpers
async def onboarded(client, sms, phone: str, name: str = "Người Chơi", rating: int = 1350) -> dict:
    """Phone login + onboarding step 2. Returns the auth JSON (with ``h`` header)."""
    j = await phone_login(client, sms, phone)
    r = await client.put(
        "/api/v1/me/onboarding/profile",
        headers=j["h"],
        json={"full_name": name, "self_assessed_rating": rating},
    )
    assert r.status_code in (200, 409), r.text
    return j


async def make_club(
    sessionmaker, chairman_id, *, name="CLB Smashers Q7", join_mode="approval", listed=True
):
    """Creates a club straight through the services (no API): club + finance policy + chairman."""
    import uuid as _uuid

    from app.models import Club, ClubFinancePolicy
    from app.services.clubs.membership import MembershipService, slugify
    from app.services.fund.bootstrap import create_fund
    from app.services.rbac.audit import AuditActor

    async with sessionmaker() as s:
        uid = _uuid.UUID(str(chairman_id))
        club = Club(
            name=name,
            slug=f"{slugify(name)}-{_uuid.uuid4().hex[:4]}",
            monogram="".join(w[0] for w in name.split()[:3]).upper(),
            join_mode=join_mode,
            listed=listed and join_mode != "invite_only",
            created_by=uid,
        )
        s.add(club)
        await s.flush()
        s.add(ClubFinancePolicy(club_id=club.id))
        await create_fund(s, club)
        await MembershipService(s).add_member(
            club, uid, AuditActor(uid), role="chairman", audit_action="club.create"
        )
        await s.commit()
        return club.id


async def add_to_club(sessionmaker, club_id, user_id, role="member"):
    import uuid as _uuid

    from app.models import Club
    from app.services.clubs.membership import MembershipService
    from app.services.rbac.audit import SYSTEM

    async with sessionmaker() as s:
        club = await s.get(Club, _uuid.UUID(str(club_id)))
        m = await MembershipService(s).add_member(club, _uuid.UUID(str(user_id)), SYSTEM, role=role)
        await s.commit()
        return m.id


# ------------------------------------------------------------- Sprint 6 (push, realtime)
class FakePush:
    """Captures pushes; ``dead`` tokens answer UNREGISTERED."""

    def __init__(self) -> None:
        self.sent: list = []  # PushMessage
        self.dead: set[str] = set()

    async def send(self, msg):
        from app.integrations.fcm import PushResult

        if msg.token in self.dead:
            return PushResult(False, "UNREGISTERED")
        self.sent.append(msg)
        return PushResult(True)


@pytest.fixture(autouse=True)
def push():
    from app.integrations.fcm import set_push_sender

    fake = FakePush()
    set_push_sender(fake)
    yield fake
    set_push_sender(None)


@pytest.fixture(autouse=True)
def _shared_redis(redis, monkeypatch):
    """Realtime publish / push rate limits use ``redis_client()``: point it at fakeredis."""
    monkeypatch.setattr("app.core.redis._client", redis)
    return redis
