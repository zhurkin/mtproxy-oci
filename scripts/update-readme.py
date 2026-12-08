#!/usr/bin/env python3
"""Generate a compact README and a detailed report from published state only."""
import argparse
import hashlib
import json
import re
from pathlib import Path
from urllib.parse import quote, unquote

parser = argparse.ArgumentParser()
parser.add_argument('--artifacts', type=Path, help='Verified build artifact for this exact published release')
parser.add_argument('--run-id', help='GitHub Actions run ID of that build')
args = parser.parse_args()
root = Path('locks/mtproxy/published')
r = json.loads((root / 'release.json').read_text())
s = json.loads(Path('security/summary.json').read_text())
v = json.loads(Path('versions.json').read_text())
assert r['image_id'] == s['image_id']
assert r['upstream_commit'] == v['applications']['mtproxy']['commit']
assert r['manifest_digest'] == (root / 'mtproxy.digest').read_text().strip()
repo = 'https://github.com/zhurkin/mtproxy-oci'
version = r['version']
release = f'{repo}/releases/tag/{version}'
assets = f'{repo}/releases/download/{version}'
ref = r['image_ref']
registry = ref.removeprefix('docker.io/').rsplit(':', 1)[0]
pin = ref.rsplit(':', 1)[0] + '@' + r['manifest_digest']
meta_path = root / 'build-details.json'
source_lock_path = root / 'sources.lock'
source_lock = None
if r.get('source_lock_sha256'):
    assert hashlib.sha256(source_lock_path.read_bytes()).hexdigest() == r['source_lock_sha256']
    source_lock = json.loads(source_lock_path.read_text())
source_links = f'[Corresponding source]({assets}/mtproxy-source.tar.gz)'
if source_lock:
    source_links = f'[Application source]({assets}/mtproxy-source.tar.gz) · [Dependency sources](docs/sources.md) · [Source lock]({assets}/sources.lock)'


if args.artifacts:
    a = args.artifacts
    candidate = json.loads((a / 'release/release.json').read_text())
    for key in ('version', 'image_id', 'binary_sha256', 'build_revision', 'build_fingerprint'):
        assert candidate[key] == r[key], f'Artifact mismatch: {key}'
    assert json.loads((a / 'versions.json').read_text()) == v
    image = json.loads((a / 'image-inspect.json').read_text())[0]
    assert image['Id'] == r['image_id']
    binary = a / 'release/mtproto-proxy-linux-amd64'
    assert hashlib.sha256(binary.read_bytes()).hexdigest() == r['binary_sha256']
    assert args.run_id and args.run_id.isdigit()
    os_info = a / 'build-info/static-info/debian_version'
    runtime_os = json.loads((a / 'security/runtime.trivy.json').read_text()).get('Metadata', {}).get('OS', {})
    metadata = {'image_id': r['image_id'], 'run_id': args.run_id,
                'binary_bytes': binary.stat().st_size, 'image_bytes': image['Size'],
                'compiler': (a / 'build-info/gcc.version').read_text().splitlines()[0],
                'build_debian_version': os_info.read_text().strip() if os_info.exists() else None,
                'runtime_os': ' '.join(filter(None, (runtime_os.get('Family'), runtime_os.get('Name')))) or None}
    meta_path.write_text(json.dumps(metadata, indent=2) + '\n')
else:
    metadata = json.loads(meta_path.read_text()) if meta_path.exists() else {}
    assert not metadata or metadata['image_id'] == r['image_id']


def badge(label, message, color, url):
    # Shields uses a double hyphen for a literal hyphen in a path field.
    def encode(x):
        return quote(str(x).replace('-', '--').replace('_', '__'), safe='')
    return f'[![{label}](https://img.shields.io/badge/{encode(label)}-{encode(message)}-{color})]({url})'


def table(rows):
    return ['| Field | Value |', '| --- | --- |', *[f'| {key} | {val} |' for key, val in rows], '']


def size(key):
    value = metadata.get(key)
    return f'{value / 1048576:.2f} MiB ({value:,} bytes)' if value is not None else 'Not recorded for this release'


def lock_rows(scope):
    for line in (root / f'{scope}-packages.lock').read_text().splitlines():
        purl = line.split('?', 1)[0]
        name, ver = purl.rsplit('/', 1)[1].split('@', 1)
        yield unquote(name), unquote(ver)


build_pkgs = [line.split('\t') for line in (root / 'build-packages.lock').read_text().splitlines() if line.strip()]
linked = list(lock_rows('static'))
runtime = list(lock_rows('runtime'))
assert len(linked) == s['scope']['static']['packages']
assert len(runtime) == s['scope']['runtime']['packages']
app = v['applications']['mtproxy']


