"""Rebuild the research catalogue, not the game's runtime tables."""
import csv
import json
import re
import sqlite3
from collections import defaultdict
from difflib import SequenceMatcher
from pathlib import Path
from tempfile import TemporaryDirectory

from exploration_sources import CACHE, DATA, ROOT, digest, read_rows, span_hash

BOOKS = ROOT / 'assets/books'
TABLES = ROOT / 'content/tables'
DATE = '2026-12-21'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def records(path):
    return json.loads(path.read_text())['records']


def tsv(name):
    with (DATA.parent / (name + '.tsv')).open() as stream:
        yield from csv.DictReader(stream, delimiter='\t')


def keyed(name):
    rows = list(read_rows(name + '.psv'))
    result = {r['id']: r for r in rows}
    require(len(rows) == len(result), f'duplicate {name}')
    return result


def anthology(lines):
    # First two parts use editorial subdivisions of the local English translation.
    # Ignore its footnote markers only when locating the first line.
    def normalize(s):
        return re.sub(r'\[.*?\]|[\d\s]+', '', s)[:24]

    chapters = json.loads((BOOKS / '_ibn_fadlan_chapters_raw.json').read_text())['chapters']
    prefixes = {i: normalize(s) for i, s in enumerate(lines, 1) if 381 < i < 2045}
    overrides = {47: 874, 134: 1676, 137: 1701, 149: 1773, 163: 1967}
    starts = []
    for c in chapters:
        if c['part'] == 3:
            title = c['chapterTitle']
            first = lines.index('# ' + title) + 1
            author = re.split(r' on ', title.split('. ', 1)[1])[0]
            if c['section'] == 34:
                author = '罗斯初编年史传统，题署未定'
            period = re.search(r'(?:c\. )?\d+(?:–\d+)?$', title)[0]
        else:
            author, period = (('Ibn Fadlān', '921–922') if c['part'] == 1 else
                              ('Abū Hāmid al-Gharnātī', '1130–1155'))
            prefix = normalize(c['rawBody'])
            matches = [i for i, p in prefixes.items() if p == prefix]
            first = overrides.get(c['section'])
            if first is None:
                require(len(matches) == 1, c['id'])
                first = matches[0]
        starts.append((first, c['id'], author, period, c['chapterTitle']))
    require(len(starts) == 212, 'anthology')
    for (a, key, author, period, title), (b, *_) in zip(starts, starts[1:] + [(3216,)]):
        require(a < b, key)
        yield key, a, b-1, author, period, title


def yingya(lines):
    en = json.loads((BOOKS / '_yingya_shenglan_chapters_raw.json').read_text())['chapters']
    places = json.loads((BOOKS / 'yingya-shenglan-lore.json').read_text())['places']
    heads = [i for i, s in enumerate(lines, 1) if '○' in s]
    require(len(heads) == len(places) == len(en) == 18, 'yingya')
    for a, stop, chapter, place in zip(heads, heads[1:] + [63], en, places):
        title = lines[a-1].split('○')[1].split()[0]
        require(chapter['zhHeading'].startswith(title) and place['title'].startswith(title), title)
        body = ''.join(lines[a-1:stop-1])
        yield chapter['id'], place['id'], title, a, stop-1, body.count('?'), span_hash(lines, a, stop-1)


