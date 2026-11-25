#!/usr/bin/env bash
# Repeated runs hit the per-email OTP limit (5/hour). Clears ONLY the per-email OTP counters in the walk-through's
# own Redis DB (redis://localhost:6380/${E2E_REDIS_DB:-3}, see env.sh). Never point this at another DB.
set -e
DB="${E2E_REDIS_DB:-3}"
R="docker exec badmintonhub-be-redis-1 redis-cli -n $DB"
for k in $($R --scan --pattern 'rl:otp:email:1h:*') $($R --scan --pattern 'rl:otp:email:24h:*'); do $R del "$k" >/dev/null; done
echo "otp per-email counters cleared (redis db $DB)"
