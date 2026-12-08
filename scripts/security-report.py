#!/usr/bin/env python3
"""Generate a product SBOM and a scoped CVE report from two Trivy scans."""
import csv
import datetime as dt
import json
import sys
import uuid
from pathlib import Path
from urllib.parse import quote

out = Path(sys.argv[1])
info = Path(sys.argv[2])
image_ref = sys.argv[3]
image_id = sys.argv[4]

def read(name):
    return json.loads((out / name).read_text())

def write(name, value):
    (out / name).write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")

def version(p, source=False):
    prefix = "Src" if source else ""
    v = p.get(prefix + "Version")
    if not v:
        raise ValueError(f"Missing version: {p}")
    epoch = p.get(prefix + "Epoch", 0)
    release = p.get(prefix + "Release", "")
    return (f"{epoch}:" if epoch else "") + v + (f"-{release}" if release else "")

def packages(report):
    if report.get("Metadata", {}).get("OS", {}).get("Family") != "debian":
        raise ValueError("Expected a Debian scan, not an empty/unknown OS result")
    result = [p for r in report.get("Results") or [] if r.get("Class") == "os-pkgs" and r.get("Type") == "debian" for p in r.get("Packages") or []]
    if not result:
        raise ValueError("Missing Debian package inventory")
    return result

runtime = read("runtime.trivy.json")
static = read("static.trivy.json")
scopes = {"runtime": runtime, "static": static}
if runtime.get("Metadata", {}).get("ImageID") not in (None, "", image_id):
    raise ValueError("Trivy reported a different image ID")
expected = {tuple(row) for row in csv.reader((info / "static-info/packages.tsv").open(), delimiter="\t")}
actual = {(p["Name"], version(p), p["Arch"], p["SrcName"], version(p, True)) for p in packages(static)}
if actual != expected:
    raise ValueError(f"Static inventory mismatch: missing={expected-actual}, extra={actual-expected}")
commit = (info / "mtproto-proxy.commit").read_text().strip()
binary_sha = (info / "mtproto-proxy.sha256").read_text().strip().split()[0]
app = {"type": "application", "name": "MTProxy", "version": commit,
       "bom-ref": "mtproxy", "hashes": [{"alg": "SHA-256", "content": binary_sha}],
       "externalReferences": [{"type": "vcs", "url": "https://github.com/TelegramMessenger/MTProxy"}]}
components = [app]
root_ref = "mtproxy-image"
refs = {"runtime": [], "static": []}
source_specs = set()
findings = []
levels = ("CRITICAL", "HIGH", "MEDIUM", "LOW", "UNKNOWN")
summary = {"scanned_at": dt.datetime.now(dt.timezone.utc).isoformat(), "image_id": image_id, "image_ref": image_ref, "upstream_commit": commit, "scope": {}}
for scope, report in scopes.items():
    pkgs = packages(report)
    by_name_version = {}
    for p in sorted(pkgs, key=lambda p: (p["Name"], version(p), p.get("Arch", ""))):
        name, ver, arch = p["Name"], version(p), p["Arch"]
        src_name, src_ver = p["SrcName"], version(p, True)
        source_specs.add((src_name, src_ver))
        purl = f"pkg:deb/debian/{quote(name, safe='')}@{quote(ver, safe='')}?arch={quote(arch, safe='')}&distro=debian-13"
        ref = f"{scope}:{purl}"
        if ref in refs[scope]:
            continue
        refs[scope].append(ref)
        by_name_version[(name, ver)] = ref
        components.append({"type": "library", "name": name, "version": ver, "purl": purl, "bom-ref": ref,
                           "description": "Debian package providing linked archive members" if scope == "static" else "Debian package recorded in runtime image",
                           "properties": [{"name": "mtproxy:scope", "value": scope}, {"name": "mtproxy:debian:source-name", "value": src_name}, {"name": "mtproxy:debian:source-version", "value": src_ver}]})
    counts = dict.fromkeys(levels, 0)
    seen = set()
    fixable = 0
    for r in report.get("Results") or []:
        if r.get("Class") != "os-pkgs":
            if r.get("Vulnerabilities"):
                raise ValueError(f"Unexpected non-Debian findings: {r.get('Target')}")
            continue
        for item in r.get("Vulnerabilities") or []:
            key = (item["VulnerabilityID"], item["PkgName"], item["InstalledVersion"])
            if key in seen:
                continue
            seen.add(key)
            severity = item.get("Severity", "UNKNOWN")
            if severity not in levels:
                severity = "UNKNOWN"
            ref = by_name_version.get((key[1], key[2]))
            if not ref:
                raise ValueError(f"Finding has no component: {key}")
            counts[severity] += 1
            fixable += bool(item.get("FixedVersion"))
            findings.append({"scope": scope, "component_ref": ref, **item})
    summary["scope"][scope] = {"packages": len(refs[scope]), "findings": len(seen), "fixable": fixable, "severity": counts}
summary["findings"] = len(findings)
summary["unique_cves"] = len({f["VulnerabilityID"] for f in findings})
summary["fixable"] = sum(s["fixable"] for s in summary["scope"].values())
summary["severity"] = {level: sum(s["severity"][level] for s in summary["scope"].values()) for level in levels}
# SBOM describes components, not the transient scanner findings (separate CVE JSON).
write("sbom.cdx.json", {"bomFormat": "CycloneDX", "specVersion": "1.5", "serialNumber": "urn:uuid:" + str(uuid.uuid4()), "version": 1,
      "metadata": {"timestamp": summary["scanned_at"], "component": {"type": "container", "name": "mtproxy", "version": image_ref, "bom-ref": root_ref, "properties": [{"name": "mtproxy:oci:image-id", "value": image_id}]}},
      "components": components,
      "dependencies": [{"ref": root_ref, "dependsOn": ["mtproxy"] + refs["runtime"]}, {"ref": "mtproxy", "dependsOn": refs["static"]}] + [{"ref": ref, "dependsOn": []} for ref in refs["runtime"] + refs["static"]]})
write("cve.json", {"schema_version": 1, "summary": summary, "findings": findings})
write("summary.json", summary)
(out / "runtime-packages.lock").write_text("\n".join(sorted(ref.split(":", 1)[1] for ref in refs["runtime"])) + "\n")
(out / "static-packages.lock").write_text("\n".join(sorted(ref.split(":", 1)[1] for ref in refs["static"])) + "\n")
(out / "debian-sources.tsv").write_text("".join(f"{n}\t{v}\n" for n, v in sorted(source_specs)))
print(json.dumps(summary, indent=2))
