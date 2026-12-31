# Evidence: security (step 8)

Real scans from 31 December 2026, run on my computer with the same `make` targets as CI.
A result that does not exist yet is marked **pending**.

## What is scanned

| Check | Tool | Looks at | Fails on |
|---|---|---|---|
| `semgrep` | Semgrep 1.190.0, rules `p/default` | our code (SAST) | any finding |
| `gitleaks` | Gitleaks 8.30.1 | every commit of the history | any secret |
| `trivy` | Trivy 0.77.0 | both images, built from the PR | a CRITICAL that has a fix |
| `dast` | OWASP ZAP 2.17.1 | the running API, from `/openapi.json` | any alert not explained in `security/zap.conf` |

ZAP attacks only a temporary kind cluster. Its target is a name that exists only inside kind's Docker
network. The reports of each run are in the artifacts of the CI run.

## Results

| Tool | Before | Now | Decision |
|---|---|---|---|
| Gitleaks | 0 secrets | 0 | nothing to do |
| Semgrep | 1 | 0 | fixed |
| Trivy, web image | 4 CRITICAL, 18 HIGH | 0 CRITICAL, 9 HIGH | fixed. The 9 HIGH: fix written, **result pending** |
| Trivy, api image | 0 CRITICAL, 55 HIGH | 0 CRITICAL, 54 HIGH | 1 fixed, 54 accepted |
| ZAP | **pending** | **pending** | the scanner could not be downloaded on my network, so the first scan runs in CI |

## Fixed

### nginx: 4 CRITICAL (before and after)

Reports, CRITICAL and HIGH only: [before](security/trivy-web-before.txt),
[after](security/trivy-web-after.txt).

| | Before | After |
|---|---|---|
| Image | `nginxinc/nginx-unprivileged:1.30.6` | `nginx/nginx-unprivileged:1.30.9` |
| CRITICAL | 4 | **0** |
| HIGH | 18 | 9 |
| MEDIUM | 27 | 7 |
| LOW | 13 | 3 |

The cause was not only an old version. The project moved from `nginxinc/` to `nginx/` on Docker Hub, and
the old name stops at 1.30.6. Looking for a newer tag under the old name found nothing.

The four flaws are in the mail proxy, HTTP/2 and HTTP/3, which our `nginx.conf` does not use. We updated
anyway: an update is safer than an argument.

### busybox: 9 HIGH in the web image

Three flaws, each counted in three packages. Alpine has the fixes, but the nginx image does not include
them yet. The Dockerfile now runs `apk upgrade`. nginx itself is pinned inside the image, so this does
not change its version. **Pending:** the image could not be rebuilt on my network, so the Trivy report of
the CI run is the proof.

The cost: two builds of the same commit on different days can contain different Alpine packages. The
SBOM records what each published image really contains.

### setuptools: 1 HIGH, 1 MEDIUM and 1 LOW in the api image

An old setuptools is bundled inside pip. The running app does not need pip, so the final image no longer
has it. Tested by removing pip from a copy of the image: the API works, and no vulnerability with a fix
is left. **Pending:** the build of the new Dockerfile itself, in CI.

### Test stage running as root

Semgrep rule `missing-user`, in `backend/Dockerfile`. This stage is never published, but the fix is one
line. The 40 tests pass as user 10001.

### Traefik could read the database password

Known since step 7, not found by a scanner. Traefik does not start without the right to read the Secrets
of the namespace it watches, because it looks for TLS certificates. It has no option to turn this off.

It now runs in its own namespace, `traefik`, which contains no Secret. An `ExternalName` Service there
points to the web Service of `houmaops`. Tested on kind, asking Kubernetes with Traefik's account:

```text
get secrets in houmaops: no
list secrets in houmaops: no
watch secrets in houmaops: no
```

The site still works through the Ingress. During a restart of the api and the web app under traffic:
15,455 requests, 0 failures, slowest 0.14 s. This is one run, on one computer.

What remains: Traefik would be able to read a Secret added later to its own namespace, such as a TLS
certificate. It would need that one.

## Accepted

### 54 HIGH in the api image, without a fix

They are 17 different flaws in Debian packages of the Python image: util-linux, sqlite, glibc, ncurses,
systemd, acl, dpkg and perl. One flaw is counted once per package.

- **No fix exists yet** in Debian, so there is nothing to install.
- **The container limits the damage:** non-root user, no capabilities, no privilege escalation, and a
  read-only filesystem. See [kubernetes.md](kubernetes.md).
- **Trivy checks again on every PR**, with a new database. It fails by itself if one becomes CRITICAL and
  has a fix. A HIGH that gets a fix does not fail: it is only visible in the report.

## Limits of these scans

- Semgrep does not scan `backend/tests`: its default settings skip test folders.
- Semgrep could not read one line of `backend/Dockerfile`. The line now has quotes. **Pending:** the
  result in CI.
- Semgrep's rules and Trivy's database change over time: a PR can turn red without any change in the code.
- ZAP scans the API directly, not through nginx. So a header added by nginx does not hide that the API
  does not send it.
- Trivy scans our two images only, not Traefik, PostgreSQL or the monitoring images.

## Published images

On `main`, `publish` pushes the images that Trivy and ZAP checked, without building them again. It signs
two attestations: the provenance (which commit and workflow made the image) and the SBOM (what it
contains). **Pending:** this job runs for the first time after the merge. To verify it:

```text
gh attestation verify oci://ghcr.io/jaz56/houmaops-api:<commit SHA> --repo jaz56/HoumaOps
gh attestation verify oci://ghcr.io/jaz56/houmaops-api:<commit SHA> --repo jaz56/HoumaOps \
  --predicate-type https://spdx.dev/Document/v2.3
```
