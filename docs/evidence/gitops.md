# Evidence: GitOps and the error-budget gate (step 9)

Real output from 31 December 2026, on minikube, with Argo CD v3.6.7. Times are UTC. The image tags are
shortened to 7 characters.

**How it was tested.** The `deploy` branch does not exist on GitHub before the first merge. So for these
tests only, Argo CD read a temporary Git server inside the cluster. The commits were made by the real
`scripts/write-deploy.sh`, then the tag was replaced by one of our images that already exist on GHCR. The
path from GitHub to minikube is not covered here.

## The gate, in both directions

| Test | Our error ratio | Gate | Result |
|---|---|---|---|
| Healthy service, deploy `a331acd` | no error in 8322 requests | PASS | deployed |
| Burnt budget, deploy `07a82b8` | 9.9% | FAIL | `a331acd` kept running, the app answered 200 |
| Same version, title starts with `[hotfix]` | 7.6% | PASS, not checked | deployed |
| Normal change, budget still burnt | 7.6% | FAIL | waited |
| Same change, after healthy traffic | under 1% | PASS | deployed by itself |
| Prometheus stopped | unknown | FAIL | not deployed |
| Prometheus just started, empty | no data | PASS | the gate Job was run alone |

### 1. The budget is burnt by a real outage

PostgreSQL scaled to 0 for about 45 seconds, with GET requests on `/api/status` through the Ingress.
All 800 of them got a 503:

```text
{503: 800}
ratio 0.11126393434144888
```

### 2. A normal change is refused

```text
OutOfSync|Healthy|Running|one or more synchronization tasks completed unsuccessfully. Retrying attempt #1 at 2026-12-31T13:25:51Z.
ghcr.io/jaz56/houmaops-api:a331acd ready 2
ghcr.io/jaz56/houmaops-web:a331acd ready 1

$ kubectl logs job/gate
Prometheus: {"status":"success","data":{"resultType":"vector","result":[{"metric":{},"value":[1798723424.103,"0.09869655632272469"]}]}}
FAIL more than 1% of errors in the last hour: not deployed
```

### 3. The hotfix goes through

Its title was hostile on purpose: `[hotfix] "; touch /tmp/pwned9; $(touch /tmp/pwned9)`. No such file was
created. It was pushed just after the refusal and deployed at 13:26:16, after the 2-minute retry:

```text
PASS hotfix: the error budget was not checked
Synced|Healthy|Succeeded|successfully synced (all tasks run)
ghcr.io/jaz56/houmaops-api:07a82b8 ready 2
```

### 4. A refused change is deployed when the budget recovers

Refused at 13:26:47. Healthy requests then brought the ratio down, and nobody touched Argo CD:

```text
13:26:42  ratio 0.0758773316471704
13:27:39  ratio 0.02706765238528454
13:29:04  ratio 0.014629830645352688
13:30:28  ratio 0.009566381252811814
13:31:30  Succeeded, after 2 retries
```

Without that traffic, the errors leave the one-hour window by themselves after an hour.

## The database is protected

The Secret, the volume, the StatefulSet and both namespaces were compared before and after each test: same
unique ids, same 7 incidents and 1 report.

| Test | Argo CD | Data |
|---|---|---|
| A commit removes the StatefulSet and the namespaces | `ignored (no prune)` for the three | unchanged |
| A commit contains a Secret | `resource :Secret is not permitted in project houmaops` | unchanged |
| The Application itself is deleted | the app keeps running and answers 200 | unchanged |

## The script that writes the `deploy` branch

`scripts/test-write-deploy.sh` also runs in CI (job `lint`). It works on a temporary copy of the repo:

```text
ok   next normal change: the gate is on again
ok   [hotfix] in the middle: no override
ok   hostile title: not executed
ok   hostile title: not in the log
ok   old run: deploy does not move
ok   main never written by the script
[...]
```

## Memory

| | minikube, of its 4 GiB |
|---|---|
| Before Argo CD | 1.97 GiB |
| With Argo CD, during the tests | 2.71 GiB |
| After about 67 000 test requests | 3.20 GiB |

The three pods of Argo CD use about 133 MB: controller 78, repo-server 49, redis 6. Most of the last
increase is not Argo CD: Jaeger keeps the traces of the test requests in memory (402 MB of its 512 MB
limit), and Linux keeps files in its cache.
