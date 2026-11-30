#!/usr/bin/env bash
# Point the dev environment at a new image: edits newTag (and the registry) in deploy/k8s/dev.
#   ci/bump-tag.sh <repo-name> <tag>       e.g. ci/bump-tag.sh nextstep-journey-service 3f9c1a2b7d4e
# CI then commits the change; Argo CD sees the commit and deploys. Use sed because kustomize edit is
# not always installed on the CI runner.
set -euo pipefail
name="${1:?repo name}"; tag="${2:?tag}"; REGISTRY="${REGISTRY:-ghcr.io/openphc}"
file="$(cd "$(dirname "$0")/.." && pwd)/k8s/dev/kustomization.yaml"
python3 - "$file" "$name" "$tag" "$REGISTRY" <<'PY'
import re, sys
path, name, tag, registry = sys.argv[1:]
text = open(path).read()
# Find the image entry whose newName ends with /<repo name>.
pattern = re.compile(r"(newName:\s*)\S+/" + re.escape(name) + r"(\s*(?:#.*)?\n\s*newTag:\s*)\S+")
new, n = pattern.subn(lambda m: f"{m.group(1)}{registry}/{name}{m.group(2)}{tag}", text)
if n != 1:
    sys.exit(f"expected one image entry for {name} in {path}, found {n}")
open(path, "w").write(new)
print(f"{name} -> {registry}/{name}:{tag}")
PY
