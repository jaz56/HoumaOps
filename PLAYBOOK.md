# HoumaOps playbook

One step = one Claude Code conversation. For every step:

1. Run `/clear`, then switch to plan mode (Shift+Tab).
2. Paste the prompt. Read the plan and correct it before accepting.
3. Do the "Check" yourself.
4. Read the PR diff, then merge it yourself.

Steps 1 to 8 cover everything the assignment asks for. Steps 9 to 11 are the
extras. Step 12 is the report and presentation, so keep time for it.

---

## Step 0: Setup (you, by hand)

- Install Docker, kubectl, minikube, the GitHub CLI (`gh`) and Claude Code.
- Create a **public** GitHub repo named `houmaops` and clone it.
- Put `CLAUDE.md` and this file at the root, then commit and push.
- Log in: `gh auth login`, then `gh auth refresh -s project`.
- Add a classmate as collaborator, and agree to review each other's PRs.

---

## Step 1: Issues and board (GitHub workflow, 10%)

```text
Read CLAUDE.md and PLAYBOOK.md. Using gh, create:
- labels: backend, frontend, ci, docker, k8s, observability, security, docs, bonus
- one issue per step from 2 to 12, each with a short goal and a checklist of
  acceptance criteria
- a GitHub Project board (Todo / In progress / Review / Done) with all issues
- a pull request template: what, why, how to test, screenshots, "Closes #"
Then give me the exact settings to protect main: pull request required, no
required approval count (I work alone). We will add required checks in step 3.
Show me the issue list before creating anything.
```

**Check:** the board shows every issue.

---

## Step 2: Backend (10%)

```text
Work on the backend issue, on a new branch. Follow the domain rules and API in
CLAUDE.md exactly.
1. Write the pytest tests first, against a real PostgreSQL: quorum not reached,
   quorum reached, same reporter counted once, closing an incident, budget
   calculation, unknown houma gives 422, report older than 24 h gives 422,
   database down gives 503.
2. Then write the backend, under 150 lines in total.
3. Add schema.sql, and seed.sql with fictional incidents.
Leave metrics and tracing for step 5, but keep about 40 lines free for them.
Show me the line count, then open the PR.
```

**Check:** open `/docs`, send three "down" reports with different UUIDs, and see
the incident in `/incidents`.
**Ask your classmate to review this PR.** It is the easiest one to discuss.

---

## Step 3: First CI (CI/CD, 15%)

```text
Create .github/workflows/ci.yml, running on pull requests and on main:
- lint with ruff, run tests with a PostgreSQL service container
- fail if backend/app/*.py is 150 lines or more in total
- minimal permissions, dependency cache, actions pinned to commit SHAs
Open the PR. Then list the check names I must mark as required on main.
```

**Check:** break a test on purpose, see the PR turn red, then fix it.
Keep the red run: it proves the pipeline works.

---

## Step 4: Docker (10%)

```text
Containerize the backend: multi-stage Dockerfile, slim base, non-root user,
healthcheck, .dockerignore. Create compose.yaml with api and postgres (volume,
healthchecks, api waits for a healthy database). Add a Makefile: up, down, test,
seed, logs. In CI, on main only, push the image to GHCR tagged with the commit
SHA. Show me the image size before and after the multi-stage build.
```

**Check:** `make up` works from a fresh clone. After the first push, make the
GHCR package public in its settings.

---

## Step 5: Observability (15%)

```text
Add observability while staying under 150 lines:
- the metrics listed in CLAUDE.md
- JSON logs: time, level, method, route, status, duration_ms, trace_id
- tracing through opentelemetry-instrument (FastAPI and psycopg), sent to Jaeger
- the trace id returned in an X-Trace-Id response header
Add Prometheus, Grafana and Jaeger to compose. Provision Grafana from files:
1. "Service": request rate, error rate, p95 latency, our own SLO
2. "Tunis": budget per houma and service, open incidents
Add Prometheus alert rules: houma incident open, houma budget under 25%, our own
error ratio above 1%.
Finish by following one request through metric, log and trace.
```

**Check:** copy a `trace_id` from a log line and find it in Jaeger. Screenshot
the log, trace and dashboard into `docs/evidence/`.

---

## Step 6: Frontend (extra)

```text
Build the frontend, one mobile-first page. The central idea: every houma is a
rooftop water tank, and the water level is its remaining error budget. An open
incident makes the tank leak. An empty tank means the SLO is broken for this
30-day window. Draw the tanks as SVG. No generic dashboard cards, no purple
gradients. Respect prefers-reduced-motion and give each tank a text equivalent.
- Tap a tank: three services, MTTR, last incidents, and two large buttons:
  "It's out" and "It's back".
- After a report, show its trace id.
- French and Tunisian Arabic with correct RTL. Put all strings in one file so I
  can correct the Arabic myself.
- Offline first: a power cut often kills the wifi too. Make it a PWA. Queue
  reports locally with their real event time and send them on reconnection.
- If the API fails, keep showing the last known state with its age.
nginx serves the app and proxies /api. Add the image to compose and CI.
Propose two visual directions in words and wait for my choice before coding.
```

