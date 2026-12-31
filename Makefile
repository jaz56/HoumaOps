.PHONY: up down test seed logs k8s-up k8s-status k8s-down k8s-seed \
	load chaos demo demo-local gate semgrep gitleaks images trivy kind-up smoke zap kind-down

# Start everything and wait until it is healthy.
# App: http://localhost:8080
# API: http://localhost:8000/docs   Grafana: http://localhost:3000
# Prometheus: http://localhost:9090  Jaeger: http://localhost:16686
up: .env
	docker compose up -d --build --wait

# Stop everything. The data stays in the volume.
down: .env
	docker compose --profile test down

test: .env
	docker compose run --rm --build test

# Load the FICTIONAL demo incidents. Safe to run more than once.
seed: .env
	docker compose exec -T db psql -v ON_ERROR_STOP=1 -U houmaops -d houmaops < backend/seed.sql

logs: .env
	docker compose logs -f

# Kubernetes. Its own minikube cluster and its own ports: Compose can run at the same time.
# The context is always named, so these commands never touch another cluster.
KUBECTL = kubectl --context houmaops --namespace houmaops
ARGO = kubectl --context houmaops --namespace argocd

# Creates the cluster, the Secret, the monitoring and Argo CD. Argo CD then deploys the app itself,
# from the `deploy` branch on GitHub.
# Safe to run more than once. The first run downloads about 2.3 GB: if a slow network makes it
# time out, run it again, the cluster keeps downloading meanwhile.
# The ports are chosen when the cluster is created: Docker publishes them on localhost,
# for WSL and for the browser in Windows.
k8s-up: .env
	minikube start --profile houmaops --driver docker --cni calico \
		--kubernetes-version v1.37.0 --cpus 4 --memory 4g \
		--ports 127.0.0.1:8081:30080,127.0.0.1:3001:30300,127.0.0.1:9091:30090,127.0.0.1:16687:30686
	$(KUBECTL) apply -f k8s/base/namespace.yaml
	@# Through a pipe: the password is never on a command line.
	@grep '^POSTGRES_PASSWORD=' .env \
		| $(KUBECTL) create secret generic postgres --from-env-file=/dev/stdin --dry-run=client -o yaml \
		| $(KUBECTL) apply --server-side -f -
	@# Outside Argo CD, and first: the gate asks Prometheus before each deployment.
	$(KUBECTL) apply -k k8s/monitoring
	$(KUBECTL) rollout status deployment/prometheus --timeout 10m
	@# Server-side: the Argo CD definitions are too big for a normal apply.
	$(ARGO) apply --server-side --force-conflicts -k k8s/argocd/install
	$(ARGO) wait --for condition=established crd/applications.argoproj.io crd/appprojects.argoproj.io
	$(ARGO) rollout status deployment --timeout 10m
	$(ARGO) rollout status statefulset --timeout 10m
	$(ARGO) apply -f k8s/argocd/app.yaml
	@# From here Argo CD works alone. We only wait: the app last, it comes after the database.
	$(KUBECTL) wait --for create deployment/api deployment/web --timeout 10m
	$(KUBECTL) rollout status deployment --timeout 10m
	kubectl --context houmaops --namespace traefik wait --for create deployment/traefik --timeout 5m
	kubectl --context houmaops --namespace traefik rollout status deployment --timeout 10m
	@# The whole path: Ingress, nginx, API, database.
	curl -fsS -o /dev/null --retry 60 --retry-delay 1 --retry-all-errors http://localhost:8081/api/status
	@echo
	@echo "App:        http://localhost:8081"
	@echo "Grafana:    http://localhost:3001"
	@echo "Prometheus: http://localhost:9091"
	@echo "Jaeger:     http://localhost:16687"

# What did Argo CD do, and what did the gate say?
k8s-status:
	@$(ARGO) get application houmaops -o jsonpath='{"Sync:    "}{.status.sync.status}{"\nHealth:  "}{.status.health.status}{"\nLast:    "}{.status.operationState.phase}{" "}{.status.operationState.message}{"\n"}{range .status.conditions[*]}{"Problem: "}{.message}{"\n"}{end}'
	@$(KUBECTL) get deployment api web -o jsonpath='{range .items[*]}{"Running: "}{.spec.template.spec.containers[0].image}{"\n"}{end}'
	@$(KUBECTL) logs job/gate

# Stop the cluster. The data stays.
# To delete everything, data included: minikube delete --profile houmaops
k8s-down:
	minikube stop --profile houmaops

# Load the FICTIONAL demo incidents. Safe to run more than once.
k8s-seed:
	$(KUBECTL) exec -i postgres-0 -- psql -v ON_ERROR_STOP=1 -U houmaops -d houmaops < backend/seed.sql

# Load test of the minikube app: 20 visitors, GET only. Fails if we break our own SLO.
# Inside the Docker network of minikube, where the Ingress has the port 30080.
K6 = grafana/k6:2.4.0@sha256:d41bb79cd8de5a7ad619b53570e3712633e8bff0937010a5c6c57a4747e7a276
DURATION = 1m
load:
	docker run --rm --interactive --name houmaops-k6 --network houmaops \
		--env DURATION=$(DURATION) $(K6) run --quiet - < load/k6.js

# A real outage of the database on minikube, always repaired at the end, even after Ctrl+C.
# Afterwards, the gate refuses new versions for up to an hour.
chaos:
	scripts/chaos.sh

