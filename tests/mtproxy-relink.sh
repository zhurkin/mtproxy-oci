#!/bin/sh
# Run in the same Debian build environment, with no network access.
# Demonstrate that the public source archive can be linked with a modified libc.a.
set -eu
SOURCE="${1:?Usage: $0 APPLICATION_SOURCE_ARCHIVE}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/source" "$WORK/lib"
tar -xzf "$SOURCE" -C "$WORK/source" ./MTProxy
LIBC="$(gcc -print-file-name=libc.a)"
test -f "$LIBC"
cp -L "$LIBC" "$WORK/lib/libc.a"
printf '%s\n' 'int mtproxy_relink_probe(void) { return 1; }' > "$WORK/probe.c"
gcc -c "$WORK/probe.c" -o "$WORK/mtproxy-relink-probe.o"
ar rcs "$WORK/lib/libc.a" "$WORK/mtproxy-relink-probe.o"
cd "$WORK/source/MTProxy"
make -j"$(nproc)" \
    LDFLAGS="-static -ggdb -rdynamic -L$WORK/lib -Wl,-u,mtproxy_relink_probe -Wl,-Map,$WORK/relink.map -lcrypto -lz -lzstd -lm -lrt -pthread -ldl"
BINARY=objs/bin/mtproto-proxy
test -s "$BINARY"
grep -F "$WORK/lib/libc.a(mtproxy-relink-probe.o)" "$WORK/relink.map"
nm --defined-only "$BINARY" | awk '$NF == "mtproxy_relink_probe" && $2 ~ /^[Tt]$/ { found=1 } END { exit !found }'
readelf -l "$BINARY" > "$WORK/program-headers.txt"
readelf -d "$BINARY" > "$WORK/dynamic.txt"
! grep -q INTERP "$WORK/program-headers.txt"
! grep -q NEEDED "$WORK/dynamic.txt"
echo 'PASS: Application source rebuilt with modified static libc archive'
