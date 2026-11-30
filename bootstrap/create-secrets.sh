#!/usr/bin/env bash
# Creates the secrets the dev environment needs, from environment variables, straight into the cluster.
# Nothing is written to disk or to Git. Run on the server (or with kubectl pointed at it).
#   NEXTSTEP_DB_PASSWORD        password for the dev PostgreSQL (required)
#   NEXTSTEP_RABBITMQ_PASSWORD  password for the dev RabbitMQ (required); user is NEXTSTEP_RABBITMQ_USER, default nextstep
#   REGISTRY_SERVER, REGISTRY_USER, REGISTRY_PASSWORD   only if the image registry is private
# Leaked secrets in older repos are tracked in OPHC-116; do not reuse those values.
set -euo pipefail
NS="${NAMESPACE:-nextstep-dev}"
: "${NEXTSTEP_DB_PASSWORD:?set NEXTSTEP_DB_PASSWORD}"
: "${NEXTSTEP_RABBITMQ_PASSWORD:?set NEXTSTEP_RABBITMQ_PASSWORD}"
kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$NS" create secret generic nextstep-db \
  --from-literal=password="$NEXTSTEP_DB_PASSWORD" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$NS" create secret generic nextstep-rabbitmq \
  --from-literal=user="${NEXTSTEP_RABBITMQ_USER:-nextstep}" \
  --from-literal=password="$NEXTSTEP_RABBITMQ_PASSWORD" --dry-run=client -o yaml | kubectl apply -f -
if [ -n "${REGISTRY_SERVER:-}" ]; then
  kubectl -n "$NS" create secret docker-registry registry-pull \
    --docker-server="$REGISTRY_SERVER" --docker-username="${REGISTRY_USER:?}" \
    --docker-password="${REGISTRY_PASSWORD:?}" --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n "$NS" patch serviceaccount default -p '{"imagePullSecrets":[{"name":"registry-pull"}]}'
fi
echo "secrets ready in namespace $NS"
