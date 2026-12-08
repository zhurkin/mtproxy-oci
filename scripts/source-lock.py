#!/usr/bin/env python3
"""Resolve exact Debian source files using Snapshot; never fetch tarballs in resolve."""
import argparse
import hashlib
import json
import re
import sys
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen

BASE = 'https://snapshot.debian.org'
SHA1 = re.compile(r'[0-9a-f]{40}')
SHA256 = re.compile(r'[0-9a-f]{64}')
NAME = re.compile(r'[a-z0-9][a-z0-9+.-]*')
VERSION = re.compile(r'[0-9][a-zA-Z0-9.+:~\-]*')
FILENAME = re.compile(r'[a-zA-Z0-9][a-zA-Z0-9.+_~\-]*')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def get(url, limit=4 * 1024 * 1024):
    for attempt in range(4):
        try:
            req = Request(url, headers={'User-Agent': 'mtproxy-oci-source-lock/1'})
            with urlopen(req, timeout=40) as response:
                data = response.read(limit + 1)
            require(len(data) <= limit, f'Metadata too large: {url}')
            return data
        except (HTTPError, URLError, TimeoutError) as exc:
            if isinstance(exc, HTTPError) and exc.code not in (429, 500, 502, 503, 504):
                raise
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def dsc_fields(data):
    text = data.decode('utf-8')
    if text.startswith('-----BEGIN PGP SIGNED MESSAGE-----'):
        text = text.split('\n\n', 1)[1].split('\n-----BEGIN PGP SIGNATURE-----', 1)[0]
        text = '\n'.join(line[2:] if line.startswith('- ') else line for line in text.splitlines())
    fields = {}
    key = None
    for line in text.splitlines():
        if not line:
            continue
        if line.startswith((' ', '\t')):
            require(key is not None, 'Invalid DSC continuation')
            fields[key].append(line.strip())
        else:
            key, sep, value = line.partition(':')
            require(sep and key not in fields, 'Invalid or duplicate DSC field')
            fields[key] = [value.strip()] if value.strip() else []
    return fields


def resolve(name, version, reference=None):
    require(NAME.fullmatch(name) and VERSION.fullmatch(version), 'Invalid package or version')
    path = f'/package/{quote(name, safe="")}/{quote(version, safe="")}/'
    meta = json.loads(get(BASE + '/mr' + path.rstrip('/') + '/srcfiles?fileinfo=1'))
    require(meta['package'] == name and meta['version'] == version, 'Snapshot identity mismatch')
    files = {}
    seen_hashes = set()
    for item in meta['result']:
        h = item['hash']
        require(SHA1.fullmatch(h) and h not in seen_hashes, 'Invalid/duplicate Snapshot hash')
        seen_hashes.add(h)
        records = meta['fileinfo'][h]
        # A file can appear in multiple archives; all aliases must describe the same bytes.
        require(records, 'Missing file metadata')
        identities = {(r['name'], r['size']) for r in records}
        require(len(identities) == 1, 'Ambiguous source filename/size')
        filename, size = identities.pop()
        require(FILENAME.fullmatch(filename) and filename not in files, 'Invalid/duplicate filename')
        require(type(size) is int and size > 0, 'Invalid file size')
        files[filename] = dict(name=filename, size=size, sha1=h, url=BASE + '/file/' + h)
    dsc = [f for f in files.values() if f['name'].endswith('.dsc')]
    require(len(dsc) == 1, 'Expected exactly one DSC')
    dsc = dsc[0]
    raw = get(dsc['url'])
    require(len(raw) == dsc['size'] and hashlib.sha1(raw).hexdigest() == dsc['sha1'], 'DSC Snapshot checksum mismatch')
    dsc['sha256'] = hashlib.sha256(raw).hexdigest()
    fields = dsc_fields(raw)
    require(fields['Source'] == [name] and fields['Version'] == [version], 'DSC identity mismatch')
    seen = set()
    for line in fields['Checksums-Sha256']:
        h, size, filename = line.split()
        require(SHA256.fullmatch(h) and filename in files and filename != dsc['name'] and filename not in seen, 'Invalid DSC checksum entry')
        require(int(size) == files[filename]['size'], 'DSC size mismatch')
        files[filename]['sha256'] = h
        seen.add(filename)
    require(seen == set(files) - {dsc['name']}, 'Snapshot and DSC file sets differ')
    if reference:
        folder = reference / name / version
        require({p.name for p in folder.iterdir() if p.is_file()} == set(files), f'Local source file set differs: {folder}')
        for f in files.values():
            p = folder / f['name']
            with p.open('rb') as stream:
                digest = hashlib.file_digest(stream, 'sha256').hexdigest()
            require(p.stat().st_size == f['size'] and digest == f['sha256'], f'Local checksum mismatch: {p}')
    return dict(name=name, version=version, upstream=BASE + path, files=sorted(files.values(), key=lambda f: f['name']))


def load_specs(path):
    data = path.read_text()
    if data.lstrip().startswith('{'):
        specs = [(p['name'], p['version']) for p in json.loads(data)['debian']]
    else:
        specs = [tuple(line.split('\t')) for line in data.splitlines() if line]
    require(specs and all(len(s) == 2 for s in specs) and len(set(specs)) == len(specs), 'Invalid/duplicate source inventory')
    return sorted(specs)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('inventory', type=Path, help='Existing sources.lock or Debian TSV inventory')
    p.add_argument('output', type=Path, help='Output candidate JSON; use a separate file')
    p.add_argument('--reference-dir', type=Path, help='Verify against already downloaded Debian source files')
    p.add_argument('--previous-lock', type=Path, action='append', default=[], help='Compare overlapping package versions against a trusted previous lock')
    args = p.parse_args()
    require(args.output.resolve() != args.inventory.resolve(), 'Refusing to overwrite input')
    specs = load_specs(args.inventory)
    old = json.loads(args.inventory.read_text()) if args.inventory.read_text().lstrip().startswith('{') else {}
    previous = {}
    for document in [old] + [json.loads(path.read_text()) for path in args.previous_lock]:
        for package in document.get('debian', []):
            if 'files' not in package:
                continue
            key = (package['name'], package['version'])
            require(key not in previous or previous[key]['files'] == package['files'], f'Conflicting previous locks: {key}')
            previous[key] = package
    packages = []
    for name, version in specs:
        item = resolve(name, version, args.reference_dir)
        if (name, version) in previous:
            require(item['files'] == previous[name, version]['files'], f'Source identity changed for {name}={version}')
        packages.append(item)
        print(f'PASS: {name}={version}: {len(item["files"])} files', file=sys.stderr)
    result = dict(schema_version=2, source_provider='Debian Snapshot', verification='snapshot-metadata-and-dsc' + ('-and-local-sha256' if args.reference_dir else ''), debian=packages)
    temp = args.output.with_name(args.output.name + '.tmp')
    temp.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    temp.replace(args.output)
    print(f'PASS: {args.output}', file=sys.stderr)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, OSError, IndexError) as exc:
        sys.exit(f'FAIL: {exc}')
