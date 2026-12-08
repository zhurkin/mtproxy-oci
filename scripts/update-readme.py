#!/usr/bin/env python3
"""Replace only the generated README section, using confirmed published state."""
import json
from pathlib import Path

root = Path("locks/mtproxy/published")
r = json.loads((root / "release.json").read_text())
s = json.loads(Path("security/summary.json").read_text())
assert r["image_id"] == s["image_id"]
version = r["version"]
ref = r["image_ref"]
registry = ref.removeprefix("docker.io/").split(":", 1)[0]
digest = r["manifest_digest"]
repo = "https://github.com/zhurkin/mtproxy-oci"
release = f"{repo}/releases/tag/{version}"
assets = f"{repo}/releases/download/{version}"
scoped = s["scope"]
lines = [
    "## Current release", "",
    f"**[{version}]({release})** — Linux amd64, statically linked (glibc)", "",
    f"- [Download binary]({assets}/mtproto-proxy-linux-amd64)",
    f"- [Docker Hub image](https://hub.docker.com/r/{registry}/tags?name={version})",
    f"- [Corresponding source bundle]({assets}/mtproxy-source.tar.gz)",
    f"- [Release SBOM]({assets}/sbom.cdx.json) · [Release CVE report]({assets}/cve.json) · [SHA256SUMS]({assets}/SHA256SUMS)", "",
    "```bash", f"docker pull {ref}", f"docker pull {ref.rsplit(':', 1)[0]}@{digest}", "```", "",
    f"Upstream commit: [`{r['upstream_commit'][:12]}`](https://github.com/TelegramMessenger/MTProxy/commit/{r['upstream_commit']})", "",
    f"Binary SHA-256: `{r['binary_sha256']}`", "",
    "## Security status", "",
    f"Last successful scan (UTC): `{s['scanned_at']}`", "",
    f"Unique vulnerability IDs: **{s['unique_cves']}** · Package findings: **{s['findings']}** · Findings with a fixed version: **{s['fixable']}**", "",
    "| Scan scope | Packages | Critical | High | Medium | Low | Unknown | Fixable |",
    "|---|---:|---:|---:|---:|---:|---:|---:|",
]
for key, label in (("runtime", "Runtime"), ("static", "Linked archive owners")):
    scope = scoped[key]
    counts = scope["severity"]
    values = [scope["packages"], *(counts[x] for x in ("CRITICAL", "HIGH", "MEDIUM", "LOW", "UNKNOWN")), scope["fixable"]]
    lines.append("| " + label + " | " + " | ".join(map(str, values)) + " |")
lines += ["", "[Current CVE report](security/cve.json) · [Machine-readable summary](security/summary.json)", "",
          "Trivy matches Debian package versions; a finding is not proof that a vulnerable function is present or reachable in the linked binary. Counts are report-only. Release reports are historical snapshots; this section tracks the currently published image."]
path = Path("README.md")
text = path.read_text()
start, end = "<!-- BEGIN GENERATED STATUS -->", "<!-- END GENERATED STATUS -->"
assert text.count(start) == text.count(end) == 1
before, tail = text.split(start, 1)
_, after = tail.split(end, 1)
path.write_text(before + start + "\n\n" + "\n".join(lines) + "\n\n" + end + after)
