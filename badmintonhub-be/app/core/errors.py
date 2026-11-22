"""API error type + handlers producing the envelope from docs/backend/API-CONVENTIONS.md §2."""

from typing import Any

import structlog
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.core.logging import trace_for

log = structlog.get_logger("errors")


class AppError(Exception):
    def __init__(
        self,
        status_code: int,
        code: str,
        message: str,
        details: dict[str, Any] | None = None,
        headers: dict[str, str] | None = None,
        *,
        persist: bool = False,
    ) -> None:
        """``persist=True``: the DB work done before raising is committed anyway
        (wrong OTP attempt counters, session revocation on token reuse…)."""
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message
        self.details = details or {}
        self.headers = headers
        self.persist = persist


def _body(status: int, code: str, message: str, details: dict[str, Any]) -> dict[str, Any]:
    return {"code": code, "message": message, "details": details, "trace": trace_for(status)}


def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(_: Request, exc: AppError) -> JSONResponse:
        return JSONResponse(
            _body(exc.status_code, exc.code, exc.message, exc.details),
            status_code=exc.status_code,
            headers=exc.headers,
        )

    @app.exception_handler(RequestValidationError)
    async def _validation(_: Request, exc: RequestValidationError) -> JSONResponse:
        fields = [
            {"field": ".".join(str(p) for p in e["loc"][1:]), "msg": e["msg"]} for e in exc.errors()
        ]
        return JSONResponse(
            _body(422, "VALIDATION_ERROR", "Dữ liệu không hợp lệ.", {"fields": fields}),
            status_code=422,
        )

    @app.exception_handler(StarletteHTTPException)
    async def _http(_: Request, exc: StarletteHTTPException) -> JSONResponse:
        code = {404: "NOT_FOUND", 405: "METHOD_NOT_ALLOWED"}.get(exc.status_code, "HTTP_ERROR")
        return JSONResponse(
            _body(exc.status_code, code, str(exc.detail), {}), status_code=exc.status_code
        )

    @app.exception_handler(Exception)
    async def _unhandled(_: Request, exc: Exception) -> JSONResponse:
        log.exception("unhandled_error", exc_info=exc)
        return JSONResponse(
            _body(500, "INTERNAL_ERROR", "Đã có lỗi xảy ra, vui lòng thử lại.", {}),
            status_code=500,
        )


def auth_required(message: str = "Bạn cần đăng nhập.", code: str = "AUTH_REQUIRED") -> AppError:
    return AppError(401, code, message, headers={"WWW-Authenticate": "Bearer"})


def not_found(code: str, message: str = "Không tìm thấy.") -> AppError:
    return AppError(404, code, message)


def validation_error(field: str, msg: str, message: str = "Dữ liệu không hợp lệ.") -> AppError:
    return AppError(
        422, "VALIDATION_ERROR", message, {"field": field, "fields": [{"field": field, "msg": msg}]}
    )
