# CI operations

The main workflow tracks source commits, pinned Debian Slim and Distroless Static manifests (configured in `versions.json`), the complete APT build inventory and the build definitions. A change triggers a new build. `force=true` bypasses the comparison. `refresh=false` builds the pins in `versions.json` rather than resolving the current channels.

## Repository settings

| Setting | Type | Meaning |
| --- | --- | --- |
| `DOCKERHUB_USERNAME` | Variable | Docker Hub namespace, `zhurkinvs` |
| `DOCKERHUB_TOKEN` | Secret | Docker Hub read/write token |
| `PUBLICATION_ENABLED` | Variable | `true` allows public releases and registry pushes; otherwise dry run |
| `SOURCE_LINKS_APPROVED` | Variable | `true` allows publication with Snapshot links after source/licensing/relink review; unset blocks new public releases |
| `AUTO_BUILD_ENABLED` | Variable | `true` enables scheduled runs |
| `CHECK_INTERVAL_HOURS` | Variable | Positive integer, default 24 |

The scheduler ticks hourly at minute 17. A lightweight gate checks the last successful scheduled cycle before preparing APT or scanning. Manual runs bypass the interval. Enable automatic operation only after verifying the first public release. GitHub's scheduler is best-effort. A failed cycle does not advance the successful-check timestamp.

```bash
gh workflow run mtproxy.yml --ref main -f refresh=true -f force=false
```

## Publication

The public GitHub Release and Docker Hub tag use the same UTC calendar version (`YYYY.MM.DD-run`, optional `a` for scheduled and `-rN` for reruns). The binary is copied from the verified image; no second compilation. The image tarball is temporary Actions data, never a public release asset. All report files are checksum-verified across jobs.

The application-source archive contains the exact upstream commit, project build definitions and build information. New builds resolve Debian Snapshot metadata and small DSC files only, recording exact source file URLs, sizes and SHA-256 in schema 2 `sources.lock`. No full Debian source archive is downloaded or published by CI. `scripts/fetch-sources.py` downloads and verifies the files on demand; `--check-only` checks availability and reported size without reading the full archive. An optional `locks/mtproxy/source-reference.lock` records independently verified source hashes; published schema 2 locks also guard unchanged package versions. Unseen source versions are authenticated against exact SHA-256 and size entries in signed APT Sources indexes from the Debian build environment. Known versions are compared with the independently verified reference or previously authenticated published lock. No source tarballs are fetched. Missing exact versions fail closed; an authenticated historical Sources index or verified source lock is required before retrying. This does not verify individual DSC signatures. The availability probe does not verify remote payload hashes. Publication remains blocked until `SOURCE_LINKS_APPROVED=true` is explicitly set following the source, licensing and static relink review. Existing shared archives must be retained while previous releases reference them; migration is a separate operation.

The build collects full Debian common license texts referenced by linked package notices into `static-info/licenses/common-licenses`, together with a `NOTICE` identifying the linked libraries. These files accompany the image and its application-source archive. The upstream `GPLv2` and `LGPLv2` files are retained unchanged; their names do not establish that they contain the full license text. The release preparation also extracts runtime copyright files from the exact verified image, records missing notices in `build-info/runtime-licenses/inventory.json`, and includes the report and available notices in the source archive. A missing notice requires review before publication; the report alone does not establish license compliance.

The static relink test rebuilds the published MTProxy source archive in the same Debian build environment with networking disabled. It links against a copy of `libc.a` modified to include a probe object, and verifies the linker map, the probe symbol and static ELF properties. This demonstrates replaceability of the library archive, not a rebuild of glibc from its source or byte-for-byte reproducibility. To use a separately built compatible library, extract `MTProxy/` from the application-source archive, install the matching build dependencies recorded in `build-info/build-packages.lock`, and override the Makefile's `LDFLAGS` with the static flags in `tests/mtproxy-relink.sh`, replacing the probe options with `-L/path/to/custom/libraries`. For glibc changes affecting startup objects, headers, or other libraries, use a matching toolchain/sysroot. See the archived Dockerfile for the original build command.

Publication first makes the source and binary available in a public prerelease, then pushes and verifies the container manifest against the tested image ID. It uploads final manifest metadata and checksums and marks the release as latest only after verification. This requires a repository that permits updating prerelease assets; immutable releases would need a different publication approach. The published fingerprint advances only after the full publication succeeded. Branch protections must permit the bot's state commits. A failed push of the Git state does not erase an already published release; inspect the release and registry before retrying. Retries have new version suffixes, so failed partial publications may leave prereleases or tags for manual reconciliation.

## Security

Trivy scans the actual runtime image and a synthetic Debian package inventory containing only the owners of archives actually selected by the GNU linker. The second scan is an approximation for static code: CVEs are matched to Debian package/source versions, not to reachability of individual functions. Upstream MTProxy source-level CVEs and unrecognized embedded code are not exhaustively detected. The combined CycloneDX SBOM identifies each scope explicitly. `cve.json` retains package findings and one selected scanner severity per finding. It is report-only, not a CVE-free guarantee.

If build inputs are unchanged, the security job pulls the published image by digest, checks the image ID, rescans both scopes, and refreshes README and the current CVE report without recompilation. Release security assets remain unchanged. Package inventories and build fingerprint are tracked in Git, not separate public release downloads.

## Documentation

`docs/readme.template.md` is the editable template. `scripts/update-readme.py` generates the concise README and `docs/build.md` from published state and the current security report. Publication records exact build details from the verified artifact in `locks/mtproxy/published/build-details.json`; security refresh preserves them. Never use metadata from a different release.
