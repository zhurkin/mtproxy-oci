# Build and verification report

Generated from the published release and latest security scan. Do not edit manually.

## Release

| Field | Value |
| --- | --- |
| Release | [2026.12.08-20](https://github.com/zhurkin/mtproxy-oci/releases/tag/2026.12.08-20) |
| Upstream commit | [`96cfd2faeeb6`](https://github.com/TelegramMessenger/MTProxy/commit/96cfd2faeeb6f0c98a79b5d2c5f1dc94fdff3806) |
| Build revision | [`fc713bf2c8ba`](https://github.com/zhurkin/mtproxy-oci/commit/fc713bf2c8ba7fceb8e033a4d8216f616fc8ce0e) |
| Build run | [GitHub Actions 48125565892](https://github.com/zhurkin/mtproxy-oci/actions/runs/48125565892) |
| Platform | `linux/amd64` |
| Linkage | static |
| Build image | `docker.io/library/debian:13-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0` |
| Build Debian version | 13.8 |
| Runtime image | `gcr.io/distroless/static-debian13:nonroot@sha256:89e00a7e78df216bcbf495e7f43135f03ddbd3e98024a4104731872d6c8cf3c6` |
| Runtime OS (Trivy detection) | debian 13.8 |
| Compiler | gcc (Debian 14.2.0-19) 14.2.0 |
| Runtime user | `65532:65532` |
| Binary size | 7.67 MiB (8,037,800 bytes) |
| Image size (Docker inspect, not compressed transfer) | 10.21 MiB (10,704,794 bytes) |
| Build packages | 153 |
| Runtime packages | 6 |
| Linked archive owners | 5 |
| Binary SHA-256 | `dcdb00ecd9408b366445fb6486cbf127e024176b9094a0a847825b6b1bb7d84f` |
| Image ID | `sha256:61e7e6af43779b8ae6a9cec50cffdd41c1c1525388d45f7abf83ef65c2279f29` |
| Manifest digest | `sha256:ff1a35e64e617e22478e2e7c937ca4f73729a6ab640976680613d814d736bb89` |
| Build fingerprint | `9730d07da16337eee39611ba68590f8654b3cb30cda1cbf0f2371dcfdadd2906` |

```bash
docker pull docker.io/zhurkinvs/mtproxy@sha256:ff1a35e64e617e22478e2e7c937ca4f73729a6ab640976680613d814d736bb89
```

## Dependencies

### Linked archive owners

| Field | Value |
| --- | --- |
| libc6-dev | 2.41-12+deb13u6 |
| libgcc-14-dev | 14.2.0-19 |
| libssl-dev | 3.5.10-1~deb13u1 |
| libzstd-dev | 1.5.7+dfsg-1+deb13u1 |
| zlib1g-dev | 1:1.3.dfsg+really1.3.1-1+deb13u1 |

### Runtime packages

| Field | Value |
| --- | --- |
| base-files | 13.8+deb13u8 |
| ca-certificates | 20250419+deb13u1 |
| media-types | 13.0.0 |
| netbase | 6.5 |
| tzdata-legacy | 2026f-0+deb13u1 |
| tzdata | 2026f-0+deb13u1 |

[Full build package lock](../locks/mtproxy/published/build-packages.lock)

## Security overview

Last scan (UTC): `2026-12-08T18:04:24.510081+00:00`. Unique CVEs: **23**. Package findings: **23**.

Configured scanner: `ghcr.io/aquasecurity/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36`.

| Scope | Packages | Critical | High | Medium | Low | Unknown | Fixable |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Runtime | 6 | 0 | 0 | 0 | 0 | 0 | 0 |
| Linked archive owners | 5 | 0 | 0 | 12 | 11 | 0 | 0 |

[Release SBOM](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-20/sbom.cdx.json) · [Release CVE report](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-20/cve.json) · [Current CVE report](../security/cve.json) · [Summary](../security/summary.json)

Trivy matches Debian package/source versions. Findings do not establish that vulnerable code is present or reachable. The current report may change without a new release.

## Runtime verification

Required tests passed before publication; the security refresh does not rerun these tests.

| Test | Result |
| --- | --- |
| Non-root execution (UID/GID 65532) | PASS |
| Read-only root filesystem | PASS |
| Zero Linux capabilities | PASS |
| Seccomp / NoNewPrivileges | PASS |
| Static ELF (no PT_INTERP or DT_NEEDED) | PASS |
| CLI smoke test | PASS |
| Statistics endpoint | PASS |
| Local DNS backend configuration | PASS |
| No shared libraries in sampled process maps | PASS |
| Client listener | PASS |
| Graceful shutdown | PASS |
| Container restart | PASS |
| End-to-end Telegram connectivity / all crypto modes | Not verified |

Tests use an isolated network. DNS configuration acceptance is not proof of a successful backend protocol exchange.

## Sources and downloads

[Release assets](https://github.com/zhurkin/mtproxy-oci/releases/tag/2026.12.08-20) · [Corresponding source](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-20/mtproxy-source.tar.gz) · [SHA256SUMS](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-20/SHA256SUMS)

The source bundle contains application source and build definitions; exact dependency sources are available separately for releases with a source lock. See [Source information](sources.md) and [CI operations](ci.md). License compliance must be reviewed separately.
