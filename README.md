# HoumaOps

**Your neighbourhood is production.**

HoumaOps monitors water, power and internet in six neighbourhoods (*houmas*) of Tunis, the way SREs
monitor servers: SLOs, incidents, MTTR and error budgets. The residents are the probes: they report
"it's out" and "it's back".

![Six houses with a water tank on the roof](docs/evidence/web-wide.png)

*Fictional demo data.* The water level is the error budget left. A leaking tank is an open incident.

## The rules

| | |
|---|---|
| An incident opens | when 3 different residents say "down" within 30 minutes |
| It closes | when 2 different residents say "up" |
| SLO | 99% over 30 days, so 432 minutes of outage allowed |
| MTTR | mean duration of the closed incidents |

HoumaOps also has an SLO for itself: 99% of its API requests without a server error, with a
dashboard and an alert. The seventh tank, on a dark cabinet, is our own error budget over the last hour.
It is empty exactly when the [deployment gate](docs/adr/0001-error-budget-gate.md) refuses a new version.

## Architecture

```mermaid
flowchart LR
    resident([Resident's browser]) --> traefik[Traefik<br/>Kubernetes only]
    traefik --> web[web<br/>nginx + TypeScript]
    web -->|/self: one fixed query| prometheus
    web -->|/api| api[api<br/>FastAPI, 2 replicas<br/>in Kubernetes]
    api --> db[(PostgreSQL)]
    api -.->|traces| jaeger[Jaeger]
    prometheus[Prometheus] -.->|reads /metrics| api
    grafana[Grafana] -.-> prometheus
```

The backend is limited to 150 lines, and CI checks it.

| Folder | Content |
|---|---|
| `backend/` | API, SQL, tests |
| `frontend/` | web app: French and Tunisian Arabic, works offline |
| `k8s/` | Kustomize manifests, Prometheus and Grafana configuration |
| `scripts/`, `security/` | smoke test, deployment script, outage on purpose, live demo, ZAP rules |
| `load/` | k6 load test |
| `docs/adr/` | decisions and their reasons |
| `docs/evidence/` | results of real runs |

## Quick start with Docker Compose

You need Linux or WSL, `git`, `make` and Docker with Compose. The first run downloads the images.

```bash
git clone https://github.com/jaz56/HoumaOps.git
cd HoumaOps
make up      # builds, starts, and waits until everything is healthy
make seed    # loads the fictional incidents
```

| Page | Address |
|---|---|
| App | http://localhost:8080 |
| API documentation | http://localhost:8000/docs |
| Grafana | http://localhost:3000 |
| Prometheus | http://localhost:9090 |
| Jaeger | http://localhost:16686 |

`make up` creates `.env` from `.env.example` if it is missing. To choose your own password, edit
`.env` **before** the first `make up`: PostgreSQL reads it only when it creates its volume.

```bash
make test    # runs the tests against a separate, temporary PostgreSQL
make down    # stops everything, keeps the data
```

`make logs` follows the logs (Ctrl+C to leave).

## API examples

With Compose running. The web app passes on only what the page needs: `/api/reports`, `/api/status` and
`/api/incidents`. So in Kubernetes these three are at `http://localhost:8081/api`, and the rest (documentation,
health, metrics) is not reachable from outside.

Define a small function that sends one report from a new resident:

```bash
report() {
  curl -s http://localhost:8000/reports -H 'Content-Type: application/json' -d "{
    \"houma\": \"la-marsa\", \"service\": \"internet\", \"up\": $1,
    \"reporter\": \"$(cat /proc/sys/kernel/random/uuid)\", \"at\": \"$(date -u +%Y-%m-%dT%H:%M:%S.%6NZ)\"}"
  echo
}
```

Three residents say "down". The third one opens the incident:

```bash
report false   # {"state":"up"}
report false   # {"state":"up"}
report false   # {"state":"down"}
```

Two residents say "up". The second one closes it:

```bash
report true    # {"state":"down"}
report true    # {"state":"up"}
```

Read the results:

```bash
curl -s 'http://localhost:8000/incidents?houma=la-marsa'
curl -s http://localhost:8000/status
curl -s http://localhost:8000/health
curl -s http://localhost:8000/metrics | grep houma_
curl -s 'http://localhost:8000/incidents?houma=paris'   # 422: not a known houma
```

Every answer has an `X-Trace-Id` header. Search for this id in Jaeger to see the request:

```bash
curl -s -o /dev/null -D - http://localhost:8000/status | grep -i x-trace-id
```

## Kubernetes with minikube

You also need `kubectl` and `minikube`, and 4 GB of free memory. The cluster has its own profile,
`houmaops`, and its own ports, so it can run next to Compose.

```bash
make k8s-up     # creates the cluster, installs Argo CD, which deploys the app
make k8s-seed   # loads the fictional incidents
```

App: http://localhost:8081. Grafana: http://localhost:3001. Prometheus: http://localhost:9091.
Jaeger: http://localhost:16687.

The first run downloads about 2.3 GB. If a slow network makes it time out, run it again.
Use the same `.env` each time: the database keeps the password of its first start.

### Deployment with Argo CD

Nobody deploys by hand. After a merge to `main`, CI writes the new image tags to the `deploy` branch.
Argo CD, in minikube, reads this branch every 2 to 3 minutes and applies it.

