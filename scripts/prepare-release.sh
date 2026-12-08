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

echo "===== EXTRACT VERIFIED BINARY ====="
CID="$(docker create "$IMAGE")"
trap 'docker rm -f "$CID" >/dev/null || true; rm -rf -- "$TMP_DIR"' EXIT
docker cp "${CID}:/usr/local/bin/mtproto-proxy" "$OUTPUT/mtproto-proxy-linux-amd64"
chmod 0755 "$OUTPUT/mtproto-proxy-linux-amd64"

cp artifacts/security/sbom.cdx.json artifacts/security/cve.json "$OUTPUT/"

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
cp artifacts/build.fingerprint artifacts/build-inputs.sha256 \
    "$TMP_DIR/source/build-info/"
cp artifacts/security/runtime-packages.lock artifacts/security/static-packages.lock \
    "$TMP_DIR/source/build-info/"

# Keep exact Debian source packages for the linked archives and runtime inventory.
cp artifacts/security/debian-sources.tsv "$TMP_DIR/source/debian-sources.tsv"
mkdir -p "$TMP_DIR/source/debian"
docker run --rm --user 0:0 --env "SOURCE_OWNER=$(id -u):$(id -g)" \
    --mount "type=bind,source=$(realpath scripts/collect-sources.sh),target=/collect-sources.sh,readonly" \
    --mount "type=bind,source=$TMP_DIR/source,target=/sources" \
    "${IMAGE%:*}:build-env" \
    /bin/sh /collect-sources.sh /sources/debian-sources.tsv /sources/debian

tar -czf "$OUTPUT/mtproxy-source.tar.gz" -C "$TMP_DIR/source" .

echo "===== RELEASE METADATA ====="

jq -n \
    --arg version "$VERSION" \
    --arg upstream_repository "$SOURCE_REPOSITORY" \
    --arg upstream_commit "$SOURCE_COMMIT" \
    --arg build_revision "$GITHUB_SHA" \
    --arg image_id "$(cat "$OUTPUT/image.id")" \
    --arg binary_sha256 "$(sha256sum "$OUTPUT/mtproto-proxy-linux-amd64" | awk '{print $1}')" \
    --arg fingerprint "$(cat artifacts/build.fingerprint)" \
    --arg platform "$(jq -er '.platform' versions.json)" \
    '{
        schema_version: 1,
        version: $version,
        upstream_repository: $upstream_repository,
        upstream_commit: $upstream_commit,
        build_revision: $build_revision,
        image_id: $image_id,
        binary_sha256: $binary_sha256,
        linkage: "static",
        build_fingerprint: $fingerprint,
        platform: $platform
    }' > "$OUTPUT/release.json"

echo "===== RELEASE CHECKSUMS ====="

(
    cd "$OUTPUT"

    sha256sum \
        image.tar.gz \
        mtproxy-source.tar.gz \
        mtproto-proxy-linux-amd64 \
        sbom.cdx.json \
        cve.json \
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
