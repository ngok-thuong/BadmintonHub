#!/usr/bin/env bash
# Recreate the walk-through DB ($E2E_DB, default bh_mvp) from template_postgis, migrate and seed CANON.
# Usage: E2E_DB=bh_j1 tool/e2e_mvp/reset_db.sh 23:45   (tonight's start: match creation opens 30 min before it)
# Stop the API / worker of that stack first (open connections block DROP DATABASE).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
DB="${E2E_DB:-bh_mvp}"
TONIGHT="${1:?usage: reset_db.sh HH:MM}"
PG="docker exec badmintonhub-be-postgres-1"
$PG dropdb -U badminton --if-exists "$DB"
$PG createdb -U badminton -T template_postgis "$DB"
"$HERE/be.sh" uv run alembic upgrade head >/dev/null
"$HERE/be.sh" uv run python -m app.scripts.seed_canon --tonight "$TONIGHT" --check-in >/dev/null
echo "$DB reset, tonight $TONIGHT, everyone checked in"
