#!/usr/bin/env bash

set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"
PLATFORM="$(jq -er '.platform' versions.json)"

echo "===== PREPARE BUILD ENVIRONMENT ====="

docker build \
    --pull \
    --no-cache \
    --platform "$PLATFORM" \
    --target build-env \
    --progress=plain \
    --tag "${IMAGE}:build-env" \
    mtproxy/

echo "===== EXTRACT BUILD ENVIRONMENT ====="

mkdir -p prepared-build-info

CID="$(docker create "${IMAGE}:build-env" /bin/true)"

trap 'docker rm -f "$CID" >/dev/null' EXIT

docker cp \
    "${CID}:/build-info/." \
    prepared-build-info/

(
    cd prepared-build-info

    sha256sum -c base-packages.sha256
    sha256sum -c upgraded-packages.sha256
    sha256sum -c build-packages.sha256
)

echo "===== BUILD ENVIRONMENT IMAGE ====="

docker image inspect \
    --format '{{.Id}}' \
    "${IMAGE}:build-env"

echo "===== BUILD INPUTS ====="

printf "%s\n" "$PLATFORM" > prepared-build-info/platform

sha256sum \
    mtproxy/Dockerfile \
    mtproxy/collect-static-info.sh \
    apply-templates.sh \
    scripts/check-updates.sh \
    scripts/prepare-build-env.sh \
    scripts/build-decision.sh \
    scripts/scan-image.sh \
    scripts/security-report.py \
    scripts/source-lock.py \
    scripts/authenticate-source-lock.py \
    scripts/audit-runtime-licenses.py \
    scripts/fetch-sources.py \
    scripts/prepare-release.sh \
    scripts/verify-release-assets.sh \
    tests/mtproxy.sh \
    tests/mtproxy-lifecycle.sh \
    tests/mtproxy-relink.sh \
    .github/workflows/mtproxy.yml \
    prepared-build-info/platform \
    prepared-build-info/build-packages.lock \
    > prepared-build-info/build-inputs.sha256

cat prepared-build-info/build-inputs.sha256

echo "===== BUILD FINGERPRINT ====="

sha256sum prepared-build-info/build-inputs.sha256 |
    awk '{print $1}' \
    > prepared-build-info/build.fingerprint

cat prepared-build-info/build.fingerprint

echo "PASS: Build environment prepared"