# The live demo, see docs/demo.md. Asks before it resets the data, and makes a backup first.
# `demo` opens a public tunnel until Ctrl+C. `demo-local` opens nothing and needs no internet.
demo:
	scripts/demo.sh

demo-local:
	scripts/demo.sh local

# Would the gate accept a deployment now? Deploys nothing. Fails if the answer is no.
gate:
	scripts/gate.sh

# Security scans. CI runs these same targets, with the same versions.
# Each scanner is an official image pinned by digest. Reports go to reports/, never committed.
SEMGREP = semgrep/semgrep:1.190.0@sha256:7addb2e70ff1a67e571b3b5ace219c6148b3cb0ba533008a6e1cf5d6ef164402
GITLEAKS = zricethezav/gitleaks:v8.30.1@sha256:c00b6bd0aeb3071cbcb79009cb16a60dd9e0a7c60e2be9ab65d25e6bc8abbb7f
TRIVY = aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36
ZAP = zaproxy/zap-stable:2.17.1@sha256:fe2488fefce791fb4cb8588a19b0a3b055f50c66fb6fb729e0f91e3a2c9d88d8
KIND_NODE = kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5

# The code is mounted read-only, and the scanners run as you, not as root.
SCAN = docker run --rm --user $(shell id -u):$(shell id -g) -e HOME=/tmp \
	-v "$(CURDIR)":/src:ro -v "$(CURDIR)/reports":/reports -w /src
# 15 minutes instead of 5: the first run downloads a 150 MB database, too slow for some networks.
TRIVY_IMAGE = $(SCAN) $(TRIVY) image --timeout 15m --cache-dir /reports/cache --scanners vuln

reports:
	mkdir -p reports/cache

# SAST: reads our code. Fails on any finding.
semgrep: | reports
	$(SCAN) $(SEMGREP) semgrep scan --config p/default --metrics off --error \
		--text --json-output /reports/semgrep.json

# Secrets in the whole git history. The report never shows the secret itself.
gitleaks: | reports
	$(SCAN) $(GITLEAKS) git --redact --verbose --report-format json --report-path /reports/gitleaks.json

# Both images, saved as files. Trivy, kind and the publish job all use these same files.
# --provenance=false: one plain image per file. CI signs its own attestation when it publishes.
BUILD = docker build --provenance=false --label org.opencontainers.image.source=https://github.com/jaz56/HoumaOps
images: | reports
	$(BUILD) --tag houmaops-api:ci backend
	$(BUILD) --tag houmaops-web:ci frontend
	docker save --output reports/houmaops-api.tar houmaops-api:ci
	docker save --output reports/houmaops-web.tar houmaops-web:ci

# Known vulnerabilities (CVE) in the images. The JSON report lists all of them, and is also turned
# into an SBOM: the list of everything the image contains. The last two lines are the gate:
# a CRITICAL that has a fix fails. `make -k` checks both images even if the first one fails.
trivy: trivy-api trivy-web
trivy-%: | reports
	$(TRIVY_IMAGE) --input /reports/houmaops-$*.tar --list-all-pkgs --format json --output /reports/trivy-$*.json
	$(SCAN) $(TRIVY) convert --format spdx-json --output /reports/sbom-$*.spdx.json /reports/trivy-$*.json
	$(TRIVY_IMAGE) --input /reports/houmaops-$*.tar --skip-db-update \
		--severity CRITICAL --ignore-unfixed --exit-code 1

# A temporary kind cluster running the images of `make images`. Needs kind 0.33.0.
CI_KUBECTL = kubectl --context kind-houmaops-ci

kind-up:
	kind create cluster --name houmaops-ci --image $(KIND_NODE) --config k8s/overlays/ci/kind.yaml --wait 2m
	kind load image-archive --name houmaops-ci reports/houmaops-api.tar
	kind load image-archive --name houmaops-ci reports/houmaops-web.tar
	$(CI_KUBECTL) apply -f k8s/base/namespace.yaml
	@# A random password, never shown: it dies with the cluster.
	@echo "POSTGRES_PASSWORD=$$(openssl rand -hex 16)" \
		| $(CI_KUBECTL) --namespace houmaops create secret generic postgres --from-env-file=/dev/stdin
	$(CI_KUBECTL) apply -k k8s/overlays/ci
	$(CI_KUBECTL) --namespace houmaops rollout status statefulset/postgres --timeout 5m
	$(CI_KUBECTL) --namespace houmaops wait --for condition=complete job/schema --timeout 3m
	$(CI_KUBECTL) --namespace houmaops rollout status deployment --timeout 3m

smoke:
	scripts/smoke.sh http://localhost:8082

# DAST: attacks the running API, starting from its /openapi.json. The target is fixed: this name
# exists only inside kind's Docker network, so ZAP cannot reach a public address by mistake.
# -silent: no add-on download, so the rules are the ones of the pinned image.
# Fails on any alert that security/zap.conf does not explain.
zap: | reports
	install -d -m 777 reports/zap # ZAP runs as its own user and writes its reports here
	cp security/zap.conf reports/zap/zap.conf
	docker run --rm --network kind -v "$(CURDIR)/reports/zap":/zap/wrk $(ZAP) zap-api-scan.py \
		-t http://houmaops-ci-control-plane:30800/openapi.json -f openapi -z "-silent" \
		-c zap.conf -r zap.html -J zap.json -w zap.md

kind-down:
	kind delete cluster --name houmaops-ci

# Created only if missing: your own .env is never overwritten.
.env:
	cp .env.example .env
