"""API error type + handlers producing the envelope from docs/backend/API-CONVENTIONS.md §2."""

import secrets
from typing import Any

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse


class AppError(Exception):
    def __init__(
        self,
        status_code: int,
        code: str,
        message: str,
        details: dict[str, Any] | None = None,
        headers: dict[str, str] | None = None,
    ) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.code = code
        self.message = message
        self.details = details or {}
        self.headers = headers


def _body(status: int, code: str, message: str, details: dict[str, Any]) -> dict[str, Any]:
    return {
        "code": code,
        "message": message,
        "details": details,
        "trace": f"SC-{status}-{secrets.token_hex(2).upper()}",
    }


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


def auth_required(message: str = "Bạn cần đăng nhập.", code: str = "AUTH_REQUIRED") -> AppError:
    return AppError(401, code, message, headers={"WWW-Authenticate": "Bearer"})
