# Live demo: what is public, the rate limit, a timed rehearsal

Real output from 31 December 2026, on minikube, with the web image of this branch and a real Cloudflare quick tunnel.
**The reports were sent by automated browsers and the outage was made on purpose.** The past incidents are fictional
demo data. Nobody has tested it on a real phone yet in these results.

## What the tunnel shows

Requests on the public address (`https://….trycloudflare.com`), closed since then:

| Path | Answer |
|---|---|
| `/`, `/index.js`, `/self`, `/api/status`, `/api/incidents?houma=ariana` | 200 |
| `POST /api/reports` with an invalid report | 422, from the API: nothing stored |
| `/api/docs`, `/api/redoc`, `/api/openapi.json`, `/api/health`, `/api/metrics` | 404 |
| `/docs`, `/openapi.json`, `/metrics` | 404 |
| Grafana: `/grafana`, `/d/houmaops-tunis` | 404 |
| Prometheus: `/graph`, `/api/v1/query` | 404 |
| Jaeger: `/search`, `/api/traces` | 404 |
| Traefik and cloudflared: `/dashboard/`, `/ping`, `/ready`, `/quicktunnel` | 404 |
| Tricks: `/api/status/../docs`, `/api/%64ocs`, `/api//docs`, `/api/status/%2e%2e/metrics`, `//api/metrics` | 404 |
| `/self?query=up` | our fixed query, not `up` |

Before this step, `/api/docs`, `/api/openapi.json` and `/api/health` answered 200. On that older version,
`scripts/demo.sh` refuses to open the tunnel:

```text
FAIL /api/docs must be private: expected 404, got 200
FAIL this version of the app must not be public: the tunnel stays closed
```

## The rate limit, through the tunnel

20 requests per second for everybody together, after a first burst of 100. Invalid reports, so nothing was stored.

| Sent at the same time | Reached the API (422) | Refused by nginx (429) |
|---|---|---|
| 40, a class | 40 | 0 |
| 80, a class that taps twice | 80 | 0 |
| 300, a flood | 120 | 180 |

`http_requests_total` had no 5xx after this test, and no 429: nginx answers before the API. So the limit
does not spend our error budget.

## The tunnel always closes

| Interruption | Result |
|---|---|
| Ctrl+C while the tunnel starts | closed, no container left |
| Ctrl+C twice while it is public | closed in 0.6 s, no container left |
| Terminal closed | closed in 0.8 s, no container left |
| No network for cloudflared | says so and gives the instructions without internet |

The old address then answers 530, an error page of Cloudflare. A `kill -9` cannot be caught: the script prints
the command to run by hand.

## The data

| Case | Rows |
|---|---|
| Another answer than `reset` | unchanged |
| The backup fails, or is cut | no reset, unchanged |
| `reset` | 1 report and 7 incidents before, 0 and 7 (fictional) after |
| Backup loaded again | identical to the first dump, row for row |

## Timed rehearsal

Three separate browsers on `localhost:8081` (Chromium twice, Firefox), and a phone-size browser through the tunnel.

| UTC | What happened |
|---|---|
| 18:21:11 | `scripts/demo.sh` starts, with a reset |
| 18:21:51 | the public address is ready and checked |
| 18:21:57 | three reports: water in Charguia |
| 18:22:01 | the tank leaks on the phone |
| 18:22:02 | Prometheus has the incident |
| 18:22:09 | `scripts/chaos.sh` starts |
| 18:22:42 | first 503 |
| 18:23:01 | our tank is empty for the script. Seen on the page at 18:23:06 |
| 18:23:06 | the phone reports a power cut in Ariana: the report waits on the phone |
| 18:23:07 | `scripts/gate.sh` starts, and has refused by 18:23:13 |
| 18:24:38 | the app has recovered |
| 18:24:57 | the waiting report has left by itself |

![Charguia leaks](demo-leak.png)

![Our own tank is empty, deployments blocked](demo-blocked.png)

The gate during the outage. The two images were the same before and after:

```text
Prometheus: {"status":"success","data":{"resultType":"vector","result":[{"metric":{},"value":[1798741389.254,"0.21460553379512237"]}]}}
FAIL more than 1% of errors in the last hour: not deployed
```

Run again after `chaos.sh` had ended, it refused too, with 51% of errors.

The three local browsers contacted only `localhost:8081`: the page needs nothing from the internet. The internet
connection of the computer was not cut during this test.
