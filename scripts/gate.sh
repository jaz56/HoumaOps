#!/usr/bin/env bash
# Asks the deployment gate its question now, without deploying anything: a copy of the gate Job, under
# another name and without the Argo CD annotations. The running version does not change.
# Usage: scripts/gate.sh (a few seconds). Fails if the gate refuses, like the real one.
set -euo pipefail
cd "$(dirname "$0")/.."

kubectl="kubectl --context houmaops --namespace houmaops"
running() {
  $kubectl get deployment api web -o jsonpath='{range .items[*]}{.spec.template.spec.containers[0].image}{"\n"}{end}'
}

before=$(running)
$kubectl delete job gate-demo --ignore-not-found >/dev/null
sed -e 's/^  name: gate$/  name: gate-demo/' -e '/argocd\.argoproj\.io/d' k8s/overlays/local/gate.yaml \
  | $kubectl create -f - >/dev/null

result=''
for try in $(seq 60); do
  result=$($kubectl get job gate-demo -o jsonpath='{.status.succeeded}/{.status.failed}')
  [ "$result" = / ] || break
  sleep 1
done
$kubectl logs job/gate-demo
echo
echo "Still running:"
running
[ "$(running)" = "$before" ] || echo "WARN the version changed meanwhile: Argo CD deployed something"
[ "$result" = 1/ ]
