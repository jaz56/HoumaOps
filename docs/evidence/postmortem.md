# Postmortem: the database stops for two minutes

Real output from 31 December 2026, on minikube. Times are UTC. **The outage was made on purpose** with
`make chaos` (`scripts/chaos.sh`), to check that HoumaOps sees its own failures. Only GET requests were sent. The
outages of the neighbourhoods on the screenshots are fictional demo data.

## Summary

PostgreSQL was scaled to 0 under the traffic of 20 simulated visitors. For 1 min 56 s, every request for data got
a 503. The alert fired 1 min 35 s after the first error. The database was then restored, and the app recovered
19 seconds later without a restart. No data was lost.

## Timeline

| UTC | Since the failure | What happened |
|---|---|---|
| 16:23:06 | | traffic starts, no error |
| 16:23:36 | | postgres scaled to 0 |
| **16:23:39** | 0 | **failure**: first 503 |
| 16:23:59 | 20 s | more than 1% of errors in the last hour: our tank is empty |
| 16:24:10 | 31 s | the gate, run alone, refuses a deployment (18% of errors) |
| **16:24:15** | 36 s | **detection**: the alert is pending |
| **16:25:14** | 1 min 35 s | **alert**: firing |
| 16:25:16 | 1 min 37 s | postgres scaled back to 1 |
| **16:25:35** | 1 min 56 s | **recovery**: first of 10 good answers in a row |
| 16:30:44 | 7 min 5 s | the alert ends |

The script checks about once per second. The page refreshes every 5 seconds: it showed the empty tank at 16:24:03.

| Before | During |
|---|---|
| ![Our tank is full](self-before.png) | ![Our tank is empty, deployments blocked](self-during.png) |

During the outage, the six houses keep the last known values and the page says how old they are. Our own tank still
works: it does not need the database.

## Impact

k6 counted the whole run, including the time before and after the outage:

```text
✗ 'rate<=0.01' rate=68.27%
{ slo:api }..................: 68.27% 665 out of 974
```

The same traffic without an outage (`make load`, one minute before) respects the SLO:

```text
✓ 'rate<=0.01' rate=0.00%
{ slo:api }..................: 0.00%  0 out of 480
```

The rows and the volume of the database were compared before and after: same 7 incidents, same report, same volume.

## The gate

A copy of the gate Job was run by hand during the outage. No deployment was attempted here.

```text
Prometheus: {"status":"success","data":{"resultType":"vector","result":[{"metric":{},"value":[1798734247.669,"0.18175780158370744"]}]}}
FAIL more than 1% of errors in the last hour: not deployed
```

## What went well

- `/health` does not check the database, so Kubernetes kept both API pods. They reconnected by themselves.
- The 503 were counted in our own SLO, because the metrics do not need the database.
- The gate already refused before the alert fired.

## What we learned

- **The alert is slow compared with the outage.** It waits one minute on purpose, to ignore a short problem, and
  Prometheus reads the API and the rules every 15 seconds. A shorter outage could end without an alert.
- **The alert is visible only in Prometheus.** Nobody receives a message: there is no Alertmanager.
- **Every failed request takes about 2 seconds**, the time the API waits for a connection. `/metrics` too: its
  reading went from about 0.03 s to 2 s. This is still far from the 10-second limit of Prometheus.
- **The budget is burnt for much longer than the outage.** The errors stay in the one-hour window, so the gate can
  refuse for up to an hour after the recovery. A repair must use a `[hotfix]` title.

## Actions

| Action | Status |
|---|---|
| Show our own budget to everybody, on the page | done in step 10 |
| Always restore the database after the test, even after Ctrl+C | done, see below |
| Send the alert to a person (Alertmanager) | proposed: one more tool to run |
| Run a second PostgreSQL replica | not planned: too heavy for one student computer |

## Interrupting the test

| Interruption | postgres back at 1 and ready |
|---|---|
| Ctrl+C twice during the outage | 4 seconds after the first Ctrl+C |
| Ctrl+C once during the outage | 3 seconds |
| Ctrl+C while k6 starts | never stopped |
| Terminal closed during the outage | 4 seconds |

In each case no k6 container was left, and the data was unchanged. The first test used `make chaos`. The other three
used a copy of the script with a shorter wait at the start and without the checks on the alert. A `kill -9` cannot be
caught: the script prints the repair command when it starts.

## Memory

| | Jaeger, limit 512 MB | minikube, of its 4 GiB |
|---|---|---|
| Before `make load` | 29 MB | 1.91 GiB |
| After `make load` | 35 MB | 1.97 GiB |
| End of the outage | 39 MB | 2.13 GiB |

In step 9, Jaeger had reached 402 MB after about 67 000 requests. It keeps its traces in memory, so the restart of the
cluster had emptied it. This test sends about 1000 API requests, so it can be repeated safely.