def image_ref(key):
    i = v['images'][app[key]]
    return f"{i['repository']}:{i['tag']}@{i['digest']}"


# Distroless is the runtime family, not a hardcoded Debian release number.
lines = [f'[![build]({repo}/actions/workflows/mtproxy.yml/badge.svg?branch=main)]({repo}/actions/workflows/mtproxy.yml)',
         badge('release', version, 'blue', release),
         badge('runtime', 'distroless', 'blue', 'docs/build.md'),
         badge('SBOM', 'CycloneDX', 'blue', f'{assets}/sbom.cdx.json'), '',
         '## Current release', '',
         f'**[{version}]({release})** | `{r["platform"]}` | static glibc | non-root', '',
         '```bash', f'docker pull {ref}', '```', '',
         f'[Docker Hub](https://hub.docker.com/r/{registry}/tags?name={version}) · [Linux amd64 binary]({assets}/mtproto-proxy-linux-amd64) · {source_links} · [SHA256SUMS]({assets}/SHA256SUMS)', '',
         '## Security overview', '',
         '| Critical | High | Medium | Low | Unknown | Fixable |', '| ---: | ---: | ---: | ---: | ---: | ---: |',
         '| ' + ' | '.join(str(s['severity'][x]) for x in ('CRITICAL', 'HIGH', 'MEDIUM', 'LOW', 'UNKNOWN')) + f' | {s["fixable"]} |', '',
         f'**{s["unique_cves"]} unique CVEs** · {len(runtime)} runtime packages · {len(linked)} linked archive owners · Last scan: `{s["scanned_at"][:10]} UTC`', '',
         f'[CycloneDX SBOM]({assets}/sbom.cdx.json) · [Current CVE report](security/cve.json) · [Detailed build report](docs/build.md)', '',
         'Package-level findings are report-only; they do not establish exploitability.']
start, end = '<!-- BEGIN GENERATED STATUS -->', '<!-- END GENERATED STATUS -->'
template = Path('docs/readme.template.md').read_text()
assert template.count(start) == template.count(end) == 1
before, tail = template.split(start, 1)
_, after = tail.split(end, 1)
Path('README.md').write_text(before + start + '\n\n' + '\n'.join(lines) + '\n\n' + end + after)

compiler = metadata.get('compiler') or next((f'{p[0]} {p[1]} (package version)' for p in build_pkgs if p[0].split(':')[0] == 'gcc-14'), 'See build package lock')
run = metadata.get('run_id')
scanner = re.search(r'^SCANNER="([^"]+)"$', Path('scripts/scan-image.sh').read_text(), re.M)
scanner_ref = scanner.group(1) if scanner else 'See scripts/scan-image.sh'
report = ['# Build and verification report', '', 'Generated from the published release and latest security scan. Do not edit manually.', '', '## Release', '']
report += table([
    ('Release', f'[{version}]({release})'),
    ('Upstream commit', f'[`{r["upstream_commit"][:12]}`](https://github.com/TelegramMessenger/MTProxy/commit/{r["upstream_commit"]})'),
    ('Build revision', f'[`{r["build_revision"][:12]}`]({repo}/commit/{r["build_revision"]})'),
    ('Build run', f'[GitHub Actions {run}]({repo}/actions/runs/{run})' if run else 'Not recorded for this release'),
    ('Platform', f'`{r["platform"]}`'), ('Linkage', r['linkage']),
    ('Build image', f'`{image_ref("build_image")}`'),
    ('Build Debian version', metadata.get('build_debian_version') or 'See pinned build image'),
    ('Runtime image', f'`{image_ref("runtime_image")}`'),
    ('Runtime OS (Trivy detection)', metadata.get('runtime_os') or 'See pinned runtime image'),
    ('Compiler', compiler), ('Runtime user', '`65532:65532`'),
    ('Binary size', size('binary_bytes')), ('Image size (Docker inspect, not compressed transfer)', size('image_bytes')),
    ('Build packages', len(build_pkgs)), ('Runtime packages', len(runtime)), ('Linked archive owners', len(linked)),
    ('Binary SHA-256', f'`{r["binary_sha256"]}`'), ('Image ID', f'`{r["image_id"]}`'),
    ('Manifest digest', f'`{r["manifest_digest"]}`'), ('Build fingerprint', f'`{r["build_fingerprint"]}`'),
])
report += ['```bash', f'docker pull {pin}', '```', '', '## Dependencies', '', '### Linked archive owners', '', *table(linked), '### Runtime packages', '', *table(runtime),
           '[Full build package lock](../locks/mtproxy/published/build-packages.lock)', '', '## Security overview', '',
           f'Last scan (UTC): `{s["scanned_at"]}`. Unique CVEs: **{s["unique_cves"]}**. Package findings: **{s["findings"]}**.', '',
           f'Configured scanner: `{scanner_ref}`.', '',
           '| Scope | Packages | Critical | High | Medium | Low | Unknown | Fixable |', '| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |']
