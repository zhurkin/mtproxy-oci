#!/usr/bin/env bash

set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"

OUTPUT="artifacts/release"

TMP_DIR="$(mktemp -d)"

trap 'rm -rf -- "$TMP_DIR"' EXIT

mkdir -p "$OUTPUT"

echo "===== RELEASE VERSION ====="

VERSION="$(date -u +%Y.%m.%d)-${GITHUB_RUN_NUMBER}"

if [[ "$GITHUB_EVENT_NAME" == "schedule" ]]; then
    VERSION="${VERSION}a"
fi

if [[ "$GITHUB_RUN_ATTEMPT" -gt 1 ]]; then
    VERSION="${VERSION}-r${GITHUB_RUN_ATTEMPT}"
fi

printf '%s\n' "$VERSION" > "$OUTPUT/version"

echo "Version: $VERSION"

echo "===== IMAGE IDENTITY ====="

docker image inspect \
    --format '{{.Id}}' \
    "$IMAGE" > "$OUTPUT/image.id"

cat "$OUTPUT/image.id"

echo "===== EXPORT VERIFIED IMAGE ====="

docker image save "$IMAGE" |
    gzip -n > "$OUTPUT/image.tar.gz"

echo "===== PREPARE CORRESPONDING SOURCE ====="

SOURCE_REPOSITORY="$(jq -er \
    '.applications.mtproxy.repository' \
    versions.json)"

SOURCE_COMMIT="$(jq -er \
    '.applications.mtproxy.commit' \
    versions.json)"

test "$SOURCE_COMMIT" = "$(cat \
    artifacts/build-info/mtproto-proxy.commit)"

git clone --no-checkout \
    "$SOURCE_REPOSITORY" \
    "$TMP_DIR/MTProxy"

git -C "$TMP_DIR/MTProxy" \
    checkout --detach "$SOURCE_COMMIT"

test "$(git -C "$TMP_DIR/MTProxy" rev-parse HEAD)" \
    = "$SOURCE_COMMIT"

mkdir -p "$TMP_DIR/source"

git -C "$TMP_DIR/MTProxy" archive \
    --format=tar \
    --prefix=MTProxy/ \
    "$SOURCE_COMMIT" |
    tar -xf - -C "$TMP_DIR/source"

echo "===== BUILD DEFINITIONS ====="

mkdir -p "$TMP_DIR/source/mtproxy-oci"

git archive HEAD |
    tar -xf - -C "$TMP_DIR/source/mtproxy-oci"

cp versions.json \
    "$TMP_DIR/source/mtproxy-oci/versions.json"

cp mtproxy/Dockerfile \
    "$TMP_DIR/source/mtproxy-oci/mtproxy/Dockerfile"

cp -a artifacts/build-info \
    "$TMP_DIR/source/build-info"

tar -czf "$OUTPUT/source.tar.gz" \
    -C "$TMP_DIR/source" .

echo "===== RELEASE METADATA ====="

jq -n \
    --arg version "$VERSION" \
    --arg upstream_repository "$SOURCE_REPOSITORY" \
    --arg upstream_commit "$SOURCE_COMMIT" \
    --arg build_revision "$GITHUB_SHA" \
    --arg image_id "$(cat "$OUTPUT/image.id")" \
    --arg fingerprint "$(cat artifacts/build.fingerprint)" \
    --arg platform "$(jq -er '.platform' versions.json)" \
    '{
        schema_version: 1,
        version: $version,
        upstream_repository: $upstream_repository,
        upstream_commit: $upstream_commit,
        build_revision: $build_revision,
        image_id: $image_id,
        build_fingerprint: $fingerprint,
        platform: $platform
    }' > "$OUTPUT/release.json"

echo "===== RELEASE CHECKSUMS ====="

(
    cd "$OUTPUT"

    sha256sum \
        image.tar.gz \
        source.tar.gz \
        image.id \
        version \
        release.json \
        > SHA256SUMS

    sha256sum -c SHA256SUMS
)

echo "===== RELEASE ARTIFACTS ====="

ls -lh "$OUTPUT"

cat "$OUTPUT/release.json"

echo "PASS: Release prepared"
