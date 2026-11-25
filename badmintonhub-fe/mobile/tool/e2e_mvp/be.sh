#!/usr/bin/env bash
# Usage: tool/e2e_mvp/be.sh <command...>  — runs a command in badmintonhub-be with the MVP walk-through env.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/env.sh"
cd "$HERE/../../../../badmintonhub-be"
exec "$@"
