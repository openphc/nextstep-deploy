#!/usr/bin/env bash
# One-time setup on the existing server (Docker only so far): single-node Kubernetes (k3s), Argo CD,
# and the Argo CD Application that keeps the dev environment equal to Git.
# Run on the server as a user with sudo. REPO_URL defaults to the nextstep-deploy repository.
# Versions are pinned; bump them on purpose. Nothing here contains a secret.
set -euo pipefail
REPO_URL="${REPO_URL:-https://github.com/openphc/nextstep-deploy.git}"
K3S_VERSION="${K3S_VERSION:-v1.31.4+k3s1}"
ARGOCD_VERSION="${ARGOCD_VERSION:-v2.13.3}"
HERE="$(cd "$(dirname "$0")" && pwd)"

echo "1/4 k3s $K3S_VERSION"
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" sh -s - --write-kubeconfig-mode 644
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl wait --for=condition=Ready node --all --timeout=180s

echo "2/4 Argo CD $ARGOCD_VERSION"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s

echo "3/4 Application for dev"
sed "s#https://github.com/openphc/nextstep-deploy.git#${REPO_URL}#" "$HERE/../argocd/application-dev.yaml" | kubectl apply -f -

echo "4/4 done. Next:"
echo "  - create the secrets:   bootstrap/create-secrets.sh   (reads values from the environment)"
echo "  - Argo CD admin password: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
echo "  - if the repo is private, add it in Argo CD (Settings > Repositories) with a read-only deploy key"
