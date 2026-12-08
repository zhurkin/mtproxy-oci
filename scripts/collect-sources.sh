#!/bin/sh
# Run inside the same pinned Debian build environment, using signed APT metadata.
set -eu
SPECS="${1:?Source specifications required}"
DEST="${2:?Destination required}"
test -s "$SPECS"
mkdir -p "$DEST"
trap 'chown -R "$SOURCE_OWNER" "$DEST"' EXIT
# Official Debian slim uses deb822. Do not silently switch to an untrusted mirror.
test -f /etc/apt/sources.list.d/debian.sources
sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/debian.sources
apt-get -o APT::Update::Error-Mode=any update
TAB="$(printf '\t')"
while IFS="$TAB" read -r package version; do
    test -n "$package" && test -n "$version"
    printf 'Collecting source: %s=%s\n' "$package" "$version"
    # Names/versions originate from verified dpkg inventories, not shell code.
    case "$package" in *[!a-z0-9+.-]*|[-.]*|'') exit 1;; esac
    case "$version" in *[!a-zA-Z0-9.+:~-]*|[-.]*|'') exit 1;; esac
    dir="$DEST/$package/$version"
    mkdir -p "$dir"
    (
        cd "$dir"
        apt-get source --only-source --download-only "$package=$version"
        set -- ./*.dsc
        test "$#" -eq 1 && test -f "$1"
        test "$(sed -n 's/^Source: //p' "$1")" = "$package"
        test "$(sed -n 's/^Version: //p' "$1")" = "$version"
    )
done < "$SPECS"
chmod -R a+rX "$DEST"
