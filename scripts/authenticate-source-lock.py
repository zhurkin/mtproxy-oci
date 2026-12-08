#!/usr/bin/env python3
"""Authenticate unseen source versions against APT's signed Sources indexes."""
import argparse
import json
import re
import subprocess
from pathlib import Path


def require(condition, message):
    if not condition:
        raise ValueError(message)


def identity(package):
    return package['name'], package['version']


def manifest(package):
    files = package['files']
    result = {f['name']: (f['sha256'], f['size']) for f in files}
    require(len(result) == len(files) and result, 'Invalid source file inventory')
    return result


def index_records(data):
    for paragraph in re.split(r'\n[ \t]*\n', data.strip()):
        fields = {}
        key = None
        for line in paragraph.splitlines():
            if line.startswith((' ', '\t')):
                require(key is not None, 'Malformed APT continuation')
                fields[key].append(line.strip())
            else:
                key, sep, value = line.partition(':')
                require(sep and key not in fields, 'Malformed APT field')
                fields[key] = [value.strip()] if value.strip() else []
        if fields:
            yield fields


def verify_index(packages, data):
    expected = {identity(p): manifest(p) for p in packages}
    found = set()
    for fields in index_records(data):
        key = (fields.get('Package', [''])[0], fields.get('Version', [''])[0])
        if key not in expected:
            continue
        actual = {}
        for line in fields['Checksums-Sha256']:
            digest, size, filename = line.split()
            require(re.fullmatch(r'[0-9a-f]{64}', digest) and filename not in actual,
                    f'Invalid APT checksum: {key}')
            actual[filename] = (digest, int(size))
        require(actual == expected[key], f'Signed APT source checksums disagree: {key}')
        found.add(key)
    require(found == set(expected), f'Exact source version missing from signed APT indexes: {sorted(set(expected) - found)}')


def signed_index(image, names):
    # The pinned Debian build environment has the archive keyring and deb822 sources.
    # Fetch indexes only. Never fetch source package bodies or bypass apt-secure.
    script = '''set -eu
    test -f /etc/apt/sources.list.d/debian.sources
    sed -i 's/^Types: deb$/Types: deb-src/' /etc/apt/sources.list.d/debian.sources
    grep -q '^Types: deb-src$' /etc/apt/sources.list.d/debian.sources
    apt-get -o APT::Update::Error-Mode=any \\
      -o Acquire::AllowInsecureRepositories=false \\
      -o Acquire::AllowDowngradeToInsecureRepositories=false update >&2
    apt-cache --only-source showsrc "$@"
    '''
    return subprocess.run(['docker', 'run', '--rm', '--user', '0:0', image,
                           '/bin/sh', '-c', script, 'apt-sources', *names],
                          check=True, text=True, stdout=subprocess.PIPE).stdout


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('lock', type=Path)
    p.add_argument('--build-image', required=True)
    p.add_argument('--previous-lock', action='append', type=Path, default=[])
    p.add_argument('--report', type=Path, required=True)
    args = p.parse_args()
    candidate = json.loads(args.lock.read_text())
    require(candidate['schema_version'] == 2, 'Expected schema 2 candidate')
    trusted = {}
    for path in args.previous_lock:
        old = json.loads(path.read_text())
        if old['schema_version'] != 2:
            continue
        for pkg in old['debian']:
            key = identity(pkg)
            files = manifest(pkg)
            require(key not in trusted or trusted[key] == files, f'Conflicting trusted locks: {key}')
            trusted[key] = files
    pending = []
    report = []
    seen = set()
    for pkg in candidate['debian']:
        key = identity(pkg)
        require(key not in seen and re.fullmatch(r'[a-z0-9][a-z0-9+.-]*', key[0]), 'Invalid package identity')
        seen.add(key)
        if key in trusted:
            require(manifest(pkg) == trusted[key], f'Trusted source checksums disagree: {key}')
            method = 'previous-verified-lock'
        else:
            pending.append(pkg)
            method = 'signed-apt-sources'
        report.append({'name': key[0], 'version': key[1], 'method': method})
    require(seen, 'Empty source lock')
    if pending:
        verify_index(pending, signed_index(args.build_image, sorted({p['name'] for p in pending})))
    args.report.write_text(json.dumps(report, indent=2) + '\n')
    print(f'PASS: Source authentication ({len(seen)-len(pending)} trusted, {len(pending)} signed APT)')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, IndexError, OSError, subprocess.CalledProcessError) as exc:
        raise SystemExit(f'FAIL: {exc}') from exc
