#!/usr/bin/env bash
# Runs one k6 script with a local `k6` binary if present, else the grafana/k6 docker image.
#   loadtest/run.sh auth|notifications|ws|fund_topup|scoring_batch [extra k6 args, e.g. -e USERS=10]
# BASE_URL defaults to http://127.0.0.1:8010 (docker compose API port).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
name="${1:?usage: run.sh <auth|notifications|ws|fund_topup|scoring_batch> [k6 args]}"
shift
base="${BASE_URL:-http://127.0.0.1:8010}"
[ -f "$here/fixtures.json" ] || { echo "missing loadtest/fixtures.json: run 'uv run python -m loadtest.setup_fixtures' first" >&2; exit 1; }
if command -v k6 >/dev/null 2>&1; then
  exec k6 run -e BASE_URL="$base" "$@" "$here/k6/$name.js"
fi
exec docker run --rm -i --network host -v "$here:/loadtest:ro" \
  grafana/k6 run -e BASE_URL="$base" "$@" "/loadtest/k6/$name.js"
