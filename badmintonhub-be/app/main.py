from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_router
from app.core.config import settings
from app.core.errors import register_error_handlers
from app.core.hardening import BodyLimitMiddleware, SecurityHeadersMiddleware
from app.core.logging import TraceMiddleware, configure_logging
from app.core.metrics import WS_CONNECTIONS, MetricsMiddleware
from app.core.metrics import router as metrics_router
from app.core.realtime import Hub
from app.core.redis import close_redis, redis_client

configure_logging(json=settings.log_json)


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncIterator[None]:
    hub = Hub(redis_client())
    app.state.hub = hub
    WS_CONNECTIONS.set_function(hub.connection_count)
    await hub.start()  # Redis pub/sub listener fanning out to this instance's sockets
    yield
    await hub.stop()
    await close_redis()


def create_app() -> FastAPI:
    docs = settings.docs_enabled
    app = FastAPI(
        title=settings.app_name,
        lifespan=lifespan,
        # API9: no interactive docs / schema on the production host.
        docs_url="/docs" if docs else None,
        redoc_url="/redoc" if docs else None,
        openapi_url="/openapi.json" if docs else None,
    )
    register_error_handlers(app)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        # Development: `flutter run -d chrome` picks a random port each run; accept any
        # localhost origin. Staging / production only allow CORS_ORIGINS.
        allow_origin_regex=r"https?://(localhost|127\.0\.0\.1)(:\d+)?" if settings.is_dev else None,
        allow_methods=["*"],
        allow_headers=["*"],
        expose_headers=["X-Trace-Id", "Retry-After"],
    )
    # Added last = outermost: Metrics -> Trace -> SecurityHeaders -> BodyLimit -> CORS -> app.
    app.add_middleware(BodyLimitMiddleware)
    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(TraceMiddleware)
    app.add_middleware(MetricsMiddleware)
    app.include_router(metrics_router)
    app.include_router(api_router, prefix=settings.api_v1_prefix)

    @app.get("/health", tags=["health"])
    async def health() -> dict[str, str]:
        return {"status": "ok", "env": settings.environment}

    return app


app = create_app()

if settings.web_dir and Path(settings.web_dir).is_dir():
    from fastapi.staticfiles import StaticFiles

    # Mounted last so /api/* and /health keep priority; html=True serves index.html at "/".
    app.mount("/", StaticFiles(directory=settings.web_dir, html=True), name="web")
