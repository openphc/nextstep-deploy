# Starting a new service repo

1. Create `openphc/nextstep-<name>-service`, for example `nextstep-journey-service` (names: see the repo list in the main README).
2. Copy `templates/service.Dockerfile` to `Dockerfile` and `templates/service-ci.yml` to `.github/workflows/ci.yml`; set `image:` in the workflow to the repo name.
3. Add the secret `DEPLOY_REPO_TOKEN` to the repo (or once at organisation level).
4. In this repo: copy `k8s/services/journey` to `k8s/services/<service>`, rename inside, add it under `resources:` and add an `images:` entry in `k8s/dev/kustomization.yaml` (see the comments there).
5. The first push to `main` builds the image, pushes it to `ghcr.io/openphc/nextstep-<name>-service`, and edits the tag here; Argo CD deploys it.
