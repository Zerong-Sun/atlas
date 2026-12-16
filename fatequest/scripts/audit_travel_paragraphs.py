#!/usr/bin/env python3
"""Internal concordance for the four local travel corpora. No text export."""
import csv
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'assets/books'
OUT = ROOT / 'docs/research'
INDEX = ROOT / 'docs/edition/index.json'
BOOKS = {'marco-polo': (1, 2), 'ibn-battuta': (3,), 'ibn-fadlan': (4,), 'ibn-jubayr': (5,)}
N = 8


def digest(text):
    return hashlib.sha256(text.encode('utf-8')).hexdigest()


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def write(filename, fields, rows):
    with (OUT / filename).open('w', encoding='utf-8', newline='') as fp:
        out = csv.writer(fp, delimiter='\t', lineterminator='\n')
        out.writerow(fields.split())
        out.writerows(rows)


def tokens(text):
    # Ignore footnote numbers and punctuation, rejoin line-wrapped words.
    return re.findall(r'[^\W\d_]+', re.sub(r'(\w)-\n(\w)', r'\1\2', text).casefold())


def grams(words):
    return zip(*(words[i:] for i in range(N)))


def ranges(volume, lines):
    """Classify nonblank source lines independently of generated chapter JSON."""
    state = 'front'
    section = ''
    title = False
    in_figure = False
    for n, line in enumerate(lines, 1):
        x = line.strip()
        if not x:
            continue
        if volume <= 2:
            if n < (12476 if volume == 1 else 1375):
                kind = 'front'
            elif n >= (37197 if volume == 1 else 26960):
                kind = 'back'
                section = ''
            elif in_figure or x.startswith('[Illustration'):
                in_figure = ']' not in x
                kind = 'figure'
            elif re.match(r'^CHAPTER [IVXLCDM]+\.', x):
                section = str(n)
                title = True
                state = 'body'
                kind = 'heading'
            elif x == 'PROLOGUE.':
                section, kind, state = str(n), 'heading', 'body'
            elif re.match(r'^(BOOK |PART [IVX]+\.)', x) or n == 12476 and volume == 1:
                state = kind = 'heading'
                section = str(n)
            elif title:
                kind = 'heading'
                title = n < len(lines) and bool(lines[n].strip())
            elif re.match(r'^NOTE \d+|^\[\d+\] ', x):
                state = kind = 'note'
            else:
                kind = state
        elif volume == 3:
            if x.startswith('# Chapter '):
                section, state = str(n), 'heading'
            if x.startswith('CHAPTER '):
                title = True
                state = 'heading'
            elif x == 'APPENDIX.':
                state = 'appendix'
            elif n > 300 and re.match(r'^1\s', x):
                state = 'note'
            elif title and not x.startswith('-'):
                title = False
                kind = 'heading'
                state = 'body'
                yield n, kind, section
                continue
            kind = state
        elif volume == 4:
            if x.startswith('# '):
                section = str(n)
            if n < 381:
                kind = 'front'
            elif n >= 3215:
                kind = 'back'
            elif x.startswith('# ') or n < len(lines) and lines[n].startswith('---'):
                kind = 'heading'
            elif n >= 2045 and (n == int(section) + 3 or n == 2050):
                kind = 'editor'
            elif n >= 2045 and re.search(r'^[^()]{1,50}\((?:18|19|20)\d\d[^)]*\)[,.:]', x):
                kind = 'citation'
            else:
                kind = 'body'
        else:
            if x.startswith('# '):
                section = str(n)
            if n < 412:
                kind = 'front'
            elif n >= 2667:
                kind = 'back'
            elif n >= 2290:
                kind = 'note'
            elif x.startswith('* '):
                kind = 'note'
            elif (x.startswith(('# ', 'Recollections of ', 'A note on ', 'An account of the city of ',
                                'A description of ')) and len(x) < 120) or (x.startswith('[') and x.endswith(']')):
                kind = 'heading'
            else:
                kind = 'body'
        if re.fullmatch(r'[=#\-–—]{3,}', x):
            kind = 'rule'
        yield n, kind, section


def paragraphs(volume, lines):
    last, start, current = 0, 0, None
    for n, kind, section in ranges(volume, lines):
        if last + 1 != n or current != (kind, section):
            if current:
                yield start, last, *current
            start, current = n, (kind, section)
        last = n
    if current:
        yield start, last, *current


def compact(items):
    return ','.join(sorted(items))


