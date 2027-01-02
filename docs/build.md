# Build and verification report

Generated from the published release and latest security scan. Do not edit manually.

## Release

| Field | Value |
| --- | --- |
| Release | [2027.01.02-96a](https://github.com/zhurkin/mtproxy-oci/releases/tag/2027.01.02-96a) |
| Upstream commit | [`96cfd2faeeb6`](https://github.com/TelegramMessenger/MTProxy/commit/96cfd2faeeb6f0c98a79b5d2c5f1dc94fdff3806) |
| Build revision | [`e0716e2e58f1`](https://github.com/zhurkin/mtproxy-oci/commit/e0716e2e58f19d3bb0b8d3dfe22e714394d16a81) |
| Build run | [GitHub Actions 53228391599](https://github.com/zhurkin/mtproxy-oci/actions/runs/53228391599) |
| Platform | `linux/amd64` |
| Linkage | static |
| Build image | `docker.io/library/debian:13-slim@sha256:110eb7328fd5fe79e6ffe98b9049db1d444f645f6978f5b3575aefdf998d4dea` |
| Build Debian version | 13.8 |
| Runtime image | `gcr.io/distroless/static-debian13:nonroot@sha256:89e00a7e78df216bcbf495e7f43135f03ddbd3e98024a4104731872d6c8cf3c6` |
| Runtime OS (Trivy detection) | debian 13.8 |
| Compiler | gcc (Debian 14.2.0-19) 14.2.0 |
| Runtime user | `65532:65532` |
| Binary size | 7.67 MiB (8,037,800 bytes) |
| Image size (Docker inspect, not compressed transfer) | 10.21 MiB (10,704,820 bytes) |
| Build packages | 153 |
| Runtime packages | 6 |
| Linked archive owners | 5 |
| Binary SHA-256 | `1a84efbea0bb3edffea62e1758ea5b5e4fbb4f3ffa199cdc97365571a379e888` |
| Image ID | `sha256:d1c3fa36614ff5a89946b0edccba5703e07d1d82f29dc95711118793a842fee9` |
| Manifest digest | `sha256:cbfad9d382fac95b92479cb59f657f819be28ce4a50044dd85fdd81022eed9eb` |
| Build fingerprint | `be6e25ee15d7931eb0051d885fae725d3b3f26ef663c7547e0140c8b4b3bf72c` |

```bash
docker pull docker.io/zhurkinvs/mtproxy@sha256:cbfad9d382fac95b92479cb59f657f819be28ce4a50044dd85fdd81022eed9eb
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

Last scan (UTC): `2027-01-02T01:18:29.448873+00:00`. Unique CVEs: **25**. Package findings: **25**.

Configured scanner: `ghcr.io/aquasecurity/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36`.

| Scope | Packages | Critical | High | Medium | Low | Unknown | Fixable |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Runtime | 6 | 0 | 0 | 0 | 0 | 0 | 0 |
| Linked archive owners | 5 | 0 | 1 | 14 | 10 | 0 | 0 |

[Release SBOM](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/sbom.cdx.json) · [Release CVE report](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/cve.json) · [Current CVE report](../security/cve.json) · [Summary](../security/summary.json)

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

[Release assets](https://github.com/zhurkin/mtproxy-oci/releases/tag/2027.01.02-96a) · [Corresponding source](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/mtproxy-source.tar.gz) · [SHA256SUMS](https://github.com/zhurkin/mtproxy-oci/releases/download/2027.01.02-96a/SHA256SUMS)

The source bundle contains application source and build definitions; exact dependency sources are available separately for releases with a source lock. See [Source information](sources.md) and [CI operations](ci.md). License compliance must be reviewed separately.
