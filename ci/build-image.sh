#!/usr/bin/env bash
# Local helper: build one image and push it, tagged with the Git commit. CI normally uses the reusable
# workflow (.github/workflows/build-image.yml), which does the same.
#   ci/build-image.sh <repo-name> <dockerfile> <context-dir>
# Example:  ci/build-image.sh nextstep-database Dockerfile .      (run in the nextstep-database repo)
# REGISTRY defaults to ghcr.io/openphc; needs a prior `docker login ghcr.io`. Prints the tag on the last line.
set -euo pipefail
name="${1:?image name}"; dockerfile="${2:?dockerfile}"; context="${3:?context dir}"
REGISTRY="${REGISTRY:-ghcr.io/openphc}"
tag="${IMAGE_TAG:-$(git rev-parse --short=12 HEAD)}"
image="${REGISTRY}/${name}"
docker build -f "$dockerfile" -t "${image}:${tag}" "$context"
docker push "${image}:${tag}"
echo "$tag"
