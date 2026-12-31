# Evidence: GitOps and the error-budget gate (step 9)

Real output from 31 December 2026, on minikube, with Argo CD v3.6.7. Times are UTC. The image tags are
shortened to 7 characters.

**How it was tested.** The `deploy` branch does not exist on GitHub before the first merge. So for these
tests only, Argo CD read a temporary Git server inside the cluster. The commits were made by the real
`scripts/write-deploy.sh`, then the tag was replaced by one of our images that already exist on GHCR. The
path from GitHub to minikube came later: see [the first real deployment](#the-first-real-deployment-from-github-to-minikube).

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

## The first real deployment, from GitHub to minikube

The merge of step 9, commit `1d9c2fd`, on 31 December 2026. No temporary Git server here.

| UTC | What happened | Source |
|---|---|---|
| 14:00:19 | the merge starts CI on `main` | GitHub Actions |
| 14:03:49 | all checks passed, both images are published, CI writes the `deploy` branch | commit `bcc439e` |
| about 14:20, and again about 14:50 | Argo CD cannot read GitHub | `make k8s-status`, below |
| 14:57:18 | last DNS error found | log of `argocd-repo-server` |
| 14:58:40 | Argo CD starts the deployment | history of the Application |
| 14:59:05 | deployed: Synced, Healthy, running `1d9c2fd` | history of the Application |

### The problem: the cluster could not resolve github.com

```text
Sync:    Unknown
Health:  Healthy
Problem: Failed to load target state: failed to generate manifest for source 1 of 1: rpc error: code = Unknown desc = failed to list refs: Get "https://github.com/jaz56/HoumaOps.git/info/refs?service=git-upload-pack": dial tcp: lookup github.com on 10.96.0.10:53: server misbehaving
Running: ghcr.io/jaz56/houmaops-api:07a82b8
```

- `10.96.0.10` is CoreDNS, the DNS server of the cluster. It passes the names it does not know to Docker.
- `git fetch` worked from Ubuntu, so only the cluster was affected. `minikube start` also said that it could
  not reach registry.k8s.io "from inside the minikube container".
- Restarting WSL, Docker Desktop and the cluster did not fix it.
- **Fix:** public DNS servers (`1.1.1.1` and `8.8.8.8`) in the settings of Docker Desktop, then a restart of
  CoreDNS.
- **Cause: not proven.** The wifi network had changed earlier that day, which is a possible cause.

During the whole problem, the app stayed Healthy on the old version `07a82b8`: when Argo CD cannot read Git, it
changes nothing.

The refresh was forced by hand after the fix. The next deployment needed no help: see below.

## The first fully automatic deployment, refused then accepted

The merge of step 10, commit `dab049a`, on 31 December 2026. The budget was still burnt by the
[outage made on purpose](postmortem.md) and its repeated tests. After the merge, nobody touched Argo CD.

| UTC | What happened | Source |
|---|---|---|
| 17:17:22 | the pull request is merged | GitHub |
| 17:20:47 | all checks passed, CI writes the `deploy` branch, `hotfix: false` | commit `090f6a2` |
| 17:21:25 | Argo CD sees the commit and starts the deployment by itself | history of the Application |
| 17:21:37 | the gate refuses, and again at 17:23:49, 17:26:01, 17:28:13 and 17:30:25 | log of the controller |
| 17:32:29 | fifth retry: the gate accepts | log of the gate Job |
| **17:32:51** | **deployed**: Synced, running `dab049a` | history of the Application |
| 17:33:34 | Healthy | status of the Application |

### The refusal

Copied as text from the screen of `make k8s-status` at 17:31:31 UTC (18:31:31 in Tunis). There is no screenshot of it.
The lines are shortened:

```text
Sync: OutOfSync / Health: Healthy / Retrying attempt #5 at 2026-12-31T17:32:25Z
Running: houmaops-api and houmaops-web 1d9c2fd
Prometheus ratio: 0.24772727272727274
FAIL more than 1% of errors in the last hour: not deployed
```

The old version stayed Healthy. The history of Prometheus gives exactly the same ratio at 17:30:20, during the fifth
refusal.

### The success

![Argo CD is Synced on the new version and the gate passed](gate-passed.png)

`gate-passed.png`: the same command after the deployment. Both images are now `dab049a`. Health is `Progressing`
because the new pods were still starting.

The empty `result` means "not above 1%". Prometheus's history gives a ratio of 0 at 17:32:29: the last errors had
just left the one-hour window. No traffic was needed.

### Why we call it automatic

- Argo CD recorded `initiatedBy: automated: true` for this deployment, and 5 retries.
- `automated: true` is not enough: the first deployment has it too, after a refresh forced by hand. So the log of
  the controller was read from 17:15. It contains only refreshes started by Argo CD itself, on its timer or after a
  change in the cluster, and none requested by a person.
- The merge itself is a human decision, on purpose.

### The new version

![Six houses and the HoumaOps cabinet, in Tunisian Arabic](seven-tanks.png)

`seven-tanks.png`: the page after this deployment, in Tunisian Arabic. On the left, the seventh tank is HoumaOps
itself: 100% of its budget for the last hour, updates allowed. **The outages of the six neighbourhoods are fictional
demo data**, as the banner says.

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
