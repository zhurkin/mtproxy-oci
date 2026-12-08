#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$ROOT_DIR"

VERSIONS_FILE="versions.json"
CANDIDATE_FILE=""

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

if [[ "$#" -gt 0 ]]; then
    [[ "$#" -eq 2 && "$1" == "--candidate" ]] ||
        die "Usage: $0 [--candidate FILE]"

    CANDIDATE_FILE="$2"

    [[ "$CANDIDATE_FILE" != "$VERSIONS_FILE" ]] ||
        die "Candidate must not overwrite versions.json"
fi

PLATFORM="$(jq -er '.platform' "$VERSIONS_FILE")"
OS="${PLATFORM%/*}"
ARCH="${PLATFORM#*/}"

CANDIDATE="$(cat "$VERSIONS_FILE")"

CHANGES=0

resolve_digest() {
    local reference="$1"
    local manifest

    manifest="$(docker buildx imagetools inspect \
        "$reference" \
        --format '{{json .Manifest}}')"

    jq -er \
        --arg os "$OS" \
        --arg arch "$ARCH" \
        '
        if (.manifests | type) == "array" then
            [
                .manifests[]
                | select(
                    .platform.os == $os
                    and .platform.architecture == $arch
                )
                | .digest
            ]
            | if length == 1 then .[0]
              else error("Unexpected platform manifest count")
              end
        else
            .digest
        end
        | select(test("^sha256:[a-f0-9]{64}$"))
        ' <<< "$manifest"
}

check_image() {
    local key="$1"
    local repository tag pinned
    local current_digest remote_digest

    repository="$(jq -er --arg key "$key" \
        '.images[$key].repository' "$VERSIONS_FILE")"

    tag="$(jq -er --arg key "$key" \
        '.images[$key].tag' "$VERSIONS_FILE")"

    pinned="$(jq -er --arg key "$key" \
        '.images[$key].digest' "$VERSIONS_FILE")"

    current_digest="$(resolve_digest "${repository}@${pinned}")"
    remote_digest="$(resolve_digest "${repository}:${tag}")"

    printf '\n===== IMAGE: %s =====\n' "$key"
    printf 'Reference: %s:%s\n' "$repository" "$tag"
    printf 'Platform:  %s\n' "$PLATFORM"
    printf 'Current:   %s\n' "$current_digest"
    printf 'Remote:    %s\n' "$remote_digest"

    if [[ "$current_digest" == "$remote_digest" ]]; then
        echo "Status: UNCHANGED"
    else
        echo "Status: UPDATE AVAILABLE"

        CANDIDATE="$(jq \
            --arg key "$key" \
            --arg digest "$remote_digest" \
            '.images[$key].digest = $digest' \
            <<< "$CANDIDATE")"

        CHANGES=$((CHANGES + 1))
    fi
}

check_source() {
    local app="$1"
    local repository branch current_commit remote_commit

    repository="$(jq -er --arg app "$app" \
        '.applications[$app].repository' "$VERSIONS_FILE")"

    branch="$(jq -er --arg app "$app" \
        '.applications[$app].branch' "$VERSIONS_FILE")"

    current_commit="$(jq -er --arg app "$app" \
        '.applications[$app].commit' "$VERSIONS_FILE")"

    remote_commit="$(git ls-remote --exit-code \
        "$repository" "refs/heads/${branch}" |
        awk '{print $1}')"

    [[ "$remote_commit" =~ ^[a-f0-9]{40}$ ]] ||
        die "Invalid upstream commit"

    printf '\n===== SOURCE: %s =====\n' "$app"
    printf 'Repository: %s\n' "$repository"
    printf 'Branch:     %s\n' "$branch"
    printf 'Current:    %s\n' "$current_commit"
    printf 'Remote:     %s\n' "$remote_commit"

    if [[ "$current_commit" == "$remote_commit" ]]; then
        echo "Status: UNCHANGED"
    else
        echo "Status: UPDATE AVAILABLE"

        CANDIDATE="$(jq \
            --arg app "$app" \
            --arg commit "$remote_commit" \
            '.applications[$app].commit = $commit' \
            <<< "$CANDIDATE")"

        CHANGES=$((CHANGES + 1))
    fi
}

IMAGES="$(jq -er '.images | keys[]' "$VERSIONS_FILE")"
APPLICATIONS="$(jq -er '.applications | keys[]' "$VERSIONS_FILE")"

while IFS= read -r image; do
    check_image "$image"
done <<< "$IMAGES"

while IFS= read -r app; do
    check_source "$app"
done <<< "$APPLICATIONS"

printf '\n===== UPDATE SUMMARY =====\n'
printf 'Changes detected: %s\n' "$CHANGES"

if [[ "$CHANGES" -eq 0 ]]; then
    echo "Result: UP TO DATE"
else
    echo "Result: UPDATE REQUIRED"
fi

if [[ -n "$CANDIDATE_FILE" ]]; then
    TMP_FILE="$(mktemp "${CANDIDATE_FILE}.XXXXXX")"

    trap 'rm -f -- "$TMP_FILE"' EXIT

    jq . <<< "$CANDIDATE" > "$TMP_FILE"

    mv "$TMP_FILE" "$CANDIDATE_FILE"

    printf 'Candidate generated: %s\n' "$CANDIDATE_FILE"
fi

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    printf 'changes=%s\n' "$CHANGES" >> "$GITHUB_OUTPUT"
fi
