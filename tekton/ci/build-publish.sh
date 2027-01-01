#!/bin/sh
set -eu

oc() { command oc -n "$NAMESPACE" "$@"; }

# Restrict interpolated manifest values to a plain Quay organization path.
case "$REGISTRY_PREFIX" in
  quay.io/*) ;;
  *) echo 'Set REGISTRY_PREFIX to quay.io/<organization>' >&2; exit 1 ;;
esac
org=${REGISTRY_PREFIX#quay.io/}
case "$org" in
  ''|*[!a-z0-9_-]*) echo 'Invalid Quay organization' >&2; exit 1 ;;
esac

sha=$(git rev-parse HEAD)
config=
archive=$(mktemp /tmp/livepoll-build.XXXXXX)
cleanup() {
  if [ -n "$config" ]; then
    oc delete buildconfig "$config" --ignore-not-found --cascade=orphan
  fi
  rm -f "$archive"
}
trap cleanup EXIT

for component in server client; do
  repository="$REGISTRY_PREFIX/livepoll-$component"
  # Only upload committed files from this component, excluding CI dependencies.
  git archive --format=tar.gz HEAD:"$component" > "$archive"
  config=$(oc create -o name -f - <<EOF
apiVersion: build.openshift.io/v1
kind: BuildConfig
metadata:
  generateName: livepoll-$component-
spec:
  source:
    type: Binary
    binary: {}
  strategy:
    type: Docker
    dockerStrategy:
      dockerfilePath: Dockerfile
  output:
    to:
      kind: DockerImage
      name: "$repository:$sha"
    pushSecret:
      name: livepoll-registry
EOF
  )
  build=$(oc start-build "${config##*/}" --from-archive="$archive" -o name)
  if ! oc logs -f "$build" --pod-running-timeout=5m; then
    echo "Check build logs: oc logs $build" >&2
  fi

  # Successful builds report the actual registry digest.
  oc wait --for=jsonpath='{.status.phase}'=Complete "$build" --timeout=10m
  digest=$(oc get "$build" -o jsonpath='{.status.output.to.imageDigest}')
  printf '%s\n' "$digest" | grep -Eq '^sha256:[0-9a-f]{64}$'
  printf '%s@%s\n' "$repository" "$digest" > "../$component-image"
  oc delete buildconfig "$config" --cascade=orphan
  config=
done
