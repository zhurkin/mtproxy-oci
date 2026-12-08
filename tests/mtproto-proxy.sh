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

echo "===== RUNTIME ELF DEPENDENCIES ====="

DEPENDENCIES="$(docker run \
    "${SECURITY_ARGS[@]}" \
    --entrypoint /lib64/ld-linux-x86-64.so.2 \
    "$IMAGE" \
    --list /usr/local/bin/mtproto-proxy)"

printf '%s\n' "$DEPENDENCIES"

if grep -q "not found" <<< "$DEPENDENCIES"; then
    die "Missing runtime dependencies"
fi

echo "PASS: Runtime ELF dependencies"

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
