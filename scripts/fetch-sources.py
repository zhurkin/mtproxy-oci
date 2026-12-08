#!/usr/bin/env python3
"""Check availability or fetch and verify source files from a schema 2 lock."""
import argparse
import hashlib
import json
import re
import sys
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

BASE = 'https://snapshot.debian.org/file/'


def require(condition, message):
    if not condition:
        raise ValueError(message)


def entries(lock):
    require(lock['schema_version'] == 2, 'Expected schema 2 source lock')
    seen = set()
    for pkg in lock['debian']:
        name, version = pkg['name'], pkg['version']
        require(re.fullmatch(r'[a-z0-9][a-z0-9+.-]*', name) and
                re.fullmatch(r'[0-9][a-zA-Z0-9.+:~\-]*', version), 'Invalid package identity')
        for f in pkg['files']:
            require(re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9.+_~\-]*', f['name']), 'Invalid filename')
            require(re.fullmatch(r'[a-f0-9]{40}', f['sha1']) and f['url'] == BASE + f['sha1'], 'Invalid Snapshot URL')
            require(re.fullmatch(r'[a-f0-9]{64}', f['sha256']) and type(f['size']) is int and f['size'] > 0, 'Invalid digest or size')
            path = Path(name) / version / f['name']
            require(path not in seen, f'Duplicate file: {path}')
            seen.add(path)
            yield path, f
    require(seen, 'Empty source lock')


def retry(action):
    for attempt in range(4):
        try:
            return action()
        except (HTTPError, URLError, TimeoutError) as exc:
            if isinstance(exc, HTTPError) and exc.code not in (429, 500, 502, 503, 504):
                raise
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def probe(f):
    # Do not read the file body. A range request also works if HEAD is unsupported.
    def action():
        req = Request(f['url'], headers={'Range': 'bytes=0-0', 'Accept-Encoding': 'identity'})
        with urlopen(req, timeout=40) as response:
            if response.status == 206:
                require(response.headers.get('Content-Range') == f'bytes 0-0/{f["size"]}', 'Unexpected Content-Range')
            else:
                require(response.status == 200 and response.headers.get('Content-Length') == str(f['size']), 'Unexpected source size')
    retry(action)


def fetch(path, f):
    def valid(p):
        if not p.is_file() or p.stat().st_size != f['size']:
            return False
        with p.open('rb') as stream:
            return hashlib.file_digest(stream, 'sha256').hexdigest() == f['sha256']
    if path.exists():
        require(valid(path), f'Existing file has wrong SHA-256: {path}')
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + '.part')
    def action():
        with urlopen(Request(f['url'], headers={'Accept-Encoding': 'identity'}), timeout=60) as response, tmp.open('wb') as out:
            total = 0
            while chunk := response.read(1024 * 1024):
                total += len(chunk)
                require(total <= f['size'], 'Source file exceeds locked size')
                out.write(chunk)
        require(valid(tmp), f'SHA-256 mismatch: {path}')
        tmp.replace(path)
    try:
        retry(action)
    finally:
        tmp.unlink(missing_ok=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('lock', type=Path)
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument('--check-only', action='store_true')
    group.add_argument('--output-dir', type=Path)
    args = p.parse_args()
    for path, f in list(entries(json.loads(args.lock.read_text()))):
        if args.check_only:
            probe(f)
        else:
            fetch(args.output_dir / path, f)
        print(f'PASS: {path}')
    print('PASS: Source availability (not payload hash verification)' if args.check_only else 'PASS: Source SHA-256 verification')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, OSError, IndexError) as exc:
        sys.exit(f'FAIL: {exc}')
