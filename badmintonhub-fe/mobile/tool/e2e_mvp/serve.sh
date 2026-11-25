#!/usr/bin/env bash
# Serve the Flutter web build on :8192 (hash routing; SPA fallback kept for deep links).
HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE/../../build/web" || exit 1
exec python3 "$HERE/spa_server.py"
