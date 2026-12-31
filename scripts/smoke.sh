#!/usr/bin/env bash
# Smoke test: does the deployed app work from end to end (nginx, API, database)?
# It sends reports, so use it only on a temporary cluster.
# Usage: scripts/smoke.sh http://localhost:8082
set -euo pipefail
url=$1

check() { # name, expected, actual
  if [ "$2" != "$3" ]; then
    echo "FAIL $1: expected $2, got $3"
    exit 1
  fi
  echo "ok   $1"
}

code() { curl -s -m 10 -o /dev/null -w '%{http_code}' "$url$1" || true; } # 000 if no answer
count() { curl -fsS "$url$1" | python3 -c 'import json, sys; print(len(json.load(sys.stdin)))'; }

report() { # reporter (one digit), up. Prints the answer of the API.
  curl -fsS "$url/api/reports" -H 'Content-Type: application/json' -d "{
    \"houma\": \"ariana\", \"service\": \"water\", \"up\": $2,
    \"reporter\": \"00000000-0000-4000-8000-00000000000$1\",
    \"at\": \"$(date -u +%Y-%m-%dT%H:%M:%S.%6NZ)\"}"
}

# Each replica connects to the database at its own pace. Ten good answers in a row
# mean that both are ready. Gives up after 3 minutes.
ready=0
while [ "$ready" -lt 10 ]; do
  if [ "$SECONDS" -gt 180 ]; then
    echo "FAIL not ready after 3 minutes"
    exit 1
  fi
  if [ "$(code /api/status)" = 200 ]; then ready=$((ready + 1)); else ready=0; sleep 1; fi
done

check "page" 200 "$(code /)"
check "6 houmas x 3 services" 18 "$(count /api/status)"
before=$(count '/api/incidents?houma=ariana')
check "1st down report: no incident" '{"state":"up"}' "$(report 1 false)"
check "2nd down report: no incident" '{"state":"up"}' "$(report 2 false)"
check "3rd down report: incident opens" '{"state":"down"}' "$(report 3 false)"
check "1st up report: still open" '{"state":"down"}' "$(report 1 true)"
check "2nd up report: incident closes" '{"state":"up"}' "$(report 2 true)"
check "incident recorded" $((before + 1)) "$(count '/api/incidents?houma=ariana')"
check "unknown houma refused" 422 "$(code '/api/incidents?houma=paris')"
# No Prometheus in this cluster: nginx must start anyway, and only this path may fail.
check "our own budget: no Prometheus here" 502 "$(code /self)"
for path in metrics health docs redoc openapi.json; do
  check "$path not public" 404 "$(code "/api/$path")"
done

# The rate limit. The reports are invalid ({}), so the API answers 422 and stores nothing.
burst() { # how many at once. Prints how many of each status: "40 422"
  curl -s -m 30 -Z --parallel-immediate --parallel-max "$1" -o /dev/null -w '%{http_code}\n' \
    -H 'Content-Type: application/json' -d '{}' "$url/api/reports?[1-$1]" | sort | uniq -c | xargs
}
sleep 1 # the reports above leave the limit
check "a class of 40 at once: nobody refused" "40 422" "$(burst 40)"
flood=$(burst 300)
check "a flood of 300: some accepted, some 429, nothing else" "422 429" \
  "$(echo "$flood" | awk '{print $2, $4 $6}')"
