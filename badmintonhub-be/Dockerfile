FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy

# uv for fast dependency install. Pinned by version and digest (SECURITY_REVIEW O-6): a
# moving tag would let an upstream push change the build. Bump both together.
COPY --from=ghcr.io/astral-sh/uv:0.9.5@sha256:f459f6f73a8c4ef5d69f4e6fbbdb8af751d6fa40ec34b39a1ab469acd6e289b7 /uv /uvx /bin/

# Unprivileged runtime user (fixed uid/gid so volume permissions are predictable).
RUN groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /app --shell /usr/sbin/nologin app

WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

COPY . .
RUN uv sync --frozen --no-dev

# Code and venv stay root-owned (read-only for the app user). `uv run` must not try to
# re-sync the venv at start, and the venv is first on PATH for plain `alembic` / `uvicorn`.
ENV PATH="/app/.venv/bin:$PATH" \
    UV_NO_SYNC=1 \
    UV_CACHE_DIR=/tmp/uv-cache

USER app:app

EXPOSE 8000
# --ws-max-size: 64 KiB WebSocket frames (SECURITY_REVIEW O-3, ARCHITECTURE §12).
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--ws-max-size", "65536"]
