# HoumaOps

"Your neighbourhood is production." HoumaOps monitors water, power and internet
in Tunis neighbourhoods (houmas) the way SREs monitor servers: SLOs, incidents,
MTTR and error budgets. Residents are the probes. HoumaOps also monitors itself
by the same rules.

Individual student DevOps project. I must be able to explain every line orally.

## Hard rules

- Backend: `backend/app/*.py` stays UNDER 150 lines in total (`wc -l`, everything
  counted). CI fails above that. Do not compress code to cheat: remove features.
- One GitHub issue = one branch = one Pull Request. Never commit to `main`.
- Never run `git push` and never create a Pull Request. Commit locally on the branch,
  then give me the exact commands to push and open the PR myself. After I push, you
  may read the CI results.
- Never merge a PR. I read it, then I merge it.
- Never write peer-review comments for me.
- No secrets in the repo. Provide `.env.example` and a Secret template only.
- Never invent results. Scan output, metrics and screenshots come from real runs.
- Seeded data is fictional: the UI shows a "demo data" banner while it is loaded.
- Look up current stable versions before adding a dependency, image or action.
  Pin them. Pin third-party GitHub Actions to a full commit SHA.
- Prefer the simplest thing that works. Ask before adding a tool not listed here.
- After each task, give me: what changed, how to run it, and 3 questions a
  professor could ask about it, with short answers.

## Stack

| Part | Choice |
|---|---|
| Backend | Python, FastAPI, psycopg 3 with parameterised SQL, no ORM |
| Database | PostgreSQL |
| Frontend | Vite + TypeScript, no heavy UI library, served by unprivileged nginx |
| Metrics | prometheus-client, Prometheus, Grafana |
| Tracing | OpenTelemetry via the `opentelemetry-instrument` command, Jaeger |
| Logs | JSON on stdout, each line carrying the trace_id |
| CI/CD | GitHub Actions, GHCR, kind in CI |
| Kubernetes | minikube (Calico CNI), Kustomize, Traefik (Ingress), Argo CD |
| Security | Semgrep (SAST), OWASP ZAP (DAST), Trivy, Gitleaks |
| Load | k6 |

## Domain rules

- Houmas are a fixed list: la-marsa, ariana, charguia, le-bardo, ben-arous,
  el-menzah. Services: water, power, internet. Any other value returns 422.
  (This also keeps Prometheus label cardinality bounded.)
- A report = houma, service, up (true/false), reporter (random UUID made by the
  browser), at (event time: at most 24 h old, and at most 2 minutes in the future).
  A future "at" within those 2 minutes is phone clock skew: it is clamped to the
  server's now. Beyond that, 422.
- An incident OPENS when QUORUM different reporters (env, default 3) say "down"
  within 30 minutes. It starts at the earliest of those reports.
- It CLOSES when 2 different reporters say "up" after it started.
- Handle a report in one transaction, with an advisory lock per houma+service,
  so two replicas cannot open the same incident twice.
- SLO: 99% over a rolling 30 days, so the error budget is 432 minutes.
  budget_remaining = max(0, 1 - downtime_minutes / 432).
- MTTR = mean duration of closed incidents.
- No names, phone numbers, exact addresses or IPs are stored.

## API

- `POST /reports`
- `GET /status`: per houma and service: state, budget_remaining,
  downtime_minutes, mttr_minutes
- `GET /incidents?houma=`
- `GET /health`
- `GET /metrics`

If the database is down, data endpoints return 503. `/health` does NOT check the
database, on purpose: a shared dependency failing must not take every pod out of
the Service, and the 503s must be counted in our own SLO.

## Metrics

- `http_requests_total{method,route,status}` and
  `http_request_duration_seconds{route}`, excluding /health and /metrics.
  Use the route template, never the raw URL.
- `houma_error_budget_remaining_ratio{houma,service}`
- `houma_incident_open{houma,service}`
- The houma gauges are read from the database at scrape time, so every replica
  reports the same value. Aggregate them with `max by (houma, service)`. If the
  database is down, /metrics must still serve the HTTP metrics.

## Layout

    backend/    app/, tests/, schema.sql, seed.sql, Dockerfile
    frontend/   src/, nginx.conf, Dockerfile
    k8s/        base/, overlays/ci, overlays/local, monitoring/, argocd/
    load/       k6 scripts
    scripts/    demo.sh, chaos.sh
    docs/       evidence/, report.md, adr/
    compose.yaml  Makefile  README.md
