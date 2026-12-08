#!/usr/bin/env bash

set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"

SCANNER="ghcr.io/aquasecurity/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36"

OUTPUT="artifacts/security"

TMP_DIR="$(mktemp -d)"

trap 'rm -rf -- "$TMP_DIR"' EXIT

mkdir -p "$OUTPUT"

echo "===== SCANNER VERSION ====="

docker run --rm "$SCANNER" --version

echo "===== EXPORT RUNTIME IMAGE ====="

docker image save \
    --output "$TMP_DIR/image.tar" \
    "$IMAGE"

echo "===== SBOM AND VULNERABILITY SCAN ====="

docker run \
    --rm \
    --mount "type=bind,source=${TMP_DIR}/image.tar,target=/image.tar,readonly" \
    "$SCANNER" \
    image \
    --input /image.tar \
    --scanners vuln \
    --format cyclonedx \
    --exit-code 0 \
    > "$OUTPUT/sbom.cdx.json"

echo "===== VERIFY SBOM ====="

jq -e '
    .bomFormat == "CycloneDX" and
    (.components | type == "array") and
    (.components | length > 0)
' "$OUTPUT/sbom.cdx.json" >/dev/null

echo "PASS: CycloneDX SBOM"

echo "===== RUNTIME PACKAGE INVENTORY ====="

jq -r '
    .components[]
    | .purl // empty
    | select(startswith("pkg:deb/"))
' "$OUTPUT/sbom.cdx.json" |
    LC_ALL=C sort -u \
    > "$OUTPUT/runtime-packages.lock"

test -s "$OUTPUT/runtime-packages.lock"

(
    cd "$OUTPUT"

    sha256sum runtime-packages.lock \
        > runtime-packages.sha256

    sha256sum -c runtime-packages.sha256
)

cat "$OUTPUT/runtime-packages.lock"

echo "===== RUNTIME PACKAGE COUNT ====="

wc -l "$OUTPUT/runtime-packages.lock"

echo "===== VULNERABILITY SUMMARY ====="

jq -r '
    [.vulnerabilities[]?]
    | length
    | "Total vulnerability records: \(.)"
' "$OUTPUT/sbom.cdx.json"

jq -r '
    [.vulnerabilities[]?
        | .ratings[]?
        | .severity // "unknown"]
    | group_by(.)
    | .[]
    | "\(.[0]): \(length)"
' "$OUTPUT/sbom.cdx.json"

echo "===== VULNERABILITY DETAILS ====="

jq -r '
    .vulnerabilities[]?
    | [
        .id,
        ([.ratings[]?.severity] | unique | join(",")),
        ([.affects[]?.ref] | join(","))
    ]
    | @tsv
' "$OUTPUT/sbom.cdx.json"

echo "===== SECURITY SCAN RESULT ====="

echo "PASS: Scan completed"
