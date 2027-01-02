#!/bin/sh
set -eu

oc() { command oc -n "$NAMESPACE" "$@"; }

registry=image-registry.openshift-image-registry.svc:5000

sha=$(cat ../commit-sha)
printf '%s\n' "$sha" | grep -Eq '^[0-9a-f]{40}$'
config=
cleanup() {
  if [ -n "$config" ]; then
    oc delete "$config" --ignore-not-found --cascade=orphan
  fi
}
trap cleanup EXIT

for component in server client; do
  repository="$registry/$NAMESPACE/livepoll-$component"
  archive="../$component.tar.gz"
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
      kind: ImageStreamTag
      name: "livepoll-$component:$sha"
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
  oc delete "$config" --cascade=orphan
  config=
done