def audit(book, volumes, event_map):
    stem = 'marco' if book == 'marco-polo' else book.replace('-', '_')
    chapters = read(SRC / f'_{stem}_chapters_raw.json')['chapters']
    lore = read(SRC / f'{book}-lore.json')
    refs = {}
    lookup = defaultdict(list)
    anchors = defaultdict(set)
    header_ids = {}
    if book == "ibn-jubayr":
        source, = SRC.glob("05_*.txt")
        assert hashlib.sha256(source.read_bytes()).hexdigest() == lore["meta"]["sourceSha256"]
        section = -1
        for n, line in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
            if line.startswith(("# The Chronicle", "# The Month of ")):
                section += 1
            if line.strip() and 0 <= section and n < 2290:
                header_ids[n] = f"jubayr-m{section:03d}"
        assert section + 1 == len(chapters)

    for group, records in [('chapter', chapters), ('story', lore['stories']), ('place', lore['places'])]:
        for item in records:
            key = group, item['id']
            text = item['rawBody' if group == 'chapter' else 'body']
            src = item.get('source', {})
            ids = src.get('chapterIds') or [src.get('chapterId', '')]
            assert key not in refs, key
            refs[key] = (digest(text), compact(ids))
            if src.get('bodyKind') == 'editorial_summary':
                assert src['sourceFile'] == source.name
                assert set(ids) == {header_ids[n] for n in src['lineNumbers']}, key
                for n in src['lineNumbers']:
                    anchors['05', n].add(key)
                continue
            for gram in set(grams(tokens(text))):
                lookup[gram].append(key)
    # A repeated phrase in this corpus cannot establish a unique source location.
    found = {True: Counter(), False: Counter()}
    blocks = []
    for vol in volumes:
        path, = SRC.glob(f'{vol:02}_*.txt')
        lines = path.read_text(encoding='utf-8').splitlines()
        spans = list(paragraphs(vol, lines))
        assert sum(b - a + 1 for a, b, *_ in spans) == sum(bool(x.strip()) for x in lines)
        for a, b, kind, section in spans:
            text = '\n'.join(lines[a - 1:b])
            words = tokens(text)
            found[kind == 'body'].update(g for g in grams(words) if g in lookup)
            blocks.append((f'{vol:02}', a, b, kind, section, digest(text), words))
    hits = defaultdict(list)
    matched = []
    for vol, a, b, kind, section, sha, words in blocks:
        keys = defaultdict(set)
        positions = defaultdict(set)
        for i, gram in enumerate(grams(words)):
            if found[kind == 'body'][gram] != 1:
                continue
            for group, code in lookup[gram]:
                keys[group].add(code)
                positions[group].update(range(i, i + N))
        explicit = anchors.get((vol, a), set())
        for group, code in explicit:
            assert kind == 'body' and a == b, (vol, a, kind)
            keys[group].add(code)
        for group, codes in keys.items():
            for code in codes:
                hits[group, code].append((f'{vol}:{a}-{b}', kind))
        stages = [len(positions[g]) for g in ('chapter', 'story', 'place')]
        events = [event_map[x] for x in keys['story'] if x in event_map]
        flag = ''
        if kind == 'body':
            if explicit and events:
                flag = 'anchored'
            elif len(words) < N:
                flag = 'short'
            elif not keys['chapter']:
                flag = 'no_chapter_hit'
            elif not events:
                flag = 'place_only' if keys['place'] else 'no_story_hit'
            elif stages[1] < len(words):
                flag = 'partial'
            else:
                flag = 'matched'
        matched.append([book, vol, a, b, kind, section, sha, len(words), *stages,
                        compact(keys['chapter']), compact(keys['story']), compact(keys['place']),
                        compact(events), flag])
    index = []
    for (group, code), (sha, chapters) in refs.items():
        spans = hits[group, code]
        index.append([book, group, code, event_map.get(code, '') if group == 'story' else '',
                      sha, chapters, sum(k == 'body' for _, k in spans),
                      ','.join(f'{loc}/{k}' for loc, k in spans)])
    return matched, index


def main():
    OUT.mkdir(exist_ok=True)
    events = read(INDEX)
    rows, refs = [], []
    results = []
    for book, volumes in BOOKS.items():
        ids = {code: event for name, code, _, event, *_ in events if name == book}
        data, idx = audit(book, volumes, ids)
        assert {r[2] for r in idx if r[1] == 'story'} == set(ids)
        chapter_ids = {r[2] for r in idx if r[1] == 'chapter'}
        assert all(set(r[5].split(',')) <= chapter_ids for r in idx if r[5])
        assert all(r[7] for r in idx if r[1] == 'story'), book
        rows.extend(data)
        refs.extend(idx)
        totals = Counter(r[-1] for r in data if r[4] == 'body')
        summary = [book, len(data), sum(totals.values()), len(ids),
                   *[totals[k] for k in ['matched','anchored','partial','place_only','no_story_hit','no_chapter_hit','short']]]
        print(*summary)
        results.append(summary)
    assert len(events) == sum(r[3] for r in results)
    write('paragraphs.tsv', 'book file first last kind section_line sha256 words chapter_words story_words place_words chapters stories places events status', rows)
    write('paragraph_todo.tsv', 'file first last section_line status chapters events',
          ([r[1], r[2], r[3], r[5], r[-1], r[11], r[14]] for r in rows if r[-1] and r[-1] not in ('matched', 'anchored')))
    write('index_hits.tsv', 'book group id event body_sha256 declared_chapters body_hits spans', refs)
    write('paragraph_counts.tsv', 'book blocks body stories matched anchored partial place_only no_story_hit no_chapter_hit short', results)
    write('source_hashes.tsv', 'filename file_sha256', ([f.name, hashlib.sha256(f.read_bytes()).hexdigest()]
          for f in sorted(SRC.glob('0[1-5]_*.txt'))))


if __name__ == '__main__':
    main()
