# Corresponding sources

Application release: [2026.12.09-21a](https://github.com/zhurkin/mtproxy-oci/releases/tag/2026.12.09-21a).

[Application sources and build definitions](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.09-21a/mtproxy-source.tar.gz) · [Source lock](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.09-21a/sources.lock)

The lock identifies exact Debian source files by URL, size and SHA-256.

To download and verify the dependency sources, obtain the source lock for this release and run:

```bash
python3 scripts/fetch-sources.py sources.lock --output-dir debian-sources
```

| Source package | Exact version | Upstream archive index |
| --- | --- | --- |
| base-files | `13.8+deb13u8` | [Debian Snapshot](https://snapshot.debian.org/package/base-files/13.8%2Bdeb13u8/) |
| ca-certificates | `20250419+deb13u1` | [Debian Snapshot](https://snapshot.debian.org/package/ca-certificates/20250419%2Bdeb13u1/) |
| gcc-14 | `14.2.0-19` | [Debian Snapshot](https://snapshot.debian.org/package/gcc-14/14.2.0-19/) |
| glibc | `2.41-12+deb13u6` | [Debian Snapshot](https://snapshot.debian.org/package/glibc/2.41-12%2Bdeb13u6/) |
| libzstd | `1.5.7+dfsg-1+deb13u1` | [Debian Snapshot](https://snapshot.debian.org/package/libzstd/1.5.7%2Bdfsg-1%2Bdeb13u1/) |
| media-types | `13.0.0` | [Debian Snapshot](https://snapshot.debian.org/package/media-types/13.0.0/) |
| netbase | `6.5` | [Debian Snapshot](https://snapshot.debian.org/package/netbase/6.5/) |
| openssl | `3.5.10-1~deb13u1` | [Debian Snapshot](https://snapshot.debian.org/package/openssl/3.5.10-1~deb13u1/) |
| tzdata | `2026f-0+deb13u1` | [Debian Snapshot](https://snapshot.debian.org/package/tzdata/2026f-0%2Bdeb13u1/) |
| zlib | `1:1.3.dfsg+really1.3.1-1+deb13u1` | [Debian Snapshot](https://snapshot.debian.org/package/zlib/1%3A1.3.dfsg%2Breally1.3.1-1%2Bdeb13u1/) |

Availability and licensing remain the responsibility of the distributor. Historical releases may use separate retained archives.
