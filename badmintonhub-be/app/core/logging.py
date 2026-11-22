"""structlog setup + per-request trace id (ARCHITECTURE §10).

Every request gets a short trace id, bound into the log context and echoed back in the
``X-Trace-Id`` header and in error bodies as ``SC-<http>-<trace>``.
"""

import logging
import secrets
import time
from collections.abc import MutableMapping
from contextvars import ContextVar
from typing import Any

import structlog
from starlette.types import ASGIApp, Message, Receive, Scope, Send

_trace_id: ContextVar[str | None] = ContextVar("trace_id", default=None)

# Never log these (ARCHITECTURE §8: no full phone numbers, OTP codes or tokens).
_REDACT = {"code", "otp", "token", "access_token", "refresh_token", "password", "id_token"}


def current_trace_id() -> str:
    t = _trace_id.get()
    if t is None:
        t = secrets.token_hex(2).upper()
        _trace_id.set(t)
    return t


def trace_for(status: int) -> str:
    return f"SC-{status}-{current_trace_id()}"


def _redact(_: Any, __: str, event: MutableMapping[str, Any]) -> MutableMapping[str, Any]:
    for k in list(event):
        if k in _REDACT:
            event[k] = "***"
    return event


def configure_logging(json: bool = False, level: int = logging.INFO) -> None:
    renderer: structlog.typing.Processor = (
        structlog.processors.JSONRenderer() if json else structlog.dev.ConsoleRenderer()
    )
    structlog.configure(
        processors=[
            structlog.contextvars.merge_contextvars,
            structlog.processors.add_log_level,
            structlog.processors.TimeStamper(fmt="iso", utc=True),
            _redact,
            structlog.processors.StackInfoRenderer(),
            structlog.processors.format_exc_info,
            renderer,
        ],
        wrapper_class=structlog.make_filtering_bound_logger(level),
        cache_logger_on_first_use=True,
    )


class TraceMiddleware:
    """Pure ASGI middleware (keeps contextvars intact for handlers)."""

    def __init__(self, app: ASGIApp) -> None:
        self.app = app
        self.log = structlog.get_logger("http")

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        trace = secrets.token_hex(2).upper()
        token = _trace_id.set(trace)
        structlog.contextvars.bind_contextvars(trace_id=trace)
        start = time.perf_counter()
        status = 500

        async def _send(message: Message) -> None:
            nonlocal status
            if message["type"] == "http.response.start":
                status = message["status"]
                message.setdefault("headers", [])
                message["headers"].append((b"x-trace-id", trace.encode()))
            await send(message)

        try:
            await self.app(scope, receive, _send)
        finally:
            self.log.info(
                "request",
                method=scope["method"],
                path=scope["path"],
                status=status,
                ms=round((time.perf_counter() - start) * 1000, 1),
            )
            structlog.contextvars.unbind_contextvars("trace_id")
            _trace_id.reset(token)
