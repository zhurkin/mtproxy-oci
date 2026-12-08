#!/usr/bin/env bash

set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"

die() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

SECURITY_ARGS=(
    --rm
    --network none
    --read-only
    --cap-drop=ALL
    --security-opt=no-new-privileges:true
)

echo "===== IMAGE PLATFORM ====="

PLATFORM="$(docker image inspect \
    --format '{{.Os}}/{{.Architecture}}' "$IMAGE")"

test "$PLATFORM" = "linux/amd64" ||
    die "Unexpected platform: $PLATFORM"

echo "PASS: $PLATFORM"

echo "===== IMAGE USER ====="

IMAGE_USER="$(docker image inspect \
    --format '{{.Config.User}}' "$IMAGE")"

test "$IMAGE_USER" = "65532:65532" ||
    die "Unexpected user: $IMAGE_USER"

echo "PASS: $IMAGE_USER"

echo "===== STATIC ELF ====="

TMP_DIR="$(mktemp -d)"
CID=""
cleanup() {
    if [[ -n "$CID" ]]; then docker rm -f "$CID" >/dev/null || true; fi
    rm -rf -- "$TMP_DIR"
}
trap cleanup EXIT
CID="$(docker create "$IMAGE")"
docker cp "${CID}:/usr/local/bin/mtproto-proxy" "$TMP_DIR/mtproto-proxy"
readelf -l "$TMP_DIR/mtproto-proxy" > "$TMP_DIR/program-headers"
readelf -d "$TMP_DIR/mtproto-proxy" > "$TMP_DIR/dynamic"
cat "$TMP_DIR/program-headers" "$TMP_DIR/dynamic"
if grep -q INTERP "$TMP_DIR/program-headers"; then die "PT_INTERP present"; fi
if grep -q NEEDED "$TMP_DIR/dynamic"; then die "DT_NEEDED present"; fi
sha256sum "$TMP_DIR/mtproto-proxy"
stat --format='%s bytes' "$TMP_DIR/mtproto-proxy"
echo "PASS: Static ELF"

echo "===== CLI SMOKE TEST ====="

EXIT_CODE=0

HELP_OUTPUT="$(docker run \
    "${SECURITY_ARGS[@]}" \
    "$IMAGE" --help 2>&1)" || EXIT_CODE=$?

printf '%s\n' "$HELP_OUTPUT"

test "$EXIT_CODE" -eq 2 ||
    die "Unexpected help exit code: $EXIT_CODE"

grep -qi 'mtproxy' <<< "$HELP_OUTPUT" ||
    die "MTProxy identification not found"

grep -q -- '--aes-pwd' <<< "$HELP_OUTPUT" ||
    die "Expected CLI option not found"

echo "PASS: CLI smoke test"

echo "===== SMOKE TEST RESULT ====="
echo "PASS"
