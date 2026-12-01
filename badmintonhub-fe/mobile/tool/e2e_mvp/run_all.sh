#!/usr/bin/env bash
# Run the Sprint 6 MVP journeys in order against the running stack (see docs/backend/MVP_WALKTHROUGH.md §1).
# J1's backend match check needs tonight's session to start within 30 minutes (seed with --tonight HH:MM --check-in).
cd "$(dirname "$0")"
./reset_otp_limits.sh
rc=0
for j in j0 j0s j1 j4 j5 j10; do
  echo "=================== $j"
  node "$j.mjs" > "/tmp/bh-$j.log" 2>&1 || rc=1
  sed -n '/summary$/,/^--- api calls/p' "/tmp/bh-$j.log" | sed '$d'
done
exit $rc
