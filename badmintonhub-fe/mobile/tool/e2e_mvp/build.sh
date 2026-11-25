#!/usr/bin/env bash
# Build the Flutter web bundle that the walk-through drives (API on :${E2E_API_PORT:-8110}, see lib.mjs / env.sh).
set -e
cd "$(dirname "$0")/../.."
exec flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:${E2E_API_PORT:-8110}/api/v1 "$@"
