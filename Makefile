.PHONY: up down test seed logs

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

# Created only if missing: your own .env is never overwritten.
.env:
	cp .env.example .env
