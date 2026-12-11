# e2e-service

A tiny chalked Go service that gives every env's Playwright E2E run the same
data: a repo, builds, marks, an image, packages, a known CVE, a certificate
and a running service. Design: `playwright/E2E-ORG.md` in
`crashappsec/platform`. Modelled on harbour's `checkout-service`.

It serves `GET /healthz` on `PORT` (default `8080`). Nothing else.

## What it carries, on purpose

- **A known CVE.** `golang.org/x/net` is pinned at `v0.16.0`, below the fix in
  `v0.17.0`, and linked in through `h2c`, so it lands in the SBOM. OSV lists
  **CVE-2023-44487** (HTTP/2 rapid reset, GHSA-qppj-fm5r-hxr3, high EPSS)
  against it, plus CVE-2023-39325 (GO-2023-2102) and others. Don't upgrade it.
- **A certificate.** `certs/e2e-service.pem` is a self-signed cert (no key),
  copied to `/etc/e2e-service/` in the image so chalk reports it under
  `_CERTIFICATES`. It expires in 2036.
- **Commits from one author with a public email**, for the contributors spec.

## Build: one image per env

A chalk mark is bound to the env it was inserted for, so `build.yml` builds
one image per env. Each matrix leg connects chalk to that env, builds and
pushes `032424782345.dkr.ecr.us-east-1.amazonaws.com/e2e/e2e-service:<env>-sha-<commit>`,
then pins that tag in `deploy/values-<env>.yaml` and pushes to `main`.

| env     | chalk API                                 | values                     |
| ------- | ----------------------------------------- | -------------------------- |
| test    | `https://chalk.test.crashoverride.run`    | `deploy/values-test.yaml`    |
| staging | `https://chalk.staging.crashoverride.run` | `deploy/values-staging.yaml` |
| amber-ridge | `https://chalk.amber-ridge.crashoverride.run` | `deploy/values-amber-ridge.yaml` |

To add an env, add a matrix entry, a
`deploy/values-<env>.yaml`, and its ArgoCD app.

Runs on push to `main` (not for `deploy/**`, so pins don't rebuild), nightly,
and by hand.

## Deploy

`deploy/chart` is a copy of harbour's `harbour-service` chart (Deployment and
Service, no ingress). ArgoCD runs one app per env, `e2e-service-<env>` in
namespace `e2e`, with `repoPath: deploy/chart` and `../values-<env>.yaml`.
The pod only has to run and send chalk heartbeats to its env. The chart
refuses to render until the first build pins a tag.

## Still needed outside this repo

The workflow fails at AWS or chalk until these exist:

1. ECR repo `e2e/e2e-service` in `032424782345` (us-east-1), with mutable tags.
2. OIDC role `arn:aws:iam::032424782345:role/GithubOIDCE2eService`, trusting
   main of this repo (the org's tokens carry the ID-based subject
   `repo:crashappsec-e2e@367770169/e2e-service@1492470523:ref:refs/heads/main`),
   allowed to push to `e2e/e2e-service` and pull `golden/*`.
3. ArgoCD apps `e2e-service-<env>` in `crash-argo-apps` (`values.demo.yaml`)
   and a repo credential for `crashappsec-e2e/e2e-service`.
4. Per env: its GitHub App installed on `crashappsec-e2e`, a `default` chalk
   profile, and a CI sign-in allow-list that admits the org.

Items 1 and 2 are crashappsec/terraform#1598 (`demo/`).

## Develop

```sh
go test -race ./...
go run .
```

Base images come from the golden ECR repos, so log in before `docker build`:

```sh
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 032424782345.dkr.ecr.us-east-1.amazonaws.com
```
