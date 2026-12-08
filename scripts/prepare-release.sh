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

python3 scripts/audit-runtime-licenses.py "$CID" \
    artifacts/security/runtime-packages.lock artifacts/build-info/runtime-licenses

cp -a artifacts/build-info \
    "$TMP_DIR/source/build-info"
cp artifacts/build.fingerprint artifacts/build-inputs.sha256 \
    "$TMP_DIR/source/build-info/"
cp artifacts/security/runtime-packages.lock artifacts/security/static-packages.lock \
    "$TMP_DIR/source/build-info/"

# Resolve only metadata. Keep previous release identities immutable.
SOURCE_ARGS=()
for LOCK in locks/mtproxy/source-reference.lock locks/mtproxy/published/sources.lock; do
    if [[ -f "$LOCK" ]]; then
        SOURCE_ARGS+=(--previous-lock "$LOCK")
    fi
done
python3 scripts/source-lock.py artifacts/security/debian-sources.tsv \
    "$OUTPUT/sources.lock" "${SOURCE_ARGS[@]}"
python3 scripts/authenticate-source-lock.py "$OUTPUT/sources.lock" \
    --build-image "${IMAGE%:*}:build-env" \
    --report artifacts/build-info/source-authentication.json "${SOURCE_ARGS[@]}"
cp artifacts/build-info/source-authentication.json "$TMP_DIR/source/build-info/"
python3 scripts/fetch-sources.py "$OUTPUT/sources.lock" --check-only
cp artifacts/security/debian-sources.tsv "$TMP_DIR/source/debian-sources.tsv"
cp "$OUTPUT/sources.lock" "$TMP_DIR/source/sources.lock"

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
    --arg source_lock_sha256 "$(sha256sum "$OUTPUT/sources.lock" | awk '{print $1}')" \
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
        platform: $platform,
        source_lock_sha256: $source_lock_sha256
    }' > "$OUTPUT/release.json"

echo "===== RELEASE CHECKSUMS ====="

(
    cd "$OUTPUT"

    sha256sum \
        image.tar.gz \
        mtproxy-source.tar.gz \
        sources.lock \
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
