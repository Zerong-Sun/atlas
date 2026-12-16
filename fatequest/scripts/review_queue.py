"""Group source audit misses for editorial review without republishing underlying text."""
import csv, hashlib
from pathlib import Path
from collections import Counter
base = Path(__file__).resolve().parents[1]
out = base/'docs/research'
def rows(file):
    with (out/file).open() as src:
        yield from csv.DictReader(src,delimiter='\t')
anchors = {(r['file'],r['first']):r for r in rows('anchors.tsv')}
files = {r['filename'][:2]: base/'assets/books'/r['filename'] for r in rows('source_hashes.tsv')}
for r in rows('source_hashes.tsv'):
    assert hashlib.sha256(files[r['filename'][:2]].read_bytes()).hexdigest()==r['file_sha256']
data = {code:p.read_text().splitlines() for code,p in files.items()}
audit = list(rows('paragraphs.tsv'))
assert set(anchors) == {(r['file'],r['first']) for r in audit if r['status']=='no_chapter_hit'}
for a,b in [(1789,1791),(1795,1797),(1928,1930)]:
    assert data['04'][a-1]==data['04'][b-1]
counts=Counter()
with (out/'review_queue.tsv').open('w') as f:
    writer=csv.writer(f,delimiter='\t',lineterminator='\n')
    writer.writerow(['file','first','last','task','context','events','source_sha256'])
    for i,r in enumerate(audit):
        code=r['file']
        if r['kind']!='body' or r['status'] in ('matched','anchored','no_chapter_hit'): continue
        task={'short':'上下句连读','partial':'对照未收尾段','place_only':'地点内找事件','no_story_hit':'查新情节'}[r['status']]
        anchor=r['chapters']
        if r['status']=='short':
            text=data[code][int(r['first'])-1].strip()
            if code=='05' and text.startswith('May God'):task='祝祷与月题核读'
            if code=='04':task='核明发话者'
            if code=='03':task='核诗句与引文'
            a=next((x for x in reversed(audit[:i]) if x['file']==code and x['kind']=='body' and x['status']!='short'),None)
            b=next((x for x in audit[i+1:] if x['file']==code and x['kind']=='body' and x['status']!='short'),None)
            anchor='前后参照 '+(a['last'] if a else '卷首')+'–'+(b['first'] if b else '卷末')
        counts[task]+=1
        writer.writerow([code,r['first'],r['last'],task,anchor,r['events'],r['sha256']])
print(sum(counts.values()),counts)
