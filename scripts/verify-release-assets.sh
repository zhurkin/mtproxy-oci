#!/usr/bin/env bash
set -euo pipefail
VERSION="${1:?Release version required}"
DIRECTORY="${2:?Asset directory required}"
shift 2
ASSETS="$(gh api "repos/${GITHUB_REPOSITORY}/releases/tags/${VERSION}" --jq '.assets')"
for name in "$@"; do
    EXPECTED="sha256:$(sha256sum "$DIRECTORY/$name" | awk '{print $1}')"
    REMOTE="$(jq -er --arg name "$name" '[.[] | select(.name == $name and .state == "uploaded")] | if length == 1 then .[0].digest else error("Missing or duplicate asset") end' <<< "$ASSETS")"
    test "$EXPECTED" = "$REMOTE"
    echo "PASS: GitHub release asset $name"
done
