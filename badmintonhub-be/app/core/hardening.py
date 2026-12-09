"""Transport hardening (docs/backend/SECURITY_REVIEW.md, OWASP API4 / API8). Pure ASGI.

* ``BodyLimitMiddleware``: no endpoint takes uploads (media goes through presigned URLs), so a
  request body above ``MAX_BODY_BYTES`` is answered 413 before it is buffered. Both a declared
  ``Content-Length`` and a streamed (chunked) body are covered.
* ``SecurityHeadersMiddleware``: ``nosniff``, frame denial, no referrer; HSTS outside
  development/test (TLS terminates at the proxy there).
"""

import json

from starlette.datastructures import Headers, MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from app.core.config import settings
from app.core.logging import trace_for


class _BodyTooLarge(Exception):
    pass


class BodyLimitMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        limit = settings.max_body_bytes
        # F09 D-09-01: the local-storage blob PUT is the only route that takes file bytes.
        if scope.get("method") == "PUT" and scope.get("path", "").startswith(
            f"{settings.api_v1_prefix}/media/blob/"
        ):
            limit = settings.media_blob_max_bytes
        declared = Headers(scope=scope).get("content-length", "")
        if declared.isdigit() and int(declared) > limit:
            await self._reject(send)
            return
        seen = 0
        exceeded = False
        replied = False

        async def _receive() -> Message:
            nonlocal seen, exceeded
            message = await receive()
            if message["type"] == "http.request":
                seen += len(message.get("body", b""))
                if seen > limit:
                    exceeded = True
                    raise _BodyTooLarge
            return message

        async def _send(message: Message) -> None:
            nonlocal replied
            if not exceeded:
                await send(message)
            elif not replied:
                # whatever the app made of the aborted read (400 / 500) becomes one 413
                replied = True
                await self._reject(send)

        try:
            await self.app(scope, _receive, _send)
        except _BodyTooLarge:
            if not replied:
                await self._reject(send)

    @staticmethod
    async def _reject(send: Send) -> None:
        body = json.dumps(
            {
                "code": "PAYLOAD_TOO_LARGE",
                "message": "Dữ liệu gửi lên quá lớn.",
                "details": {"max_bytes": settings.max_body_bytes},
                "trace": trace_for(413),
            }
        ).encode()
        await send(
            {
                "type": "http.response.start",
                "status": 413,
                "headers": [
                    (b"content-type", b"application/json"),
                    (b"content-length", str(len(body)).encode()),
                    (b"connection", b"close"),
                ],
            }
        )
        await send({"type": "http.response.body", "body": body})


class SecurityHeadersMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        async def _send(message: Message) -> None:
            if message["type"] == "http.response.start":
                h = MutableHeaders(scope=message)
                h.setdefault("X-Content-Type-Options", "nosniff")
                h.setdefault("X-Frame-Options", "DENY")
                h.setdefault("Referrer-Policy", "no-referrer")
                if not settings.is_dev:
                    h.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
            await send(message)

        await self.app(scope, receive, _send)
