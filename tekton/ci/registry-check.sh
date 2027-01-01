#!/bin/sh
set -eu

# Fetch pinned Linux AMD64 release tools and verify their release checksums.
install_tool() {
  base=$1 artifact=$2 checksums=$3
  curl -fsSL "$base/$artifact" -o "$tool_dir/$artifact"
  curl -fsSL "$base/$checksums" -o "$tool_dir/$checksums"
  (cd "$tool_dir"
    awk -v name="$artifact" '$2 == name || $2 == "*" name { print }' "$checksums" > expected
    test -s expected
    sha256sum -c expected >&2
  )
}

[ "$(uname -m)" = x86_64 ] || { echo 'Scanner step requires Linux AMD64' >&2; exit 1; }
tool_dir=$(mktemp -d /tmp/livepoll-tools.XXXXXX)
trap 'rm -rf "$tool_dir"' EXIT
export PATH="$tool_dir:$PATH"

case "$1" in
  scan)
    install_tool https://github.com/aquasecurity/trivy/releases/download/v0.69.3 \
      trivy_0.69.3_Linux-64bit.tar.gz trivy_0.69.3_checksums.txt
    install_tool https://github.com/anchore/grype/releases/download/v0.109.1 \
      grype_0.109.1_linux_amd64.tar.gz grype_0.109.1_checksums.txt
    tar -xzf "$tool_dir/trivy_0.69.3_Linux-64bit.tar.gz" -C "$tool_dir" trivy
    tar -xzf "$tool_dir/grype_0.109.1_linux_amd64.tar.gz" -C "$tool_dir" grype
    failed=0
    for component in server client; do
      image=$(cat "../$component-image")
      trivy image --image-src remote --scanners vuln --severity HIGH,CRITICAL \
        --exit-code 1 --cache-dir "$tool_dir/trivy-cache" "$image" || failed=1
      GRYPE_DB_CACHE_DIR="$tool_dir/grype-cache" grype "registry:$image" --fail-on high || failed=1
    done
    exit "$failed"
    ;;
  sign)
    install_tool https://github.com/sigstore/cosign/releases/download/v2.6.1 \
      cosign-linux-amd64 cosign_checksums.txt
    mv "$tool_dir/cosign-linux-amd64" "$tool_dir/cosign"
    chmod +x "$tool_dir/cosign"
    for component in server client; do
      image=$(cat "../$component-image")
      # Use the team's key and registry-hosted signatures without a public log.
      cosign sign --yes --tlog-upload=false --key /signing/cosign.key "$image"
      cosign verify --insecure-ignore-tlog=true --key /signing/cosign.pub "$image"
      printf 'Signed and verified %s\n' "$image"
    done
    ;;
  *) exit 2 ;;
esac
