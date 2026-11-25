"""Prometheus metrics (badmintonhub-be/ops/README.md). Pure ASGI middleware + ``GET /metrics``.

Labels use the *route template* (``/clubs/{club_id}``), never the raw path, so the
cardinality is bounded by the number of routes. Unmatched paths collapse into ``unmatched``.
With several uvicorn workers each process has its own registry: run one process per container
(as docker-compose / k8s do) and let Prometheus scrape every replica.
"""

import hmac
import time

from fastapi import APIRouter, Request, Response
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    CollectorRegistry,
    Counter,
    Gauge,
    Histogram,
    ProcessCollector,
    generate_latest,
)
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from app.core.config import settings

REGISTRY = CollectorRegistry(auto_describe=True)
# process_start_time_seconds, process_resident_memory_bytes, process_cpu_seconds_total, open fds
ProcessCollector(registry=REGISTRY)

HTTP_REQUESTS = Counter(
    "bh_http_requests_total",
    "HTTP requests by method, route template and status code.",
    ["method", "route", "status"],
    registry=REGISTRY,
)
HTTP_DURATION = Histogram(
    "bh_http_request_duration_seconds",
    "HTTP request latency by method and route template.",
    ["method", "route"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10),
    registry=REGISTRY,
)
HTTP_IN_FLIGHT = Gauge(
    "bh_http_requests_in_flight", "Requests currently being served.", registry=REGISTRY
)
WS_CONNECTIONS = Gauge(
    "bh_ws_connections", "Open authenticated WebSocket connections.", registry=REGISTRY
)

_SKIP = {"/metrics"}


class MetricsMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http" or scope["path"] in _SKIP:
            await self.app(scope, receive, send)
            return
        status = 500
        start = time.perf_counter()

        async def _send(message: Message) -> None:
            nonlocal status
            if message["type"] == "http.response.start":
                status = message["status"]
            await send(message)

        HTTP_IN_FLIGHT.inc()
        try:
            await self.app(scope, receive, _send)
        finally:
            HTTP_IN_FLIGHT.dec()
            route = scope.get("route")
            tpl = getattr(route, "path", None) or "unmatched"
            method = scope["method"]
            HTTP_REQUESTS.labels(method, tpl, str(status)).inc()
            HTTP_DURATION.labels(method, tpl).observe(time.perf_counter() - start)


router = APIRouter()


@router.get("/metrics", include_in_schema=False)
async def metrics(request: Request) -> Response:
    """Prometheus exposition. Needs ``Authorization: Bearer <METRICS_TOKEN>`` when the token is
    set; without a token it is served only in development/test (never open in staging/prod)."""
    token = settings.metrics_token
    if token:
        given = request.headers.get("authorization", "").removeprefix("Bearer ").strip()
        if not hmac.compare_digest(given, token):
            return Response(status_code=401, headers={"WWW-Authenticate": "Bearer"})
    elif not settings.is_dev:
        return Response(status_code=404)
    return Response(generate_latest(REGISTRY), media_type=CONTENT_TYPE_LATEST)
