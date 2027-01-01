# Evidence

Screenshots of real local runs (`make up`), taken on 26 December 2026.

**Fictional data:** `grafana-tunis.png` and `alert.png` use the demo incidents loaded by
`make seed`. These outages never happened.

## One request, from log to trace

![Response header and log line](log.png)

`log.png`: a `GET /status` request. The `X-Trace-Id` response header and the JSON log line carry the
same trace id, `3b10cd4e86f418baef76a31b497e91de`.

![Trace in Jaeger](trace.png)

`trace.png`: the same trace id in Jaeger. The request took 3.8 ms, including 1.3 ms for the SQL
`SELECT`. The short `houmaops` span is the pool checking its database connection.

## Dashboards

![Service dashboard](grafana-service.png)

`grafana-service.png`: HoumaOps measured by its own rules, with test traffic sent by a `curl` loop.
The dashed line is the 1% error limit of our SLO. The browser tabs were cropped out.

![Tunis dashboard](grafana-tunis.png)

`grafana-tunis.png`: the error budget left for each houma and service. **Fictional demo data.**

## Alert

![Firing alert in Prometheus](alert.png)

`alert.png`: `HoumaBudgetLow` is firing because charguia water has no error budget left.
The alert really fired, but on **fictional demo data**.

## Web app (step 6)

Taken on 31 December 2026 from the containers of `compose.yaml`, in a separate Compose project,
with an automated Chromium. **Fictional data:** the past outages come from `backend/seed.sql`. The
open incident in Le Bardo was opened by three test reports. None of these outages happened.

![Six houses on a wide screen](web-wide.png)

`web-wide.png`: 1280x720, no scrolling. Each tank shows the service with the smallest budget left.
Le Bardo has an open power incident.

![Ariana open on a wide screen](web-detail.png)

`web-detail.png`: the detail of Ariana. Its house has the same background as the panel, and both
report buttons name the service and the houma.

![The same page in Arabic](web-arabic.png)

`web-arabic.png`: Tunisian Arabic, right to left, with the detail of Le Bardo open.

![A report and its trace id](web-report.png)

`web-report.png`: phone size, after a report. The trace id shown was found in Jaeger.

![A report made without network](web-offline.png)

`web-offline.png`: page reloaded without network. It shows the last known state with its age, and
the report waits on the phone.

## Kubernetes (step 7)

See [kubernetes.md](kubernetes.md): the network policy proof, the rollout without failure, and the
memory measurements.

## Deployment refused by the gate (step 11)

![The gate refuses a new version](gate-refused.png)

`gate-refused.png`: `make k8s-status` on 31 December 2026, at 19:10 UTC. The gate refuses a new version because 41.7% of
the requests of the last hour failed. The old version stays Healthy. `houmaops-web:step11` is the local image used to
prepare the demo. This is not the deployment described in [gitops.md](gitops.md), which came earlier.

## Security (step 8)

See [security.md](security.md): what each scan found, what was fixed and what is accepted. One finding is
kept with its reports [before](security/trivy-web-before.txt) and [after](security/trivy-web-after.txt).

![Verification of the published api image](attestation.png)

`attestation.png`: `gh attestation verify` on the api image published by the merge of step 8, commit
`a331acd`, on 31 December 2026. The provenance is valid: this image was built by `ci.yml` of this
repository, on `main`. The lines above are the installation of a newer `gh`.
