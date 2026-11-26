"""Liveness ``GET /health`` and readiness ``GET /health/ready`` (SECURITY_REVIEW O-9).

Liveness never touches dependencies (a restart does not fix a database outage); readiness
checks Postgres and Redis so a load balancer / orchestrator stops routing to an instance
that cannot serve. Neither response names the environment outside development/test.
"""

import asyncio
from collections.abc import Awaitable
from typing import Annotated, Any, Literal

import structlog
from fastapi import APIRouter, Depends, Response
from pydantic import BaseModel
from redis.asyncio import Redis
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.db import get_db
from app.core.redis import get_redis

log = structlog.get_logger()

CHECK_TIMEOUT_S = 2.0

CheckStatus = Literal["ok", "fail"]


class LivenessOut(BaseModel):
    status: Literal["ok"] = "ok"
    env: str | None = None  # development / test only


class ReadinessOut(BaseModel):
    status: CheckStatus
    checks: dict[str, CheckStatus]


router = APIRouter(tags=["health"])


async def _probe(name: str, check: Awaitable[Any]) -> CheckStatus:
    try:
        await asyncio.wait_for(check, CHECK_TIMEOUT_S)
    except Exception as e:  # any failure (timeout, refused, auth) means "not ready"
        # The reason goes to the log only: the endpoint is public.
        log.warning("readiness_check_failed", check=name, error=type(e).__name__)
        return "fail"
    return "ok"


async def readiness(db: AsyncSession, redis: Redis) -> ReadinessOut:
    checks: dict[str, CheckStatus] = {
        "db": await _probe("db", db.execute(text("SELECT 1"))),
        "redis": await _probe("redis", redis.ping()),
    }
    ok = all(v == "ok" for v in checks.values())
    return ReadinessOut(status="ok" if ok else "fail", checks=checks)


@router.get("/health", response_model=LivenessOut, response_model_exclude_none=True)
async def health() -> LivenessOut:
    """Liveness: the process answers. No dependency checks."""
    return LivenessOut(env=settings.environment if settings.is_dev else None)


@router.get(
    "/health/ready",
    response_model=ReadinessOut,
    responses={503: {"model": ReadinessOut, "description": "A dependency is down"}},
)
async def health_ready(
    response: Response,
    db: Annotated[AsyncSession, Depends(get_db)],
    redis: Annotated[Redis, Depends(get_redis)],
) -> ReadinessOut:
    """Readiness: Postgres (`SELECT 1`) and Redis (`PING`) answer within 2 s each."""
    out = await readiness(db, redis)
    if out.status != "ok":
        response.status_code = 503
    return out