def review_queue(db):
    """Suggest existing text to read alongside a passage. Never change hit flags."""
    corpus = {}
    buckets = defaultdict(set)
    def grams(text):
        for word in re.findall('[一-鿿]{3,}', text):
            for i in range(len(word)-2):
                yield word[i:i+3]

    for key, zh in db.execute('SELECT key,zh FROM existing_text ORDER BY key'):
        category = key.split('.')[0]
        if category not in ('ev','codex','port','city','npc','retainer','person','good','book'):
            continue
        corpus[key] = zh
        for token in grams(zh):
            buckets[token].add(key)
    suggestions = {}
    for f, start, topic, note in db.execute('SELECT file,start,topic,reading FROM readings'):
        text = topic + ' ' + note
        keys = set()
        for token in grams(text):
            if len(buckets[token]) <= 20:
                keys.update(buckets[token])
        candidates = []
        for key in sorted(keys):
            i, _, length = SequenceMatcher(None,text,corpus[key],autojunk=False).find_longest_match()
            phrase = text[i:i+length]
            if not re.fullmatch('[一-鿿]+', phrase) or phrase[0] in '的了在与有' or phrase[-1] in '的与和':
                continue
            if length >= 4 or (length == 3 and phrase in topic):
                candidates.append((key,phrase))
        suggestions[f,start] = sorted(candidates,key=lambda pair:-len(pair[1]))[:5]
    db.execute("""CREATE TABLE parallels(file TEXT, start INTEGER, key REFERENCES existing_text,
               phrase, PRIMARY KEY(file,start,key), FOREIGN KEY(file,start) REFERENCES readings)""")
    db.executemany('INSERT INTO parallels VALUES(?,?,?,?)',
                   [(f,g,k,v) for (f,g),pairs in suggestions.items() for k,v in pairs])
    db.executescript("""
    CREATE VIEW review AS
    WITH related AS (
        SELECT file,start,group_concat(DISTINCT nullif(legacy_hits,'')) AS same_group_legacy,
               group_concat(DISTINCT nullif(adaptations,'')) AS same_group_adaptations
        FROM passages GROUP BY file,start
    ), suggestions AS (
        SELECT file,start,group_concat(key||' ['||phrase||']',' / ') AS similar_text
        FROM parallels GROUP BY file,start
    ), proposals AS (
        SELECT file,first,group_concat(DISTINCT card) AS draft_cards
        FROM intersections JOIN card_evidence ON evidence_id=evidence GROUP BY file,first
    )
    SELECT * FROM unlinked JOIN context USING(file,first) JOIN related USING(file,start)
        LEFT JOIN suggestions USING(file,start) LEFT JOIN proposals USING(file,first);
    """)


