#!/usr/bin/env bash
# Validate the whole repo without a cluster:
#   1. every kustomization renders (this actually pulls the real Helm charts and
#      checks your values against each chart's schema), and
#   2. the rendered manifests pass schema validation against Kubernetes core types
#      AND the CRDs we use (cert-manager, Gateway API, Argo, Cilium, ...).
#
# Requires: kustomize (or kubectl), helm. Optional but recommended: kubeconform.
#   brew install kubeconform        # macOS
#
# Usage:  ./scripts/validate.sh
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# All our Helm charts are public. Use a throwaway Docker config so an anonymous
# OCI pull works even when the machine's ~/.docker/config.json points at a
# credential helper that isn't installed (common on Podman / Apple Container).
DOCKER_CONFIG="$(mktemp -d)"; printf '{}' >"$DOCKER_CONFIG/config.json"
export DOCKER_CONFIG
trap 'rm -rf "$DOCKER_CONFIG"' EXIT

# kustomize build with Helm inflation. Prefer standalone kustomize; fall back to kubectl.
if command -v kustomize >/dev/null 2>&1; then
  build() { kustomize build --enable-helm "$1"; }
else
  build() { kubectl kustomize --enable-helm "$1"; }
fi

have_kubeconform=true
command -v kubeconform >/dev/null 2>&1 || have_kubeconform=false

# Pull CRD schemas for the custom resources we ship, on top of the built-in ones.
CRD_CATALOG='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

fail=0
# Every directory that is a kustomize root.
while IFS= read -r ks; do
  dir="$(dirname "$ks")"
  printf '▶ %s\n' "$dir"
  if ! out="$(build "$dir" 2>&1)"; then
    printf '  ✗ render failed:\n%s\n' "$out" | sed 's/^/    /'
    fail=1
    continue
  fi
  if $have_kubeconform; then
    # Swap the <YOUR_DOMAIN> placeholder for a valid example domain so Gateway
    # API hostname schemas (which reject '<', '>', uppercase) validate. Users
    # replace the placeholder for real per docs/SETUP.md.
    if ! echo "$out" | sed 's/<YOUR_DOMAIN>/example.com/g' | kubeconform \
        -strict -summary -ignore-missing-schemas \
        -schema-location default \
        -schema-location "$CRD_CATALOG" >/tmp/kcf.out 2>&1; then
      printf '  ✗ schema validation failed:\n'; sed 's/^/    /' /tmp/kcf.out
      fail=1
    else
      printf '  ✓ render + schema OK\n'
    fi
  else
    printf '  ✓ render OK (install kubeconform for schema checks)\n'
  fi
done < <(find bootstrap kubernetes -name kustomization.yaml | sort)

# Pulled chart caches are throwaway.
find . -type d -name charts -prune -exec rm -rf {} + 2>/dev/null || true

if [ "$fail" -ne 0 ]; then
  echo "VALIDATION FAILED"; exit 1
fi
$have_kubeconform || echo "(note: kubeconform not found — schemas were not checked)"
echo "VALIDATION PASSED"
