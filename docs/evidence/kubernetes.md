# Evidence: Kubernetes (step 7)

Real output from 31 December 2026, on minikube with Calico (`make k8s-up`), Kubernetes v1.37.0.
Shortened where marked `[...]`. The reports sent by the load test were test data, deleted after it.

## Only the api and the schema Job reach postgres

`K` is `kubectl --context houmaops -n houmaops`. The web pod is a real pod outside the api.

**1. With the policy, the web pod is blocked:**

```text
$ K exec deploy/web -- nc -z -v -w 3 postgres 5432
nc: postgres (10.244.59.136:5432): Operation timed out
exit code 1
```

The name is resolved, so DNS works: only the connection is blocked.

**2. At the same moment, the api can connect:**

```text
$ K exec deploy/api -- python -c "import socket; socket.create_connection(('postgres', 5432), 3); print('connected')"
connected
exit code 0
```

**3. Without the policy, the web pod gets through.** So the policy is what blocks it:

```text
$ K delete networkpolicy postgres
$ K exec deploy/web -- nc -z -v -w 3 postgres 5432
postgres (10.244.59.136:5432) open
exit code 0
```

**4. Policy restored, blocked again:**

```text
$ K apply -f k8s/base/network-policy.yaml
$ K exec deploy/web -- nc -z -v -w 3 postgres 5432
nc: postgres (10.244.59.136:5432): Operation timed out
exit code 1
```

The schema Job is also allowed: it completed with the policy in place.

## The site keeps working during an api rollout

7 clients in a loop through the Ingress for about 45 s. After 3 s: `K rollout restart deployment/api`.
Both api pods were replaced in about 22 s.

| Request | Answer | Count |
|---|---|---|
| `GET /` | 200 | 1656 |
| `GET /api/status` | 200 | 2193 |
| `POST /api/reports` | 201 | 1635 |
| **Total** | **0 failures** | **5484** |

Slowest request: 0.30 s. This is one run, on one computer.

## A pod that breaks the rules is refused

Tested on kind, with the same `k8s/base`: a pod with no security settings.

```text
$ kubectl -n houmaops run root --image=houmaops-api:ci
Error from server (Forbidden): pods "root" is forbidden: violates PodSecurity "restricted:latest":
allowPrivilegeEscalation != false [...], unrestricted capabilities [...], runAsNonRoot != true [...]
```

In the running api pod, root is not used, the files are read-only and no capability is left:

```text
uid=10001 gid=10001 groups=10001
touch: cannot touch '/x': Read-only file system
CapEff: 0000000000000000
```

## Memory

Measured with `crictl stats` just after the load test. minikube used 2.27 GiB of its 4 GiB.

| Pod | Measured | Request | Limit |
|---|---|---|---|
| api (each) | 73 MB | 128 Mi | 256 Mi |
| web | 16 MB | 32 Mi | 64 Mi |
| postgres | 70 MB | 128 Mi | 512 Mi |
| traefik | 116 MB | 128 Mi | 256 Mi |
| prometheus | 99 MB | 128 Mi | 512 Mi |
| grafana | 271 MB | 256 Mi | 512 Mi |
| jaeger | 103 MB | 128 Mi | 512 Mi |

Traefik's limit was 128 Mi before this measurement: too close to what it uses.