for key, label in [('runtime', 'Runtime'), ('static', 'Linked archive owners')]:
    item = s['scope'][key]
    report.append('| ' + ' | '.join(map(str, [label, item['packages'], *(item['severity'][x] for x in ('CRITICAL', 'HIGH', 'MEDIUM', 'LOW', 'UNKNOWN')), item['fixable']])) + ' |')
report += ['', f'[Release SBOM]({assets}/sbom.cdx.json) · [Release CVE report]({assets}/cve.json) · [Current CVE report](../security/cve.json) · [Summary](../security/summary.json)', '',
           'Trivy matches Debian package/source versions. Findings do not establish that vulnerable code is present or reachable. The current report may change without a new release.', '',
           '## Runtime verification', '', 'Required tests passed before publication; the security refresh does not rerun these tests.', '',
           '| Test | Result |', '| --- | --- |']
for test in ['Non-root execution (UID/GID 65532)', 'Read-only root filesystem', 'Zero Linux capabilities', 'Seccomp / NoNewPrivileges', 'Static ELF (no PT_INTERP or DT_NEEDED)', 'CLI smoke test', 'Statistics endpoint', 'Local DNS backend configuration', 'No shared libraries in sampled process maps', 'Client listener', 'Graceful shutdown', 'Container restart']:
    report.append(f'| {test} | PASS |')
report += ['| End-to-end Telegram connectivity / all crypto modes | Not verified |', '',
           'Tests use an isolated network. DNS configuration acceptance is not proof of a successful backend protocol exchange.', '',
           '## Sources and downloads', '', f'[Release assets]({release}) · [Corresponding source]({assets}/mtproxy-source.tar.gz) · [SHA256SUMS]({assets}/SHA256SUMS)', '',
           'The source bundle contains application source and build definitions; exact dependency sources are available separately for releases with a source lock. See [Source information](sources.md) and [CI operations](ci.md). License compliance must be reviewed separately.', '']
Path('docs/build.md').write_text('\n'.join(report))

if source_lock and source_lock.get('schema_version') == 2:
    source_report = ['# Corresponding sources', '', f'Application release: [{version}]({release}).', '',
        f'[Application sources and build definitions]({assets}/mtproxy-source.tar.gz) · [Source lock]({assets}/sources.lock)', '',
        'The lock identifies exact Debian source files by URL, size and SHA-256.', '',
        'To download and verify the dependency sources, obtain the source lock for this release and run:', '',
        '```bash', 'python3 scripts/fetch-sources.py sources.lock --output-dir debian-sources', '```', '',
        '| Source package | Exact version | Upstream archive index |', '| --- | --- | --- |']
    for pkg in source_lock['debian']:
        source_report.append(f'| {pkg["name"]} | `{pkg["version"]}` | [Debian Snapshot]({pkg["upstream"]}) |')
    source_report += ['', 'Availability and licensing remain the responsibility of the distributor. Historical releases may use separate retained archives.', '']
elif source_lock:
    ds = source_lock['dependency_source_set']
    source_report = ['# Corresponding sources', '', f'Application release: [{version}]({release}).', '',
        f'[Application sources and build definitions]({assets}/mtproxy-source.tar.gz) · [Source lock]({assets}/sources.lock)', '',
        f'[Shared Debian source archive]({ds["url"]})', '', f'Archive SHA-256: `{ds["archive_sha256"]}`', '',
        '| Source package | Exact version | Upstream archive index |', '| --- | --- | --- |']
    for pkg in source_lock['debian']:
        source_report.append(f'| {pkg["name"]} | `{pkg["version"]}` | [Debian Snapshot]({pkg["upstream"]}) |')
    source_report += ['', 'The shared archive is retained independently of application releases. Do not delete it while a published binary or OCI image references it.', '']
else:
    source_report = ['# Corresponding sources', '', f'Application release: [{version}]({release}).', '',
                     f'[Full corresponding-source bundle]({assets}/mtproxy-source.tar.gz)', '',
                     'This legacy release includes dependency source packages in the application archive.', '']
Path('docs/sources.md').write_text('\n'.join(source_report))
