import os

# Must be set before app modules are imported.
os.environ["JWT_SECRET"] = "test-secret-" + "x" * 40
os.environ["ENVIRONMENT"] = "development"
os.environ["DATABASE_URL"] = "sqlite+aiosqlite://"

from collections.abc import AsyncGenerator  # noqa: E402

import pytest  # noqa: E402
from httpx import ASGITransport, AsyncClient  # noqa: E402
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine  # noqa: E402
from sqlalchemy.pool import StaticPool  # noqa: E402

from app.core.config import settings  # noqa: E402
from app.core.db import Base, get_db  # noqa: E402
from app.main import app  # noqa: E402
from app.services.social import SocialProfile, get_social_verifiers  # noqa: E402

settings.jwt_secret = os.environ["JWT_SECRET"]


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
    engine = create_async_engine(
        "sqlite+aiosqlite://", poolclass=StaticPool, connect_args={"check_same_thread": False}
    )
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    yield async_sessionmaker(engine, expire_on_commit=False)
    await engine.dispose()


@pytest.fixture
def verifiers() -> dict[str, FakeVerifier]:
    return {"google": FakeVerifier("google"), "facebook": FakeVerifier("facebook")}


@pytest.fixture
async def client(sessionmaker, verifiers) -> AsyncGenerator[AsyncClient, None]:
    async def _db() -> AsyncGenerator[AsyncSession, None]:
        async with sessionmaker() as s:
            yield s

    app.dependency_overrides[get_db] = _db
    app.dependency_overrides[get_social_verifiers] = lambda: verifiers
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://t") as c:
        yield c
    app.dependency_overrides.clear()
