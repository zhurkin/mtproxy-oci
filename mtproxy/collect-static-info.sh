#!/bin/sh
set -eu

OUT="${1:?Output directory required}"
INFO="$OUT/static-info"
mkdir -p "$INFO/licenses"

# GNU ld map records archive members actually selected, unlike a list of -l flags.
awk '/^[^[:space:]].*\.a\(/ {sub(/\(.*/, ""); if ($0 ~ /^\//) print}' \
    "$OUT/mtproxy.link.map" > "$INFO/archives.raw"
sort -u "$INFO/archives.raw" > "$INFO/archives.list"
rm "$INFO/archives.raw"
test -s "$INFO/archives.list"

: > "$INFO/archive-owners.tsv"
while IFS= read -r archive; do
    path="$(realpath "$archive")"
    owner="$(dpkg-query -S "$path")"
    # Preserve the :amd64 qualifier, drop only the ': /path' suffix.
    package="${owner%%: /*}"
    test -n "$package"
    printf '%s\t%s\n' "$path" "$package" >> "$INFO/archive-owners.tsv"
done < "$INFO/archives.list"
cut -f2 "$INFO/archive-owners.tsv" | LC_ALL=C sort -u > "$INFO/packages.list"

: > "$INFO/packages.tsv"
: > "$INFO/dpkg.status"
while IFS= read -r package; do
    dpkg-query -W -f='${Package}\t${Version}\t${Architecture}\t${source:Package}\t${source:Version}\n' \
        "$package" >> "$INFO/packages.tsv"
    dpkg-query -s "$package" >> "$INFO/dpkg.status"
    printf '\n' >> "$INFO/dpkg.status"
    name="${package%%:*}"
    cp -L "/usr/share/doc/$name/copyright" "$INFO/licenses/$name.copyright"
done < "$INFO/packages.list"

# Make unexpected disappearance of known components a hard failure.
for package in libc6-dev libssl-dev zlib1g-dev libzstd-dev; do
    awk -F '\t' -v p="$package" '$1 == p { found=1 } END { exit !found }' "$INFO/packages.tsv"
done
awk -F '\t' '$1 ~ /^libgcc-[0-9]+-dev$/ { found=1 } END { exit !found }' "$INFO/packages.tsv"
cp -L /etc/os-release "$INFO/os-release"
cp -L /etc/debian_version "$INFO/debian_version"
cat "$INFO/packages.tsv"
