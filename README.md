# MTProxy OCI

[![MTProxy OCI](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml/badge.svg)](https://github.com/zhurkin/mtproxy-oci/actions/workflows/mtproxy.yml)

Unofficial automated builds of [Telegram MTProxy](https://github.com/TelegramMessenger/MTProxy), using Debian 13, static glibc linking and a minimal non-root Distroless runtime.

<!-- BEGIN GENERATED STATUS -->

No public release has been verified yet. Release links and security status will be generated after successful publication.

<!-- END GENERATED STATUS -->

## Runtime

The release binary is the same executable as the container entrypoint. It is statically linked for Linux amd64; configuration and OS services such as DNS still need to be available. The container runs as UID/GID `65532:65532`.

MTProxy requires a proxy secret and proxy configuration; the project does not ship credentials. See the [upstream usage documentation](https://github.com/TelegramMessenger/MTProxy#running).

The container supports a read-only root filesystem, no Linux capabilities and `no-new-privileges`. Use unprivileged listener ports or host-side port mapping. The OCI tests verify startup, local DNS configuration, the statistics endpoint, listener, shutdown and restart. They do not demonstrate end-to-end Telegram connectivity or all crypto modes.

## Build and publication

Builds run on GitHub Actions. See [CI operations](docs/ci.md) for the schedule, repository variables, release procedure and security report scope.

The build scripts are MIT-licensed. MTProxy and bundled components retain their upstream licenses. See the corresponding-source bundle for each release.
