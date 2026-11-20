#!/usr/bin/env bash
# Visual + console QA of every route on a running Flutter web server (debug mode logs RenderFlex overflows).
# Usage: tool/qa_routes.sh <base_url> <out_dir> [platform=ios] [waitMs=9000]
# Example: tool/qa_routes.sh http://localhost:8090 /tmp/qa ios
set -u
BASE=${1:?base url}; OUT=${2:?out dir}; PLAT=${3:-ios}; WAIT=${4:-22000}
mkdir -p "$OUT"
ROUTES=(
  /splash /login /login/otp /onboarding/profile /onboarding/club
  /home /notifications /sessions /sessions/tonight /new/session /sessions/tonight/invite /s/8QXK2M
  /sessions/tonight/matches/new /matches/tonight-1/live /explore /venues/tan-phong
  /clubs /clubs/smashers-q7 /clubs/smashers-q7/feed /clubs/smashers-q7/leaderboard /clubs/smashers-q7/members
  /clubs/smashers-q7/fund /new/club /discover/clubs /c/Q7SMSH /clubs/smashers-q7/invite
  /clubs/smashers-q7/posts/new /posts/p1 /clubs/smashers-q7/fund/topup /clubs/smashers-q7/fund/expenses/new
  /clubs/smashers-q7/fund/approvals /clubs/smashers-q7/members/QA/grace /clubs/smashers-q7/members/QA/access
  /clubs/smashers-q7/audit /clubs/smashers-q7/audit/AUD-88219 /me /me/settings /me/edit /players/HN
  /search /offline /states /scan /clubs/smashers-q7/upgrade
)
DIR=$(cd "$(dirname "$0")" && pwd)
: > "$OUT/report.txt"
for r in "${ROUTES[@]}"; do
  name=$(echo "$r" | sed 's#^/##; s#/#_#g')
  res=$(node "$DIR/shot.mjs" "$BASE/?platform=$PLAT#$r" "$OUT/$name.png" "$WAIT" 2>&1)
  errs=$(echo "$res" | sed -n '/PAGE_ERRORS:/,/^saved/p' | grep -vE "PAGE_ERRORS:|^saved" | grep -iE "overflow|exception|error" | head -3 | tr '\n' ' ')
  printf '%-45s %s\n' "$r" "${errs:-OK}" | tee -a "$OUT/report.txt"
done
