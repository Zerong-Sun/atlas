"""Build a line manifest for the six remote texts. No source text in the output."""
import csv
import hashlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / 'docs/research/exploration'
CACHE = ROOT / 'build/exploration'
PATTERNS = {
    # Regex for section headings, final content line, decoding is handled below.
    'rub': (r'^<a name="([^"]+)"', 627),
    'fei': (r'^○(.+)', 542),
    'gong': (r'<h[23] id="([^"]+)"', 1114),
    'ma': (r'<h3>\s*\ufeff?([^<]+)', 238),
    'ma1': (r'<h3>\s*\ufeff?([^<]+)', 252),
    'cla': (r'<h4><a name="([^"]+)"', 208),
}


def read_rows(name):
    with (DATA / name).open(encoding='utf8') as stream:
        for row in csv.DictReader(stream, delimiter='|'):
            if None in row or None in row.values():
                raise ValueError((name, row))
            yield row


def digest(data):
    return hashlib.sha256(data).hexdigest()


def span_hash(lines, first, last):
    if not 1 <= first <= last <= len(lines):
        raise ValueError((first, last, len(lines)))
    return digest('\n'.join(lines[first-1:last]).encode())


def extract(fetch):
    CACHE.mkdir(parents=True, exist_ok=True)
    sources = {r['id']: r for r in read_rows('sources.psv')}
    evidence = list(read_rows('evidence.psv'))
    rows = ['source|kind|label|first|last|sha256']
    for key, (pattern, end) in PATTERNS.items():
        path = CACHE / key
        if fetch:
            data = subprocess.check_output(['curl', '-fsSL', '--max-time', '60', '--retry', '2',
                                            sources[key]['link']])
            path.write_bytes(data)
        lines = path.read_text(encoding='utf-16' if key == 'cla' else 'utf8').splitlines()
        starts = [(i, m[1].strip()) for i, line in enumerate(lines, 1)
                  if (m := re.search(pattern, line))]
        if not starts or starts[-1][0] >= end:
            raise ValueError(f'Check section boundaries for {key}')
        spans = [('section', name, i, j-1)
                 for (i, name), (j, _) in zip(starts, starts[1:] + [(end+1, '')])]
        spans += [('excerpt', r['id'], int(r['first']), int(r['last']))
                  for r in evidence if r['source'] == key]
        for kind, title, a, b in spans:
            rows.append(f'{key}|{kind}|{title}|{a}|{b}|{span_hash(lines,a,b)}')
    return '\n'.join(rows) + '\n'


if __name__ == '__main__':
    result = extract('--cached' not in sys.argv)
    if '--candidate' in sys.argv:
        (CACHE / 'remote.psv').write_text(result)
    elif result != (DATA / 'remote.psv').read_text():
        raise SystemExit('Remote spans changed. Use --cached --candidate and review diff.')
    print(len(result.splitlines())-1, 'spans')
