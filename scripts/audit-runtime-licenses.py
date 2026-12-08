#!/usr/bin/env python3
"""Collect copyright notices from the actual runtime image without executing it."""
import argparse
import json
import re
import subprocess
from pathlib import Path
from urllib.parse import unquote


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('container')
    p.add_argument('inventory', type=Path)
    p.add_argument('output', type=Path)
    args = p.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    result = []
    for line in args.inventory.read_text().splitlines():
        if not line:
            continue
        match = re.fullmatch(r'pkg:deb/debian/([a-z0-9][a-z0-9+.-]*)@([^?]+)\?.+', line)
        if not match:
            raise SystemExit(f'FAIL: Unexpected runtime PURL: {line}')
        package, version = match.group(1), unquote(match.group(2))
        path = f'/usr/share/doc/{package}/copyright'
        dest = args.output / f'{package}.copyright'
        cp = subprocess.run(['docker', 'cp', '-L', f'{args.container}:{path}', str(dest)],
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        if cp.returncode and not any(s in cp.stderr.lower() for s in ('could not find the file', 'no such file or directory')):
            raise SystemExit(f'FAIL: docker cp {path}: {cp.stderr.strip()}')
        present = cp.returncode == 0 and dest.is_file() and dest.stat().st_size > 0
        if not present:
            dest.unlink(missing_ok=True)
        result.append({'package': package, 'version': version, 'path': path, 'present': present})
        print(f'{"PASS" if present else "REVIEW"}: Runtime copyright {package}={version}')
    if not result:
        raise SystemExit('FAIL: Empty runtime package inventory')
    (args.output / 'inventory.json').write_text(json.dumps(result, indent=2) + '\n')
    missing = [item['package'] for item in result if not item['present']]
    if missing:
        print('REVIEW: Runtime notices absent from image: ' + ', '.join(missing))
    else:
        print('PASS: Runtime copyright files present for all inventoried packages')


if __name__ == '__main__':
    main()
