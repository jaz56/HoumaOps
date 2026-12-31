.PHONY: up down test seed logs k8s-up k8s-down k8s-seed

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

# Safe to run more than once. The first run downloads about 2 GB: if a slow network makes it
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
	@# A Job cannot be modified: delete the old one, the new one runs again.
	$(KUBECTL) delete job schema --ignore-not-found
	@# Two namespaces in this one, houmaops and traefik, so none is given here.
	kubectl --context houmaops apply -k k8s/overlays/local
	$(KUBECTL) apply -k k8s/monitoring
	$(KUBECTL) rollout status statefulset/postgres --timeout 10m
	$(KUBECTL) wait --for condition=complete job/schema --timeout 5m
	$(KUBECTL) rollout status deployment --timeout 10m
	kubectl --context houmaops --namespace traefik rollout status deployment --timeout 10m
	@# The whole path: Ingress, nginx, API, database.
	curl -fsS -o /dev/null --retry 60 --retry-delay 1 --retry-all-errors http://localhost:8081/api/status
	@echo
	@echo "App:        http://localhost:8081"
	@echo "Grafana:    http://localhost:3001"
	@echo "Prometheus: http://localhost:9091"
	@echo "Jaeger:     http://localhost:16687"

# Stop the cluster. The data stays.
# To delete everything, data included: minikube delete --profile houmaops
k8s-down:
	minikube stop --profile houmaops

# Load the FICTIONAL demo incidents. Safe to run more than once.
k8s-seed:
	$(KUBECTL) exec -i postgres-0 -- psql -v ON_ERROR_STOP=1 -U houmaops -d houmaops < backend/seed.sql

# Created only if missing: your own .env is never overwritten.
.env:
	cp .env.example .env
