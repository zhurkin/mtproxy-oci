#!/usr/bin/env bash
# Shared, content-identified source sets. Do not confuse source inventory identity
# with the digest of its compressed archive.
set -euo pipefail
MODE="${1:?Usage: $0 prepare|publish [BUILD_IMAGE]}"
OUT=artifacts/release
SPECS=artifacts/security/debian-sources.tsv
REPO="${GITHUB_REPOSITORY:?}"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
sha() { sha256sum "$1" | awk '{print $1}'; }
test -s "$SPECS"
LC_ALL=C sort -u "$SPECS" > "$TMP/specs"
cmp "$TMP/specs" "$SPECS"
FINGERPRINT="$(sha "$SPECS")"
TAG="sources-$FINGERPRINT"
URL="https://github.com/$REPO/releases/download/$TAG/debian-sources.tar.gz"
ARCHIVE="$OUT/debian-sources.tar.gz"
LOCK="$OUT/sources.lock"

lookup() {
    if gh api "repos/$REPO/releases/tags/$TAG" > "$TMP/remote.json" 2> "$TMP/error"; then
        jq -e --arg tag "$TAG" '.tag_name == $tag and .draft == false and .prerelease == true' "$TMP/remote.json" >/dev/null || exit 1
        return 0
    fi
    if grep -q 'HTTP 404' "$TMP/error"; then return 1; fi
    cat "$TMP/error" >&2
    exit 1
}
asset_sha() {
    jq -er --arg name "$1" '[.assets[] | select(.name == $name and .state == "uploaded")] | if length == 1 then .[0].digest | select(test("^sha256:[a-f0-9]{64}$")) | sub("^sha256:"; "") else error("Missing or duplicate source asset") end' "$TMP/remote.json"
}
verify_remote() {
    local remote_specs
    remote_specs="$(asset_sha debian-sources.tsv)" || return 1
    test "$remote_specs" = "$FINGERPRINT" || return 1
    asset_sha debian-sources.tar.gz
}
case "$MODE" in
    prepare)
        BUILD_IMAGE="${2:?Prepared build image required}"
        if lookup; then
            ARCHIVE_SHA="$(verify_remote)"
            echo "PASS: Reusing dependency source set $TAG"
        else
            mkdir -p "$TMP/debian"
            # The container needs to traverse this bind mount as _apt.
            chmod 0755 "$TMP"
            cp "$SPECS" "$TMP/debian-sources.tsv"
            docker run --rm --user 0:0 --env "SOURCE_OWNER=$(id -u):$(id -g)" \
                --mount "type=bind,source=$(realpath scripts/collect-sources.sh),target=/collect-sources.sh,readonly" \
                --mount "type=bind,source=$TMP,target=/sources" \
                "$BUILD_IMAGE" /bin/sh /collect-sources.sh /sources/debian-sources.tsv /sources/debian
            tar -czf "$ARCHIVE" -C "$TMP" debian debian-sources.tsv
            ARCHIVE_SHA="$(sha "$ARCHIVE")"
        fi
        jq -Rn --arg tag "$TAG" --arg url "$URL" --arg fp "$FINGERPRINT" --arg sha "$ARCHIVE_SHA" \
            '{schema_version:1,dependency_source_set:{tag:$tag,url:$url,inventory_sha256:$fp,archive_sha256:$sha},debian:[inputs | split("\t") | {name:.[0],version:.[1],upstream: ("https://snapshot.debian.org/package/"+(.[0]|@uri)+"/"+(.[1]|@uri)+"/")} ]}' \
            < "$SPECS" > "$LOCK"
        ;;
    publish)
        test "$(jq -er '.dependency_source_set.tag' "$LOCK")" = "$TAG"
        test "$(jq -er '.dependency_source_set.url' "$LOCK")" = "$URL"
        test "$(jq -er '.dependency_source_set.inventory_sha256' "$LOCK")" = "$FINGERPRINT"
        EXPECTED="$(jq -er '.dependency_source_set.archive_sha256' "$LOCK")"
        [[ "$EXPECTED" =~ ^[a-f0-9]{64}$ ]]
        if ! lookup; then
            test "$(sha "$ARCHIVE")" = "$EXPECTED"
            # Separate prerelease never becomes the latest application release.
            gh release create "$TAG" "$ARCHIVE" "$SPECS" --target "$GITHUB_SHA" \
                --title "Dependency source set ${FINGERPRINT:0:12}" --draft --prerelease --latest=false \
                --notes "Shared corresponding Debian source archives. Retain while referenced by any binary or OCI release. Not an MTProxy binary release."
            gh release edit "$TAG" --draft=false --prerelease --latest=false
            lookup
        fi
        test "$(verify_remote)" = "$EXPECTED"
        echo "PASS: Published dependency source set $TAG"
        ;;
    *) exit 1;;
esac
