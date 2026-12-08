#!/usr/bin/env bash

set -euo pipefail

FORCE="${1:-false}"

CURRENT="prepared-build-info"
BASELINE="locks/mtproxy/published"

BUILD=true
REASON=""

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

read_fingerprint() {
    local directory="$1"
    local fingerprint calculated

    fingerprint="$(cat "${directory}/build.fingerprint")"

    [[ "$fingerprint" =~ ^[a-f0-9]{64}$ ]] ||
        die "Invalid fingerprint: ${directory}"

    calculated="$(sha256sum "${directory}/build-inputs.sha256" |
        awk '{print $1}')"

    [[ "$fingerprint" == "$calculated" ]] ||
        die "Fingerprint integrity check failed: ${directory}"

    local expected_package_hash actual_package_hash
    expected_package_hash="$(awk '$2 == "prepared-build-info/build-packages.lock" {print $1}' "${directory}/build-inputs.sha256")"
    actual_package_hash="$(sha256sum "${directory}/build-packages.lock" | awk '{print $1}')"
    [[ "$expected_package_hash" == "$actual_package_hash" ]] ||
        die "Package inventory integrity check failed: ${directory}"

    printf '%s\n' "$fingerprint"
}

CURRENT_FINGERPRINT="$(read_fingerprint "$CURRENT")"

echo "===== BUILD DECISION ====="

printf 'Current fingerprint: %s\n' "$CURRENT_FINGERPRINT"

if [[ "$FORCE" == "true" ]]; then

    REASON="FORCED_BUILD"

elif [[ ! -d "$BASELINE" ]]; then

    REASON="NO_BASELINE"

else

    BASELINE_FINGERPRINT="$(read_fingerprint "$BASELINE")"

    printf 'Baseline fingerprint: %s\n' "$BASELINE_FINGERPRINT"

    if [[ "$CURRENT_FINGERPRINT" == "$BASELINE_FINGERPRINT" ]]; then

        BUILD=false
        REASON="UNCHANGED"

    else

        REASON="INPUTS_CHANGED"

        echo "===== BUILD INPUT CHANGES ====="

        diff -u \
            "${BASELINE}/build-inputs.sha256" \
            "${CURRENT}/build-inputs.sha256" ||
            test "$?" -eq 1

        echo "===== APT PACKAGE CHANGES ====="

        diff -u \
            "${BASELINE}/build-packages.lock" \
            "${CURRENT}/build-packages.lock" ||
            test "$?" -eq 1

    fi

fi

printf 'Build required: %s\n' "$BUILD"
printf 'Reason:         %s\n' "$REASON"

if [[ "$BUILD" == "true" ]]; then
    echo "Result: BUILD"
else
    echo "Result: SKIP"
fi

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    printf 'build=%s\n' "$BUILD" >> "$GITHUB_OUTPUT"
    printf 'reason=%s\n' "$REASON" >> "$GITHUB_OUTPUT"
fi
