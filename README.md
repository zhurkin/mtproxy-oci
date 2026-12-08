# MTProxy OCI

Unofficial automated builds of the original [Telegram MTProxy](https://github.com/TelegramMessenger/MTProxy), with static glibc linking and a minimal non-root Distroless runtime.

<!-- BEGIN GENERATED STATUS -->

[![build](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml/badge.svg?branch=main)](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml)
[![release](https://img.shields.io/badge/release-2026.12.08--11-blue)](https://github.com/zhurkin/mtproxy-oci/releases/tag/2026.12.08-11)
[![runtime](https://img.shields.io/badge/runtime-distroless-blue)](docs/build.md)
[![SBOM](https://img.shields.io/badge/SBOM-CycloneDX-blue)](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-11/sbom.cdx.json)

## Current release

**[2026.12.08-11](https://github.com/zhurkin/mtproxy-oci/releases/tag/2026.12.08-11)** | `linux/amd64` | static glibc | non-root

```bash
docker pull docker.io/zhurkinvs/mtproxy:2026.12.08-11
```

[Docker Hub](https://hub.docker.com/r/zhurkinvs/mtproxy/tags?name=2026.12.08-11) · [Linux amd64 binary](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-11/mtproto-proxy-linux-amd64) · [Application source](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-11/mtproxy-source.tar.gz) · [Dependency sources](docs/sources.md) · [Source lock](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-11/sources.lock) · [SHA256SUMS](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-11/SHA256SUMS)

## Security overview

| Critical | High | Medium | Low | Unknown | Fixable |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 0 | 12 | 11 | 0 | 0 |

**23 unique CVEs** · 6 runtime packages · 5 linked archive owners · Last scan: `2026-12-08 UTC`

[CycloneDX SBOM](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-11/sbom.cdx.json) · [Current CVE report](security/cve.json) · [Detailed build report](docs/build.md)

Package-level findings are report-only; they do not establish exploitability.

<!-- END GENERATED STATUS -->

## Documentation

- [Build details and runtime verification](docs/build.md)
- [CI operations](docs/ci.md)
- [Upstream usage](https://github.com/TelegramMessenger/MTProxy#running)

The binary and container use the same executable. The project does not ship credentials. The build scripts are MIT-licensed; MTProxy and bundled components retain their upstream licenses.
