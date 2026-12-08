# MTProxy OCI

[![MTProxy OCI](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml/badge.svg)](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml)

Unofficial automated builds of [Telegram MTProxy](https://github.com/TelegramMessenger/MTProxy), using Debian 13, static glibc linking and a minimal non-root Distroless runtime.

<!-- BEGIN GENERATED STATUS -->

## Current release

**[2026.12.08-7](https://github.com/zhurkin/mtproxy-oci/releases/tag/2026.12.08-7)** — Linux amd64, statically linked (glibc)

- [Download binary](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-7/mtproto-proxy-linux-amd64)
- [Docker Hub image](https://hub.docker.com/r/zhurkinvs/mtproxy/tags?name=2026.12.08-7)
- [Corresponding source bundle](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-7/mtproxy-source.tar.gz)
- [Release SBOM](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-7/sbom.cdx.json) · [Release CVE report](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-7/cve.json) · [SHA256SUMS](https://github.com/zhurkin/mtproxy-oci/releases/download/2026.12.08-7/SHA256SUMS)

```bash
docker pull docker.io/zhurkinvs/mtproxy:2026.12.08-7
docker pull docker.io/zhurkinvs/mtproxy@sha256:05434c79ab122ed29c6550b99044541ee541a9a700580a0a2f9eb7b1bdc00d59
```

Upstream commit: [`96cfd2faeeb6`](https://github.com/TelegramMessenger/MTProxy/commit/96cfd2faeeb6f0c98a79b5d2c5f1dc94fdff3806)

Binary SHA-256: `5a39f59584b8a8c72688b7ddf68bef52444ad56b264beea8affeeba8f794c892`

## Security status

Last successful scan (UTC): `2026-12-08T15:23:52.933784+00:00`

Unique vulnerability IDs: **23** · Package findings: **23** · Findings with a fixed version: **0**

| Scan scope | Packages | Critical | High | Medium | Low | Unknown | Fixable |
|---|---:|---:|---:|---:|---:|---:|---:|
| Runtime | 6 | 0 | 0 | 0 | 0 | 0 | 0 |
| Linked archive owners | 5 | 0 | 0 | 12 | 11 | 0 | 0 |

[Current CVE report](security/cve.json) · [Machine-readable summary](security/summary.json)

Trivy matches Debian package versions; a finding is not proof that a vulnerable function is present or reachable in the linked binary. Counts are report-only. Release reports are historical snapshots; this section tracks the currently published image.

<!-- END GENERATED STATUS -->

## Runtime

The release binary is the same executable as the container entrypoint. It is statically linked for Linux amd64; configuration and OS services such as DNS still need to be available. The container runs as UID/GID `65532:65532`.

MTProxy requires a proxy secret and proxy configuration; the project does not ship credentials. See the [upstream usage documentation](https://github.com/TelegramMessenger/MTProxy#running).

The container supports a read-only root filesystem, no Linux capabilities and `no-new-privileges`. Use unprivileged listener ports or host-side port mapping. The OCI tests verify startup, local DNS configuration, the statistics endpoint, listener, shutdown and restart. They do not demonstrate end-to-end Telegram connectivity or all crypto modes.

## Build and publication

Builds run on GitHub Actions. See [CI operations](docs/ci.md) for the schedule, repository variables, release procedure and security report scope.

The build scripts are MIT-licensed. MTProxy and bundled components retain their upstream licenses. See the corresponding-source bundle for each release.
