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
