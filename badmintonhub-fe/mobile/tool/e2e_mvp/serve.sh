#!/usr/bin/env bash
# Serve the Flutter web build on :8092 with SPA fallback (go_router path URLs).
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE/../../build/web" || exit 1
exec python3 "$HERE/spa_server.py"
