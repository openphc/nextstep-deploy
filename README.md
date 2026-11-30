# nextstep-deploy

Kubernetes configuration for Next Step and the interim CI/CD for OPHC-176: a merged change in any service
repo reaches the dev environment on the existing server with no manual step, until the GCP projects are
ready (OPHC-34). Moving to GKE changes the target, not the manifests: see `MOVE_TO_GKE.md`.

Decided 30 Nov 2026: one repo per service; repos public; Kubernetes (Argo CD) for deployment; Kubernetes
Secrets for secrets; GitHub Actions only builds images and edits the tag here.

## How a change reaches dev

```
service repo: push to main -> tests -> build image -> push ghcr.io/openphc/<repo>:<commit>
              -> edit the tag in k8s/dev/kustomization.yaml in THIS repo -> Argo CD syncs the cluster
```

## What is here

| Path | What it is |
| --- | --- |
| `.github/workflows/build-image.yml` | Reusable workflow every repo calls: build and push the image, then point dev at it |
| `k8s/dev/` | Dev environment: PostgreSQL, RabbitMQ, the database-migration job, the queue-topology job, common config, image tags |
| `k8s/base/service/` | The Deployment and Service every Java service reuses (non-root, probes, resource limits) |
| `k8s/services/journey/` | The pattern for one service: copy it for the next |
| `argocd/application-dev.yaml` | Keeps `k8s/dev` and the cluster equal; automatic sync, prune, self-heal |
| `bootstrap/install-k3s-argocd.sh` | One-time setup on the server (Docker only so far): k3s, Argo CD, the dev Application |
| `bootstrap/create-secrets.sh` | Creates Kubernetes Secrets from environment variables; nothing goes to Git |
| `ci/bump-tag.sh`, `ci/build-image.sh` | The tag edit the workflow calls, and a local build helper |
| `templates/` | Dockerfile and CI file to copy into a new service repo, and the steps |
| `MOVE_TO_GKE.md` | What changes when GCP is ready |

## Order of events on a sync

1. PostgreSQL and RabbitMQ (wave 0).
2. The migration job and the RabbitMQ topology job (wave 1): apply new SQL files, declare the exchange and queues.
3. The services (wave 2, the default).

## Secrets

* Kubernetes Secrets only, created with `bootstrap/create-secrets.sh` from environment variables. The repo is public: never commit a value. Values leaked in older repos are tracked in OPHC-116.
* In GitHub: the secret `DEPLOY_REPO_TOKEN` (a fine-grained token with write access to this repo's contents only), set once at organisation level or per repo. Pull requests from forks run only the tests, never the image job, so the token is not exposed.
* On GKE the same Secret names are filled from Secret Manager (External Secrets operator).

## First-time setup

```bash
# 1. on the server, with sudo
deploy-repo/bootstrap/install-k3s-argocd.sh
NEXTSTEP_DB_PASSWORD='choose-one' NEXTSTEP_RABBITMQ_PASSWORD='choose-another' deploy-repo/bootstrap/create-secrets.sh
# 2. in GitHub: add DEPLOY_REPO_TOKEN; then run the "build-database-image" workflow once
```

Step 2 matters: the dev manifests name the image `ghcr.io/openphc/nextstep-database:latest`, but CI pushes only
commit-hash tags, so the first sync fails with an image-pull error until the workflow has run once and edited
the tag. Also check that the ghcr.io packages are public (or run `create-secrets.sh` with `REGISTRY_SERVER=ghcr.io`,
`REGISTRY_USER` and a `read:packages` token so the cluster can pull private ones).

## Rules

* Add a service: see `templates/README.md`.
* Released SQL files (in `nextstep-database`) are never edited; a change goes in a new numbered file.

## What has been tested, and what has not

Tested on a laptop (30 Nov 2026):

* `kubectl kustomize k8s/dev` renders; with a service enabled it renders the Deployment, Service and image correctly.
* `ci/bump-tag.sh` edits one image entry by repo name, works again on a second call, and refuses an unknown repo.
* The database image (built from `nextstep-database`) applies the three SQL files once, skips them on a second run, and stops with exit 1 if an applied file changed.
* The RabbitMQ topology script sends the expected requests and repeats cleanly: checked only against a stub server, not a real broker.
* The workflow and template YAML files parse.

Not tested, because it needs GitHub or the server:

* Any GitHub Actions run (the reusable workflow, the token, cross-repo commit, ghcr.io push).
* k3s and Argo CD installation, a sync, the jobs inside a cluster, RabbitMQ itself.
* The base image tags in `templates/service.Dockerfile` (`maven:3.9-eclipse-temurin-25`, `eclipse-temurin:25-jre`): not pulled here.
* The Flutter build (Flutter is not installed here).

## Open

* RabbitMQ version: `rabbitmq:3.13-management-alpine` is a placeholder; use the version UHIS runs. Prod hosting and node count (three for quorum queues).
* Server: sudo access, free disk (10 Gi for PostgreSQL, 2 Gi for RabbitMQ), and whether k3s may use ports 80, 443 and 6443.
* No service code exists yet, so dev starts with PostgreSQL, RabbitMQ and the migrations only.

## Licence

Apache License 2.0: see `LICENSE`.
