#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
VERSIONS_FILE="${ROOT_DIR}/versions.json"

cd "${ROOT_DIR}"

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

command -v jq >/dev/null 2>&1 || die "jq is required"

jq -e '.schema_version == 1' "${VERSIONS_FILE}" >/dev/null ||
    die "Unsupported configuration schema"

resolve_image() {
    local key="$1"
    local repository tag digest

    repository="$(jq -er --arg key "$key" \
        '.images[$key].repository' "${VERSIONS_FILE}")"

    tag="$(jq -er --arg key "$key" \
        '.images[$key].tag' "${VERSIONS_FILE}")"

    digest="$(jq -er --arg key "$key" \
        '.images[$key].digest' "${VERSIONS_FILE}")"

    [[ "$repository" =~ ^[a-z0-9./:_-]+$ ]] ||
        die "Invalid image repository: ${key}"

    [[ "$tag" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] ||
        die "Invalid image tag: ${key}"

    [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]] ||
        die "Invalid image digest: ${key}"

    printf '%s:%s@%s\n' "$repository" "$tag" "$digest"
}

generate() {
    local app="$1"
    local build_key runtime_key
    local build_image runtime_image
    local source_repository source_commit
    local template output

    [[ "$app" =~ ^[a-z0-9][a-z0-9_-]*$ ]] ||
        die "Invalid application name"

    template="${app}/Dockerfile.template"
    output="${app}/Dockerfile"

    [[ -f "$template" ]] ||
        die "Template not found: ${template}"

    build_key="$(jq -er --arg app "$app" \
        '.applications[$app].build_image' "${VERSIONS_FILE}")"

    runtime_key="$(jq -er --arg app "$app" \
        '.applications[$app].runtime_image' "${VERSIONS_FILE}")"

    source_repository="$(jq -er --arg app "$app" \
        '.applications[$app].repository' "${VERSIONS_FILE}")"

    source_commit="$(jq -er --arg app "$app" \
        '.applications[$app].commit' "${VERSIONS_FILE}")"

    [[ "$source_repository" =~ ^https://[a-zA-Z0-9./_-]+$ ]] ||
        die "Invalid source repository: ${app}"

    [[ "$source_commit" =~ ^[a-f0-9]{40}$ ]] ||
        die "Invalid source commit: ${app}"

    build_image="$(resolve_image "$build_key")"
    runtime_image="$(resolve_image "$runtime_key")"

    sed \
        -e "s|@BUILD_IMAGE@|${build_image}|g" \
        -e "s|@RUNTIME_IMAGE@|${runtime_image}|g" \
        -e "s|@SOURCE_REPOSITORY@|${source_repository}|g" \
        -e "s|@SOURCE_COMMIT@|${source_commit}|g" \
        "$template" > "${output}.tmp"

    if grep -Eq '@[A-Z_]+@' "${output}.tmp"; then
        rm -f "${output}.tmp"
        die "Unresolved template placeholders: ${app}"
    fi

    mv "${output}.tmp" "$output"

    printf 'Generated: %s\n' "$output"
    printf '  Build image:   %s\n' "$build_image"
    printf '  Runtime image: %s\n' "$runtime_image"
    printf '  Source commit: %s\n' "$source_commit"
}

if [[ "$#" -gt 0 ]]; then
    for app in "$@"; do
        generate "$app"
    done
else
    applications="$(jq -er '.applications | keys[]' "${VERSIONS_FILE}")"

    while IFS= read -r app; do
        generate "$app"
    done <<< "$applications"
fi
