#!/usr/bin/env bash
# Prepares the live demo on minikube: checks everything, resets the data (after a question and a
# backup), then opens a temporary public address for the phones of the class, with a QR code.
# The tunnel ALWAYS stops with this script: at the end, on an error, and on Ctrl+C.
# Usage: scripts/demo.sh         with the tunnel
#        scripts/demo.sh local   without internet: three browsers on this computer
set -euo pipefail
cd "$(dirname "$0")/.."

app=http://localhost:8081
prometheus=http://localhost:9091
kubectl="kubectl --context houmaops --namespace houmaops"
psql="$kubectl exec -i postgres-0 -- psql -q -v ON_ERROR_STOP=1 -U houmaops -d houmaops"
image=cloudflare/cloudflared:2026.12.2@sha256:1984c699f48667554b8249e4f4953bf3d217ec20a9f6974a3770fb79712087e4
stop="docker rm --force houmaops-tunnel"
mode=${1:-tunnel}

fail() { echo "FAIL $1"; exit 1; }
# Asks Cloudflare for the new address directly: our own DNS could remember that it did not exist
# a second ago. Not used for localhost.
dns=(--doh-url https://1.1.1.1/dns-query)
code() { curl -s -m 10 --path-as-is "${dns[@]}" -o /dev/null -w '%{http_code}' "$@" || true; } # 000 if no answer

# Can a visitor reach what the page needs, and nothing else? Stops at the first surprise.
check_exposed() { # base address
  local path got
  for path in / /index.js /self /api/status /api/incidents; do
    got=$(code "$1$path")
    [ "$got" = 200 ] || { echo "FAIL $path: expected 200, got $got"; return 1; }
  done
  # An invalid report: it reaches the API, which refuses it. Nothing is stored.
  got=$(code -H 'Content-Type: application/json' -d '{}' "$1/api/reports")
  [ "$got" = 422 ] || { echo "FAIL /api/reports: expected 422, got $got"; return 1; }
  for path in /api/docs /api/redoc /api/openapi.json /api/health /api/metrics /api/status/../docs \
    /api/%64ocs /docs /metrics /grafana /d/houmaops-tunis /graph /api/v1/query /api/traces /search; do
    got=$(code "$1$path")
    [ "$got" = 404 ] || { echo "FAIL $path must be private: expected 404, got $got"; return 1; }
  done
  echo "ok   public: the page and its 4 API paths. Private: docs, metrics, Grafana, Prometheus, Jaeger"
}

local_instructions() {
  echo
  echo "Without internet: open $app in three browsers that share nothing."
  echo "  1. Chrome, normal window   2. Chrome, private window   3. Edge or Firefox"
}

[ "$mode" = tunnel ] || [ "$mode" = local ] || fail "usage: scripts/demo.sh [local]"

# ---- 1. Is everything healthy? Nothing is touched before these checks. ----

$kubectl rollout status statefulset/postgres --timeout 2m >/dev/null || fail "postgres is not ready: run make k8s-up"
$kubectl rollout status deployment --timeout 2m >/dev/null || fail "a deployment is not ready: see make k8s-status"
good=0
for try in $(seq 60); do # ten good answers in a row: both API replicas are ready
  if [ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$app/api/status" || true)" = 200 ]; then
    good=$((good + 1))
  else
    good=0
    sleep 1
  fi
  [ "$good" -lt 10 ] || break
done
[ "$good" = 10 ] || fail "the app does not answer on $app"
for page in "$prometheus/-/ready" http://localhost:3001/api/health http://localhost:16687/; do
  curl -fs -m 5 -o /dev/null "$page" || fail "no answer from $page"
done
if curl -fs -m 5 "$prometheus/api/v1/alerts" | grep -q ApiErrorRatioHigh; then
  fail "the alert of the last outage is still active: wait 5 minutes"
fi
check_exposed "$app" || fail "this version of the app must not be public: the tunnel stays closed"
echo "ok   app, database, Prometheus, Grafana and Jaeger answer"
curl -fs -m 5 "$app/self" | python3 -c '
import json, sys
result = json.load(sys.stdin)["data"]["result"]
if result and float(result[0]["value"][1]) > 0.01:
    print("WARN the HoumaOps tank is already empty (make chaos, less than an hour ago): it cannot drain live")'

# ---- 2. The data: a question, a backup, then the reset. ----

echo
echo "In the database now:"
$psql -At -c "SELECT count(*) || ' reports' FROM reports" \
  -c "SELECT count(*) || ' incidents, including ' || count(*) FILTER (WHERE demo) || ' fictional ones' FROM incidents" \
  </dev/null # or kubectl would read the answer to the next question
read -r -p "Delete them all and load the fictional demo data? Type reset, or Enter to keep them: " answer || answer=''
if [ "$answer" = reset ]; then
  mkdir -p backups
  backup=backups/houmaops-$(date +%Y%m%d-%H%M%S).sql
  # umask: only you can read the file. The dump is complete only if it has its last line.
  (umask 077 && $kubectl exec postgres-0 -- pg_dump --clean --if-exists -U houmaops -d houmaops >"$backup") \
    || fail "no backup, so no reset"
  grep -q '^-- PostgreSQL database dump complete' "$backup" || fail "incomplete backup, so no reset"
  echo "ok   backup in $backup"
  $psql -c 'TRUNCATE reports, incidents' </dev/null
  $psql <backend/seed.sql
  echo "ok   data reset: fictional demo incidents only"
else
  echo "ok   data kept: nothing was deleted"
fi

# ---- 3. The public address. ----

echo
if [ "$mode" = local ]; then
  local_instructions
  exit 0
fi

if docker container inspect houmaops-tunnel >/dev/null 2>&1; then
  fail "a tunnel already exists. Stop it: $stop"
fi
docker image inspect "$image" >/dev/null 2>&1 || docker pull "$image" || { local_instructions; fail "cannot download cloudflared"; }

close() {
  code=$?
  trap '' INT TERM HUP PIPE # from here, a second Ctrl+C changes nothing
  set +e
  $stop >/dev/null 2>&1
  if docker container inspect houmaops-tunnel >/dev/null 2>&1; then
    echo "FAIL the tunnel is still open. Stop it: $stop"
    code=1
  else
    echo "The tunnel is closed."
  fi
  exit "$code"
}
trap close EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

echo "If this script is killed with kill -9, close the tunnel by hand: $stop"
# In the Docker network of minikube, like k6: port 30080 is the Ingress. cloudflared sends everything
# to this one address, so a visitor cannot choose another port. No restart policy: it never starts alone.
docker run --detach --rm --name houmaops-tunnel --network houmaops \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  "$image" tunnel --no-autoupdate --metrics 127.0.0.1:20241 --url http://houmaops:30080 >/dev/null

url='' ready=''
for try in $(seq 45); do
  [ "$try" -lt 30 ] || dns=() # this network blocks 1.1.1.1? Use the normal DNS
  log=$(docker logs houmaops-tunnel 2>&1) || break # it stopped
  # api.trycloudflare.com appears in error messages: it is not our address.
  url=$(echo "$log" | grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' | grep -v '//api\.' | head -n 1) || true
  if [ -n "$url" ] && [[ $log == *"Registered tunnel connection"* ]] && [ "$(code "$url/")" = 200 ]; then
    ready=1
    break
  fi
  sleep 1
done
if [ -z "$ready" ]; then
  echo "${log:-}" | tail -n 3
  local_instructions
  fail "the tunnel does not work: no internet, or the network blocks port 7844. Try the hotspot of a phone"
fi
check_exposed "$url" || fail "the public address shows too much, or not enough"

echo
if command -v qrencode >/dev/null; then
  qrencode -t ANSIUTF8 "$url"
else
  echo "No QR code: sudo apt install qrencode"
fi
echo "  $url"
echo
echo "PUBLIC until you press Ctrl+C."
docker wait houmaops-tunnel >/dev/null & # in the background, so a signal is handled at once
wait $! || true
local_instructions
fail "the tunnel stopped by itself"
