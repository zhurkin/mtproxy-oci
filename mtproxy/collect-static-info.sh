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

# Debian copyright notices may refer to texts outside /usr/share/doc.
# Keep the full texts with both the image and the corresponding source archive.
COMMON="$INFO/licenses/common-licenses"
mkdir -p "$COMMON"
for license in GPL-1 GPL-2 GPL-3 LGPL-2 LGPL-2.1 LGPL-3 Apache-2.0 Artistic; do
    cp -L "/usr/share/common-licenses/$license" "$COMMON/$license"
    test -s "$COMMON/$license"
done

cat > "$INFO/licenses/NOTICE" <<'EOF'
MTProxy incorporates statically linked GNU C Library (glibc, including libm),
GCC runtime libraries, OpenSSL libcrypto, zlib and Zstandard.
GNU C Library is covered in part by the GNU Lesser General Public License;
see libc6-dev.copyright and the accompanying common-licenses directory.
See the other package copyright files for their respective terms and exceptions.
The upstream MTProxy copyright notices and corresponding source, build definitions
and exact dependency source manifest are supplied with its application release:
https://github.com/zhurkin/mtproxy-oci/releases
The upstream and package license terms are not replaced by the wrapper license.
EOF

# Make unexpected disappearance of known components a hard failure.
for package in libc6-dev libssl-dev zlib1g-dev libzstd-dev; do
    awk -F '\t' -v p="$package" '$1 == p { found=1 } END { exit !found }' "$INFO/packages.tsv"
done
awk -F '\t' '$1 ~ /^libgcc-[0-9]+-dev$/ { found=1 } END { exit !found }' "$INFO/packages.tsv"
cp -L /etc/os-release "$INFO/os-release"
cp -L /etc/debian_version "$INFO/debian_version"
cat "$INFO/packages.tsv"
