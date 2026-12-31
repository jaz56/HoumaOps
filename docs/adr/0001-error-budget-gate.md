# ADR 0001: an error-budget gate before each deployment

Status: accepted, 31 December 2026.

## Context

HoumaOps gives an error budget to each service of each neighbourhood. It must accept the same rule for itself:
our SLO is 99% of API requests without a server error (5xx).

Since step 9, a merge to `main` is deployed by itself: CI writes the new image tag to the `deploy`
branch, and Argo CD applies that branch to minikube. Most outages come from a change. So when our
budget is already burnt, one more change is the last thing we need, except the one that repairs it.

## Decision

**Before each deployment, a Job asks Prometheus for our own error ratio over the last hour.**
It is a PreSync hook of Argo CD (`k8s/overlays/local/gate.yaml`). If it fails, Argo CD changes nothing
and the current version keeps running.

| Situation | Result | Why |
|---|---|---|
| At most 1% of errors | deployed | the budget is respected |
| More than 1% | refused | the budget is burnt |
| No data | deployed | the first install has no history |
| Prometheus does not answer | refused | we cannot know, so we do not guess |
| PR title starts with `[hotfix]` | deployed, not checked | a repair must go through |

- **A refused version waits.** Argo CD asks again every 2 minutes, with the newest commit. The version is
  deployed by itself once the ratio is back under 1%.
- **Prometheus is outside this Argo CD application.** The judge must not be installed, changed or deleted
  by the deployment it judges.
- **Self-heal is off.** In Argo CD, a self-heal sync does not run the hooks: it would go around the gate.

## How to deploy a hotfix

1. Open a PR whose title **starts with** `[hotfix]`, for example `[hotfix] Fix the database timeout`.
2. Wait for the checks: they are all still required. Only the gate is skipped.
3. Merge with the "Create a merge commit" button. GitHub then copies the PR title into the commit.

CI writes `HOTFIX=true` in the gate of that version only. The next normal merge sets it back to `false`.
Merge nothing else until it is deployed: CI deploys only the newest commit of `main`, with its own title.
The override is visible in the PR and stays in the history of `deploy` ("hotfix: true").

The title is untrusted text: anybody can open a PR. The script receives it in an environment variable,
only compares its start, and never runs, prints or copies it. Only a person who can merge can use it.

## Consequences

Good:
- We apply to ourselves the rule we apply to the city, and nobody has to remember it.
- A refusal is safe: it happens before the first change.

To accept:
- With little traffic, 1% is reached quickly: 2 errors out of 100 requests block for up to an hour.
- A hotfix is the newest `main`, so it also deploys the versions that were waiting before it.
- The gate looks at the past. It does not tell whether the new version is good.
- If the API is completely down, it counts no request: no data, so the gate passes.
- Prometheus keeps its history in the pod. If the pod is replaced, the history is lost and the gate passes.
- A change made by hand in the cluster is not corrected before the next deployment, because self-heal
  is off.
- Prometheus becomes necessary to deploy. If it is broken, repair it with `make k8s-up`, or use a hotfix.

## Alternatives

- **Check in GitHub Actions:** GitHub would have to reach Prometheus, which is on a private computer.
- **Argo Rollouts:** it can also stop a bad version while it is being deployed, but it is one more
  controller to run and to explain.
