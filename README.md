# MTProxy OCI

Unofficial automated builds of the original [Telegram MTProxy](https://github.com/TelegramMessenger/MTProxy), with static glibc linking and a minimal non-root Distroless runtime.

<!-- BEGIN GENERATED STATUS -->

[![build](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml/badge.svg?branch=main)](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml)
[![release](https://img.shields.io/badge/release-2027.01.02--96a-blue)](https://github.com/zhurkin/mtproxy-oci/releases/tag/2027.01.02-96a)
[![runtime](https://img.shields.io/badge/runtime-distroless-blue)](docs/build.md)
[![SBOM](https://img.shields.io/badge/SBOM-CycloneDX-blue)](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/sbom.cdx.json)

## Current release

**[2027.01.02-96a](https://github.com/zhurkin/mtproxy-oci/releases/tag/2027.01.02-96a)** | `linux/amd64` | static glibc | non-root

```bash
docker pull docker.io/zhurkinvs/mtproxy:2027.01.02-96a
```

[Docker Hub](https://hub.docker.com/r/zhurkinvs/mtproxy/tags?name=2027.01.02-96a) · [Linux amd64 binary](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/mtproto-proxy-linux-amd64) · [Application source](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/mtproxy-source.tar.gz) · [Dependency sources](docs/sources.md) · [Source lock](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/sources.lock) · [SHA256SUMS](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/SHA256SUMS)

## Security overview

| Critical | High | Medium | Low | Unknown | Fixable |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 1 | 14 | 10 | 0 | 0 |

**25 unique CVEs** · 6 runtime packages · 5 linked archive owners · Last scan: `2027-01-02 UTC`

[CycloneDX SBOM](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/sbom.cdx.json) · [Current CVE report](security/cve.json) · [Detailed build report](docs/build.md)

Package-level findings are report-only; they do not establish exploitability.

<!-- END GENERATED STATUS -->

## Documentation

- [Build details and runtime verification](docs/build.md)
- [CI operations](docs/ci.md)
- [Upstream usage](https://github.com/TelegramMessenger/MTProxy#running)

The binary and container use the same executable. The project does not ship credentials. The build scripts are MIT-licensed; MTProxy and bundled components retain their upstream licenses.
