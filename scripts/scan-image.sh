#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"
SCANNER="ghcr.io/aquasecurity/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36"
OUTPUT="${2:-artifacts/security}"
REPORT_REF="${3:-$IMAGE}"
IMAGE_ID="$(docker image inspect --format '{{.Id}}' "$IMAGE")"
TMP_DIR="$(mktemp -d)"
CID=""
cleanup() {
    if [[ -n "$CID" ]]; then docker rm -f "$CID" >/dev/null || true; fi
    rm -rf -- "$TMP_DIR"
}
trap cleanup EXIT
mkdir -p "$OUTPUT" "$TMP_DIR/info" "$TMP_DIR/static/etc" "$TMP_DIR/static/var/lib/dpkg" "$TMP_DIR/cache"
CID="$(docker create "$IMAGE")"
docker cp "${CID}:/usr/share/build-info/." "$TMP_DIR/info/"
docker cp "${CID}:/usr/local/bin/mtproto-proxy" "$TMP_DIR/mtproto-proxy"
sha256sum "$TMP_DIR/mtproto-proxy" > "$TMP_DIR/info/mtproto-proxy.sha256"
cp "$TMP_DIR/info/static-info/dpkg.status" "$TMP_DIR/static/var/lib/dpkg/status"
cp "$TMP_DIR/info/static-info/os-release" "$TMP_DIR/static/etc/os-release"
cp "$TMP_DIR/info/static-info/debian_version" "$TMP_DIR/static/etc/debian_version"
docker image save --output "$TMP_DIR/image.tar" "$IMAGE"

trivy() {
    docker run --rm --user "$(id -u):$(id -g)" \
        --mount "type=bind,source=${TMP_DIR},target=/scan" \
        "$SCANNER" --cache-dir /scan/cache "$@"
}
# The image and the synthetic package-only rootfs are distinct scan scopes.
# The latter describes archive owners, not packages installed in the runtime.
docker run --rm "$SCANNER" --version
trivy image --input /scan/image.tar --scanners vuln --list-all-pkgs \
    --format json --exit-code 0 > "$OUTPUT/runtime.trivy.json"
trivy rootfs --skip-db-update --scanners vuln --list-all-pkgs \
    --format json --exit-code 0 /scan/static > "$OUTPUT/static.trivy.json"
python3 scripts/security-report.py "$OUTPUT" "$TMP_DIR/info" "$REPORT_REF" "$IMAGE_ID"
(
    cd "$OUTPUT"
    sha256sum runtime-packages.lock static-packages.lock > package-locks.sha256
    sha256sum -c package-locks.sha256
)
echo "PASS: Runtime and linked-package security scans completed"
