#!/usr/bin/env bash
# A real outage, on purpose: stops the database of the minikube app under traffic, waits until the
# alert fires, then restores it. Prints the measured timeline (UTC). GET requests only.
# The database is ALWAYS restored: at the end, on an error, and on Ctrl+C.
# Usage: scripts/chaos.sh (3 to 6 minutes)
set -euo pipefail
cd "$(dirname "$0")/.."

app=http://localhost:8081
prometheus=http://localhost:9091
kubectl="kubectl --context houmaops --namespace houmaops"
repair="$kubectl scale statefulset/postgres --replicas 1"

fail() { echo "FAIL $1"; exit 1; }
event() { echo "$(date -u +%H:%M:%S)  $1"; }
status() { curl -s -m 10 -o /dev/null -w '%{http_code}' "$app/api/status" || true; } # 000 if no answer
# The rule of the tank and of the gate: more than 1% of errors in the last hour.
tank_empty() {
  curl -s -m 5 "$app/self" | python3 -c '
import json, sys
result = json.load(sys.stdin)["data"]["result"]
sys.exit(not (result and float(result[0]["value"][1]) > 0.01))' 2>/dev/null
}
alert() { # is our alert in this state: pending or firing?
  curl -s -m 5 -G "$prometheus/api/v1/query" \
    --data-urlencode "query=ALERTS{alertname=\"ApiErrorRatioHigh\",alertstate=\"$1\"}" \
    | grep -q '"alertname"'
}

# Nothing is touched before these checks.
[ "$(status)" = 200 ] || fail "the app does not answer 200 on $app: run make k8s-up"
[ "$($kubectl get statefulset postgres -o jsonpath='{.spec.replicas}')" = 1 ] || fail "postgres is not at 1 replica"
curl -fs -m 5 -o /dev/null "$prometheus/-/ready" || fail "Prometheus is not ready"
if alert firing || alert pending; then fail "the alert of the last outage is still active: wait 5 minutes"; fi
if docker container inspect houmaops-k6 >/dev/null 2>&1; then fail "make load is already running"; fi

log=$(mktemp)
traffic=''
restore() {
  code=$?
  trap '' INT TERM HUP PIPE # from here, a second Ctrl+C changes nothing
  set +e
  for try in $(seq 30); do
    $repair >/dev/null 2>&1 && break
    sleep 2
  done
  while [ -n "$traffic" ] && kill -0 "$traffic" 2>/dev/null; do # k6 may still be starting
    docker stop houmaops-k6 >/dev/null 2>&1
    sleep 1
  done
  if $kubectl rollout status statefulset/postgres --timeout 3m >/dev/null; then
    event "postgres is at 1 replica and ready"
  else
    echo "FAIL postgres is not ready. Repair it by hand: $repair"
    code=1
  fi
  echo; cat "$log"; rm -f "$log"
  exit "$code"
}
trap restore EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

echo "If this script is killed with kill -9, repair by hand: $repair"
make --no-print-directory load DURATION=15m >"$log" 2>&1 &
traffic=$!
event "traffic starts: 20 visitors, GET only"
empty=''
if tank_empty; then empty=1; event "note: the tank is already empty, from an older outage"; fi
sleep 30
docker container inspect houmaops-k6 >/dev/null 2>&1 || fail "k6 did not start"

$kubectl scale statefulset/postgres --replicas 0 >/dev/null
event "postgres scaled to 0"
start=$SECONDS
down='' pending='' firing=''
until [ -n "$firing" ]; do
  [ $((SECONDS - start)) -lt 240 ] || fail "no alert after 4 minutes"
  if [ -z "$down" ] && [ "$(status)" = 503 ]; then down=1; event "FAILURE: first 503 seen"; fi
  if [ -z "$empty" ] && tank_empty; then empty=1; event "the tank is empty: the gate refuses"; fi
  if [ -z "$pending" ] && { alert pending || alert firing; }; then pending=1; event "DETECTION: alert pending"; fi
  if alert firing; then firing=1; event "ALERT: firing"; fi
  sleep 1
done

$repair >/dev/null
event "postgres scaled back to 1"
# Each API replica reconnects at its own pace: ten good answers in a row mean that both are back.
start=$SECONDS good=0
while [ "$good" -lt 10 ]; do
  [ $((SECONDS - start)) -lt 300 ] || fail "no recovery after 5 minutes"
  now=$(date -u +%H:%M:%S)
  if [ "$(status)" = 200 ]; then
    if [ "$good" = 0 ]; then first=$now; fi
    good=$((good + 1))
  else
    good=0
  fi
  sleep 0.5
done
echo "$first  RECOVERY: first of 10 good answers in a row"