Before each deployment, a gate asks Prometheus for our own error ratio over the last hour. Above 1%, the
new version is refused and the current one keeps running. Argo CD asks again every 2 minutes.
A PR whose title starts with `[hotfix]` skips the gate. The reasons and the limits are in
[ADR 0001](docs/adr/0001-error-budget-gate.md).

```bash
make k8s-status   # what is deployed, and what the gate said
```

To go back to an older version, revert its PR on `main`. The database password is not in Git, and Argo CD
is not allowed to manage any Secret or volume.

```bash
make k8s-down   # stops the cluster, keeps the data
```

### Load test and outage on purpose

```bash
make load    # 1 minute, 20 visitors. Fails if more than 1% of the API requests fail
make chaos   # stops the database under traffic until the alert fires, then restores it
```

Both send GET requests only. `make chaos` always restores the database, even after Ctrl+C. Afterwards the gate
refuses new versions for up to an hour, until the errors leave its window. The measured result is in the
[postmortem](docs/evidence/postmortem.md).

### Live demo

```bash
make demo         # checks everything, asks before resetting the data, then opens a public address with a QR code
make demo-local   # the same without the public address: no internet needed
make gate         # asks the deployment gate its question, without deploying
```

`make demo` needs `qrencode` for the QR code (`sudo apt install qrencode`) and downloads cloudflared once (30 MB).
The Cloudflare tunnel exists only while the script runs: Ctrl+C closes it. It shows the page and the API paths
above, never Grafana, Prometheus, Jaeger, `/metrics` or the API documentation. The script checks this each time, and
refuses to open the tunnel otherwise. While it is open, Cloudflare sees the IP addresses of the visitors. HoumaOps
does not store them.

Reports are limited to 20 per second for everybody together, after a first burst of 100. Above that, the answer is
429 and the phone sends the report again later.

The script of the presentation, in French, is in [docs/demo.md](docs/demo.md), with the measured proof in
[docs/evidence/demo.md](docs/evidence/demo.md).

### One-time cleanup for a cluster created before step 8

Traefik moved from the `houmaops` namespace to its own, so that it cannot read the database password.
`kubectl apply` does not delete the old one, which still holds port 30080, and `make k8s-up` stops with:

```text
The Service "traefik" is invalid: spec.ports[0].nodePort: Invalid value: 30080: provided port is already allocated
```

Start the cluster, delete the old Traefik once, then deploy again. The data is not touched:

```bash
minikube start --profile houmaops
kubectl --context houmaops --namespace houmaops delete --ignore-not-found \
  deployment/traefik service/traefik ingress/web \
  serviceaccount/traefik role/traefik rolebinding/traefik
make k8s-up
```

A new cluster does not need this.

## Pipeline

GitHub Actions runs on every pull request and on `main`:

```mermaid
flowchart LR
    checks[lint, test,<br/>line-limit, frontend] --> dast
    trivy[trivy<br/>builds both images] --> dast[dast<br/>kind, smoke test, ZAP]
    dast --> publish[publish<br/>main only]
    scans[semgrep, gitleaks] --> publish
    publish --> deploy[deploy<br/>writes the deploy branch]
    deploy -.-> gate{Argo CD:<br/>error budget left?}
    gate -->|yes| minikube[minikube]
```

| Job | Fails when |
|---|---|
| `lint`, `frontend` | ruff, Biome or the TypeScript types find an error. `lint` also tests `scripts/write-deploy.sh` |
| `test` | a test fails, against a real PostgreSQL |
| `line-limit` | the backend has 150 lines or more |
| `semgrep` | the code has a finding (SAST) |
| `gitleaks` | a secret is in the git history |
| `trivy` | an image has a CRITICAL vulnerability that has a fix |
| `dast` | the app does not work on a temporary kind cluster, or ZAP raises an alert not explained in `security/zap.conf` |

`deploy` is the only job that can write to the repo, and it writes to the `deploy` branch only.

`publish` pushes the images that were scanned and tested, without building them again. It signs where
each one comes from (provenance) and what it contains (SBOM). To check an image, with a recent `gh`
(tested with 2.108) that is logged in:

```bash
gh attestation verify --repo jaz56/HoumaOps \
  oci://ghcr.io/jaz56/houmaops-api:a331acd05ccc1587562d3b5ad079f2d12c3d027a
```

The scans also run on your computer, with the same versions:

```bash
make semgrep
make gitleaks
make images   # builds both images, needed by trivy
make trivy    # the first run downloads a 150 MB database
```

## Evidence

- [Screenshots](docs/evidence/README.md): logs, traces, dashboards, alert, web app, attestation
- [Kubernetes](docs/evidence/kubernetes.md): network policy, rollout without failure, memory
- [GitOps](docs/evidence/gitops.md): the gate accepts, refuses, and lets a hotfix through
- [Postmortem](docs/evidence/postmortem.md): a real outage on purpose, from the failure to the recovery
- [Live demo](docs/evidence/demo.md): what the public tunnel shows, the rate limit, a timed rehearsal
- [Security](docs/evidence/security.md): what the scans found, what was fixed, what is accepted

## Known limits

- The reporter ids can be forged: the quorum limits false reports but does not stop them.
- No reports does not prove that everything works.
- The 99% target is our choice, not a commitment from any provider.

No names, phone numbers, exact addresses or IPs are stored.

## Report and presentation

- [Report](docs/report/main.pdf)
- [Slides](docs/presentation/HoumaOps-slides.pdf)