def build(out):
    db = sqlite3.connect(out / 'exploration.sqlite')
    db.executescript("""
    PRAGMA foreign_keys=ON;
    CREATE TABLE sources(id TEXT PRIMARY KEY, work, author, narrator, edition, language,
        observed, written, visible INTEGER, scope, link, checked, usage, image_use);
    CREATE TABLE remote(source REFERENCES sources, kind, label, first INTEGER, last INTEGER,
        sha256, PRIMARY KEY(source,kind,label));
    CREATE TABLE evidence(id TEXT PRIMARY KEY, source REFERENCES sources, first INTEGER,
        last INTEGER, locator, voice, finding, caveat, sha256);
    CREATE TABLE anthology(id PRIMARY KEY, first INTEGER, last INTEGER, author, period, title);
    CREATE TABLE yingya(chapter PRIMARY KEY, place UNIQUE, title, first INTEGER,
        last INTEGER, uncertain INTEGER, sha256);
    CREATE TABLE blocks(file REFERENCES sources, first INTEGER, last INTEGER, kind, sha256,
        chapters, stories, places, events, PRIMARY KEY(file,first));
    CREATE TABLE anchors(file TEXT, first INTEGER, anchor, decision, PRIMARY KEY(file,first),
        FOREIGN KEY(file,first) REFERENCES blocks);
    CREATE TABLE reverse_index(book, kind, id, event, body_sha256, declared_chapters, body_hits INTEGER, spans,
        PRIMARY KEY(book,kind,id));
    CREATE TABLE readings(file REFERENCES sources, start INTEGER, stop INTEGER, topic, reading,
        PRIMARY KEY(file,start));
    CREATE TABLE passages(file TEXT, first INTEGER, start INTEGER, legacy_hits, adaptations,
        PRIMARY KEY(file,first), FOREIGN KEY(file,first) REFERENCES blocks,
        FOREIGN KEY(file,start) REFERENCES readings);
    CREATE VIEW catalogue AS SELECT b.*,r.start,r.stop,r.topic,r.reading,p.legacy_hits,p.adaptations,
        a.id AS anthology_id,a.author AS section_author,a.period FROM passages p
        JOIN blocks b USING(file,first) JOIN readings r USING(file,start)
        LEFT JOIN anthology a ON b.file='04' AND b.first BETWEEN a.first AND a.last;
    CREATE VIEW unlinked AS SELECT * FROM catalogue WHERE legacy_hits='' AND adaptations='';
    CREATE VIEW context AS SELECT file,first,lag(first) OVER w AS previous,
        lead(first) OVER w AS following FROM passages WINDOW w AS (PARTITION BY file ORDER BY first);
    CREATE VIEW intersections AS SELECT e.id AS evidence_id,b.file,b.first,b.last,b.kind
        FROM evidence e JOIN blocks b ON b.file=e.source AND e.first<=b.last AND e.last>=b.first;
    CREATE TABLE cards(id PRIMARY KEY, city, year INTEGER, actor UNIQUE, event, stakes, fiction,
        overlap, image, clue_a UNIQUE, clue_b UNIQUE, zh, en);
    CREATE TABLE card_evidence(card REFERENCES cards, evidence REFERENCES evidence, PRIMARY KEY(card,evidence));
    CREATE VIEW dated_sources AS SELECT c.id AS card, c.year, s.id AS source, s.visible,
        CASE WHEN s.visible IS NOT NULL AND c.year>=s.visible THEN 1 ELSE 0 END AS period_possible
        FROM cards c JOIN card_evidence x ON c.id=x.card JOIN evidence e ON x.evidence=e.id
        JOIN sources s ON s.id=e.source GROUP BY c.id,s.id;
    CREATE TABLE judgments(card PRIMARY KEY REFERENCES cards, record, reported, support, dispute, test);
    CREATE TABLE timelines(city PRIMARY KEY, evidence REFERENCES evidence, record, local, memory,
        transmission, connection);
    CREATE TABLE existing_text(key PRIMARY KEY, zh, en);
    CREATE VIEW dossier AS SELECT c.id AS card,c.city,c.year,c.event,e.*,s.work,s.author,s.edition,s.link,
        s.observed,s.written,s.visible,s.checked FROM cards c JOIN card_evidence x ON c.id=x.card
        JOIN evidence e ON x.evidence=e.id JOIN sources s ON e.source=s.id;
    """)
    sources = keyed('sources')
    raw = {}
    for k, r in sources.items():
        r.update(checked=DATE, usage='研究定位与原创转述，未授权导入译文', image_use='不取图，另审')
        r['visible'] = int(r['visible']) if r['visible'] else None
        db.execute('INSERT INTO sources VALUES(' + ','.join('?' * len(r)) + ')', tuple(r.values()))
        if k.isdigit():
            raw[k] = (ROOT / r['link']).read_text().splitlines()
            r['link'] = '../../' + r['link']
    for item in tsv('source_hashes'):
        name = item['filename']
        require(digest((BOOKS / name).read_bytes()) == item['file_sha256']
                and sources[name[:2]]['link'].endswith(name), name)
    db.executemany('INSERT INTO anthology VALUES(?,?,?,?,?,?)', anthology(raw['04']))
    db.executemany('INSERT INTO yingya VALUES(?,?,?,?,?,?,?)', yingya(raw['07']))
    remote = list(read_rows('remote.psv'))
    for r in remote:
        db.execute('INSERT INTO remote VALUES(?,?,?,?,?,?)', tuple(r.values()))
    evidence = keyed('evidence')
    for k, e in evidence.items():
        f = e['source']
        sha = None
        if e['first']:
            a, b = int(e['first']), int(e['last'])
            if f in raw:
                sha = span_hash(raw[f], a, b)
            else:
                row = db.execute("SELECT sha256 FROM remote WHERE source=? AND kind='excerpt' "
                                 "AND label=? AND first=? AND last=?", (f, k, a, b)).fetchone()
                require(row, k)
                sha = row[0]
        else:
            require(not e['last'] and e['locator'], k)
            e['first'] = e['last'] = None
        e['sha256'] = sha
        db.execute('INSERT INTO evidence VALUES(?,?,?,?,?,?,?,?,?)', tuple(e.values()))
    require({e['source'] for e in evidence.values()} == sources.keys(), 'unused source')
    tables = {}
    for table in ['events', 'cities']:
        tables[table] = {r['id']: r for path in (TABLES / table).glob('*.json') for r in records(path)}
    langs = {lang: json.loads((ROOT / f'content/i18n/{lang}.json').read_text()) for lang in ['zh','en']}
    db.executemany('INSERT INTO existing_text VALUES(?,?,?)',
                   [(k, v, langs['en'].get(k)) for k,v in langs['zh'].items()])
    body = {}
    for r in tsv('paragraphs'):
        f, a, b = r['file'], int(r['first']), int(r['last'])
        require(span_hash(raw[f], a, b) == r['sha256'], (f,a))
        db.execute('INSERT INTO blocks VALUES(?,?,?,?,?,?,?,?,?)',
                   (f,a,b,r['kind'],r['sha256'],r['chapters'],r['stories'],r['places'],r['events']))
        if r['kind'] == 'body':
            body[f,a] = r
    db.executemany('INSERT INTO anchors VALUES(?,?,?,?)', [tuple(r.values()) for r in tsv('anchors')])
    db.executemany('INSERT INTO reverse_index VALUES(?,?,?,?,?,?,?,?)', [tuple(r.values()) for r in tsv('index_hits')])
    groups = {}
    for f in sorted({f for f,a in body}):
        for a,b,t,n in csv.reader((DATA.parent / f'read{f}.tsv').read_text().splitlines(),delimiter='\t'):
            groups[f,int(a)] = (int(b), t, n)
            db.execute('INSERT INTO readings VALUES(?,?,?,?,?)', (f,a,b,t,n))
    for r in tsv('critical_index'):
        f,a,g = r['file'], int(r['first']), int(r['group_from'])
        block = body.pop((f,a))
        require(all(block[k] == r[k] for k in ('book','last','sha256')) and block['events']==r['legacy_hits'], (f,a))
        require(groups[f,g] == (int(r['group_to']),r['topic'],r['reading']) and g<=a<=groups[f,g][0], (f,g))
        for field in ('legacy_hits','adaptations'):
            for event in filter(None, r[field].split(',')):
                require(event in tables['events'], event)
        db.execute('INSERT INTO passages VALUES(?,?,?,?,?)', (f,a,g,r['legacy_hits'],r['adaptations']))
    require(not body, 'missing readings')
    cards = keyed('cards')
    years = {r['startDate']['year'] for r in records(TABLES/'campaign_eras.json')}
    for lang in langs:
        texts = keyed(lang)
        require(texts.keys() == cards.keys(), lang)
        for k, t in texts.items():
            require(all(t.values()) and len(t)==13 and t['actionA'] != t['actionB'], (lang,k))
            cards[k][lang] = t
    for k,c in cards.items():
        city = c['city']
        c['year'] = int(c['year'])
        event = tables['events'][c['event']]
        require(city in event['when']['cities'] and c['year'] in years, k)
        c['place'] = {lang: d[tables['cities'][city]['name']] for lang,d in langs.items()}
        c['actor'] = 'research-' + k + '-' + c['actor']
        c['clues'] = [f'clue-{k}-{suffix}' for suffix in 'ab']
        c['refs'] = c['refs'].split()
        require(c['refs'] and c['zh'].keys()==c['en'].keys(),k)
        db.execute('INSERT INTO cards VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)',
                   (k,city,c['year'],c['actor'],c['event'],c['stakes'],c['fiction'],c['overlap'],
                    c['image'],*c['clues'],*[json.dumps(c[l],ensure_ascii=False) for l in langs]))
        db.executemany('INSERT INTO card_evidence VALUES(?,?)', [(k,j) for j in c['refs']])
    require({j for c in cards.values() for j in c['refs']} == evidence.keys(), 'unused evidence')
    judgments = keyed('judgments')
    require(judgments.keys()==cards.keys(), 'missing source review')
    for k, j in judgments.items():
        require(all(j.values()), k)
        cards[k]['review'] = j
        db.execute('INSERT INTO judgments VALUES(?,?,?,?,?,?)',tuple(j.values()))
    timelines = list(read_rows('timelines.psv'))
    require({r['city'] for r in timelines} == {'zayton','aden','kilwa'}, 'local timelines')
    db.executemany('INSERT INTO timelines VALUES(?,?,?,?,?,?,?)', [tuple(r.values()) for r in timelines])
    review_queue(db)
    counts = {name: db.execute(f'SELECT COUNT(*) FROM {name}').fetchone()[0] for name in
              'sources remote blocks readings catalogue unlinked anthology yingya evidence cards card_evidence review parallels timelines judgments anchors reverse_index'.split()}
    require(counts['catalogue']==3148 and counts['unlinked']==2473 and counts['readings']==656
            and counts['blocks']==16664 and counts['review']==counts['unlinked'], counts)
    require(not db.execute("SELECT first FROM catalogue WHERE file='04' AND section_author IS NULL").fetchall(),
            'unattributed anthology passages')
    require(not db.execute("SELECT * FROM dated_sources WHERE card='bargain' AND period_possible=1").fetchall(),
            'late fleet sources cannot appear in 1405')
    require(not db.execute('PRAGMA foreign_key_check').fetchall(), 'foreign keys')
    require(not db.execute('SELECT file,start FROM readings EXCEPT SELECT file,start FROM passages').fetchall(), 'orphan readings')
    require(db.execute('PRAGMA integrity_check').fetchone()==('ok',), 'integrity')
    db.commit()
    db.row_factory = sqlite3.Row
    def rows(sql):
        return [dict(r) for r in db.execute(sql)]
    index = rows("""SELECT file,first,last,topic,reading,legacy_hits,adaptations,section_author,period
                    FROM catalogue ORDER BY file,first""")
    hints = {(r['file'],r['first']): r for r in rows(
        'SELECT file,first,previous,following,same_group_legacy,same_group_adaptations,similar_text,draft_cards FROM review')}
    for item in index:
        item.update(hints.get((item['file'], item['first']), {}))
    for name, sql in [('unlinked','SELECT * FROM review ORDER BY file,first'),
                      ('dossier','SELECT * FROM dossier'),('anthology','SELECT * FROM anthology'),('yingya','SELECT * FROM yingya'),
                      ('evidence','SELECT * FROM evidence')]:
        entries = rows(sql)
        with (out / (name+'.tsv')).open('w') as file:
            writer = csv.DictWriter(file, entries[0].keys(), delimiter='\t',lineterminator='\n')
            writer.writeheader()
            writer.writerows(entries)
    db.close()
    payload = dict(cards=cards,sources=sources,evidence=evidence,index=index,remote=remote,timelines=timelines)
    content = json.dumps(payload,ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c')
    page = (DATA/'reader.html').read_text().replace('/* ENGINE */',(DATA/'engine.js').read_text())
    (out/'index.html').write_text(page.replace('/* CATALOGUE */', content))
    (out/'cards.json').write_text(json.dumps(cards, ensure_ascii=False, indent=2)+'\n')
    hashes = {p.name:digest(p.read_bytes()) for p in sorted(out.iterdir())}
    inputs = {str(p.relative_to(ROOT)):digest(p.read_bytes()) for p in
              [*sorted(DATA.glob('*.psv')), *sorted(DATA.glob('*.js')), DATA/'reader.html',
               *sorted((ROOT/'tools/lore').glob('exploration*.py')), DATA.parent/'critical_index.tsv',
               DATA.parent/'source_hashes.tsv', DATA.parent/'anchors.tsv', DATA.parent/'index_hits.tsv', DATA.parent/'paragraphs.tsv', *sorted(DATA.parent.glob('read??.tsv')),
               *sorted(BOOKS.glob('07*ZH.txt')), BOOKS/'_ibn_fadlan_chapters_raw.json',
               BOOKS/'_yingya_shenglan_chapters_raw.json', BOOKS/'yingya-shenglan-lore.json',
               TABLES/'campaign_eras.json', *sorted((TABLES/'cities').glob('*.json')),
               *sorted((TABLES/'events').glob('*.json')), *sorted((ROOT/'content/i18n').glob('*.json'))]}
    report = dict(checked=DATE, reviewer='Codex · 机核与选段核读，待人工审校及试玩',
                  prompt='docs/library_audit/STYLE_BIBLE_2026-10-20.md#文本-prompt',
                  counts=counts, inputs=inputs, outputs=hashes)
    (out/'manifest.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print(counts)


if __name__ == '__main__':
    CACHE.mkdir(parents=True,exist_ok=True)
    with TemporaryDirectory(dir=CACHE) as tmp:
        build(Path(tmp))
        for p in Path(tmp).iterdir():
            p.replace(CACHE / p.name)
