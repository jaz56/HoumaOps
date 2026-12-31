# Evidence: security (step 8)

Real scans from 31 December 2026. "Before" is my computer, except ZAP. "Now" is the first CI run of the
pull request, [run 52947855408](https://github.com/jaz56/HoumaOps/actions/runs/52947855408). Both use the same `make` targets.
For ZAP, "Before" is that first run and "Now" is the run of the fix, [run 52951031159](https://github.com/jaz56/HoumaOps/actions/runs/52951031159).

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
| Trivy, web image | 4 CRITICAL, 18 HIGH | 0 | fixed |
| Trivy, api image | 0 CRITICAL, 55 HIGH | 0 CRITICAL, 54 HIGH | 1 fixed, 54 accepted |
| ZAP | 1 warning, 113 rules passed | 0 warnings, 114 rules passed | fixed |

## Fixed

### X-Content-Type-Options missing on the API (ZAP, rule 10021)

Before: [ZAP report](security/zap-before.md), from the [red run](https://github.com/jaz56/HoumaOps/actions/runs/52947855408), where only `dast` failed.

Without this header, a browser may guess the type of an answer instead of trusting `Content-Type`. The
risk is low here: the API answers JSON, and nginx already added the header for visitors. But the API must
not depend on what is in front of it.

- `backend/Dockerfile`: uvicorn sends the header itself (`--header`). It is on every answer, errors
  included, and the Python code does not change.
- `frontend/nginx.conf`: `proxy_hide_header` removes the one from the API, because nginx adds its own.
  Without this line, the browser would receive it twice.

Tested with the command of the new Dockerfile, a real PostgreSQL and the new `nginx.conf`. The 503 is with
the database stopped. The table gives how many times the header is in the answer:

| Answer | API directly | Through nginx |
|---|---|---|
| 200 `/status` | 1 | 1 |
| 422 `/incidents?houma=paris` | 1 | 1 |
| 404 `/nothing` | 1 | 1 |
| 503 `/status` | 1 | 1 |

ZAP also reported "A Client Error response code was returned" (100000), for information only. These are
the 404 and 422 answers to its invalid requests: what the API must do.

After: [ZAP report](security/zap-after.md), from the [green run](https://github.com/jaz56/HoumaOps/actions/runs/52951031159). Rule 10021 passes, and all 8 checks
are green.

### nginx: 4 CRITICAL (before and after)

Reports: [before](security/trivy-web-before.txt) (CRITICAL and HIGH only) and
[after](security/trivy-web-after.txt), from the CI run.

| | Before | After |
|---|---|---|
| Image | `nginxinc/nginx-unprivileged:1.30.6` | `nginx/nginx-unprivileged:1.30.9` |
| CRITICAL | 4 | 0 |
| HIGH | 18 | 0 |
| MEDIUM | 27 | 0 |
| LOW | 13 | 0 |

The cause was not only an old version. The project moved from `nginxinc/` to `nginx/` on Docker Hub, and
the old name stops at 1.30.6. Looking for a newer tag under the old name found nothing.
The new image alone removed the 4 CRITICAL and left 9 HIGH, in busybox: see the next finding.

The four flaws are in the mail proxy, HTTP/2 and HTTP/3, which our `nginx.conf` does not use. We updated
anyway: an update is safer than an argument.

### busybox: 9 HIGH in the web image

Three flaws, each counted in three packages. Alpine has the fixes, but the nginx image does not include
them yet. The Dockerfile now runs `apk upgrade`. nginx itself is pinned inside the image, so this does
not change its version. In the CI run, Trivy finds nothing left in the web image.

The cost: two builds of the same commit on different days can contain different Alpine packages. The
SBOM records what each published image really contains.

### setuptools: 1 HIGH, 1 MEDIUM and 1 LOW in the api image

An old setuptools is bundled inside pip. The running app does not need pip, so the final image no longer
has it. In the CI run, the API works and no vulnerability with a fix is left.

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

### Gitleaks: 1 false positive in the README

Found later, on the pull request of step 12: `README.md` line 195, rule `generic-api-key`. The rule looks
for a word like `api` followed by a long random-looking value. Here it matched the image name and its tag,
`houmaops-api:<commit SHA>`, in the `gh attestation verify` example.

It is not a secret: the value is the SHA of the merge commit of step 8, `a331acd`, public on GitHub. So
there is nothing to revoke.

- **Only this finding is ignored**, by its fingerprint (commit, file, rule and line) in `.gitleaksignore`.
- **The rule stays active**, for the README too: the same match in another commit or on another line has
  another fingerprint, so it fails again.

With this line, `make gitleaks` finds 0 secrets in the whole history. Without it: 1.

## Limits of these scans

- Semgrep does not scan `backend/tests`: its default settings skip test folders.
- Semgrep's rules and Trivy's database change over time: a PR can turn red without any change in the code.
- ZAP scans the API directly, not through nginx. So a header added by nginx does not hide that the API
  does not send it.
- Most of ZAP's requests were refused: 98% of the answers were 4xx, because ZAP invents values and the API
  accepts only known houmas and services. So ZAP tested the input checks much more than the code behind them.
  The tests and the smoke test cover that code.
- Trivy scans our two images only, not Traefik, PostgreSQL or the monitoring images.

## Published images

On `main`, `publish` pushes the images that Trivy and ZAP checked, without building them again. It signs
two attestations: the provenance (which commit and workflow made the image) and the SBOM (what it
contains). The first run was the merge of step 8, commit `a331acd`,
[run 52954036277](https://github.com/jaz56/HoumaOps/actions/runs/52954036277). Both attestations were then
verified for both images ([screenshot](attestation.png) for the provenance of the api):

```text
gh attestation verify oci://ghcr.io/jaz56/houmaops-api:<commit SHA> --repo jaz56/HoumaOps
gh attestation verify oci://ghcr.io/jaz56/houmaops-api:<commit SHA> --repo jaz56/HoumaOps \
  --predicate-type https://spdx.dev/Document/v2.3
```