**Check:** cut the network in the browser dev tools, report an outage,
reconnect, and see it arrive. Correct the Arabic text yourself.

---

## Step 7: Kubernetes (10%)

```text
Write Kustomize manifests:
- api with 2 replicas, frontend, postgres StatefulSet with a PVC
- requests and limits, liveness and readiness probes, non-root, read-only root
  filesystem, all capabilities dropped
- ConfigMap, a Secret template, Ingress, a PodDisruptionBudget for the api
- NetworkPolicy: only the api and its database jobs can reach postgres
- k8s/monitoring: light Prometheus, Grafana and Jaeger, no operator
- overlays/local for minikube with Calico, overlays/ci for kind
Add make k8s-up and make k8s-down. Check that a pod outside the api really
cannot reach postgres, and show me the proof.
```

**Check:** during `kubectl rollout restart` of the api, the site keeps working.

---

## Step 8: Security and full pipeline (10% + CI/CD)

```text
Extend the pipeline:
- every PR: Semgrep (SAST), Gitleaks, Trivy on both images (fail on fixable
  CRITICAL)
- every PR, after tests: create a kind cluster, deploy overlays/ci, run a smoke
  test, then an OWASP ZAP API scan (DAST) from /openapi.json
- upload all reports as artifacts
- on main: push images to GHCR with an SBOM and a build provenance attestation
Then go through the real findings with me: fix, or justify in
docs/evidence/security.md. Do not silence a rule without a written reason.
```

**Check:** keep one finding with its "before" and "after" reports. That is your
strongest security slide.

---

## Step 9: GitOps with an error-budget gate (extra)

```text
Install Argo CD on minikube. On main, after all checks pass, CI writes the new
image SHA to a separate `deploy` branch, and Argo CD syncs from that branch.
main stays protected.
Then add the gate: an Argo CD PreSync hook Job asks Prometheus for our own error
ratio over the last hour. Above 1%, the Job fails and the new version is NOT
deployed. No data counts as a pass, for the first install. Add a documented
hotfix override, because a fix must be deployable while the budget is burnt.
Prometheus must live outside this Argo application.
Write docs/adr/0001-error-budget-gate.md: context, decision, consequences.
```

**Check:** merge a small text change and watch it reach minikube by itself.

---

## Step 10: HoumaOps monitors itself (extra)

```text
Add a seventh tank called "HoumaOps", showing our own error budget over the last
hour. nginx exposes a single read-only path, /self, mapped to one fixed
Prometheus query. Users must not be able to send their own query. Prometheus
itself is never exposed.
Write:
- load/k6.js: realistic traffic, with thresholds equal to our SLO
- scripts/chaos.sh: start traffic, scale postgres to 0, wait, restore it
Run it and record a real timeline: failure, detection, alert, recovery.
Write a blameless postmortem from those measured times.
```

**Check:** the HoumaOps tank drains during the outage, and the next deployment is
refused by the gate.

---

## Step 11: Live demo (extra)

```text
Write scripts/demo.sh for a 4-minute live demo on minikube: reset the data, wait
until everything is healthy, open a Cloudflare quick tunnel to the frontend and
print its URL as a QR code in the terminal. Add rate limiting on /api/reports in
nginx, loose enough for a whole class on one shared IP. Write docs/demo.md: what
I click, what I say, and a fallback for each step if the network fails.
```

**Check:** test it on your phone, on mobile data. Record a video as a backup.

Cloud bonus: deploy the same Kustomize base with a cloud overlay. Do it only if
everything above works, and check the price first.

---

## Step 12: README, report, presentation (20%)

```text
Write README.md: pitch, screenshot, architecture diagram (Mermaid), quick start
with compose, Kubernetes setup, API examples with curl, pipeline, links to
evidence. Test every command from a fresh clone.
Then interview me, one question at a time, about my choices, problems and lessons
learned. Use my answers for docs/report.md, 1 to 2 pages: architecture, tools,
observability, security, Kubernetes, limits, lessons learned. Do not invent any
difficulty or result I did not mention.
```

Then prepare for the Q&A:

```text
Act as my DevOps professor. Ask me 15 questions about this repo, one at a time,
from easy to hard, quoting real lines from my files. Do not give the answer until
I try. At the end, list what I must revise.
```

---

## The 4-minute demo

1. "In my neighbourhood, nobody measures outages. I treat it like production."
   Show the tanks.
2. The class scans the QR code. Three people report a water cut in Charguia. The
   incident opens, the tank leaks, Grafana reacts.
3. Open the trace of one of those reports.
4. Run `chaos.sh`. The HoumaOps tank drains.
5. Merge a small change. The gate refuses to deploy it. "My pipeline applies to
   me the rule I apply to the city."

## Known limits: say them before you are asked

- UUIDs can be forged, so the quorum limits false reports but does not stop them.
- No reports does not prove that everything works.
- The 99% target is my choice, not an official commitment from any provider.

## If time runs short

Cut in this order: cloud, step 11, Arabic, step 10, step 9. Never cut steps 1 to
5, 7, 8 or 12: they carry the grade.
