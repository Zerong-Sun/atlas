"""Compile grouped readings and bilingual playable adaptations. Run in fatequest/."""
import csv
import hashlib
import json
from collections import defaultdict
from pathlib import Path

root = Path('docs/research')
tables = Path('content/tables')
story = Path('content/story/supplement')
story.mkdir(exist_ok=True)

def dump(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')

def read(name):
    return (root / name).read_text().splitlines()

for item in read('source_hashes.tsv')[1:]:
    name, expected = item.split('\t')
    assert hashlib.sha256((Path('assets/books') / name).read_bytes()).hexdigest() == expected, name

groups = defaultdict(list)
scenes = {}
by_city = defaultdict(list)
for f in ('01','02','03','04','05'):
    for line in read('read'+f+'.tsv'):
        a,b,topic,note = line.split('\t')
        assert topic and note and int(a) <= int(b), line
        groups[f].append((int(a),int(b),topic,note))
    for line in read('new'+f+'.psv'):
        a,b,city,*words = line.split('|')
        assert len(words)==12 and all(words) and int(a)<=int(b), line
        eid = 'ev-leaf-'+f+'-'+a
        assert eid not in scenes, eid
        scenes[eid] = (f,int(a),int(b),city,words)
        by_city[city].append(eid)

refs = {}
index = ['book\tfile\tfirst\tlast\tsha256\tgroup_from\tgroup_to\ttopic\treading\tlegacy_hits\tadaptations']
used = set()
for r in csv.DictReader(read('paragraphs.tsv'),delimiter='\t'):
    if r['kind']!='body':
        continue
    f,a,b = r['file'],int(r['first']),int(r['last'])
    matches = [g for g in groups[f] if g[0]<=a<=g[1]]
    if len(matches)!=1:
        raise ValueError((f,a,matches))
    group = matches[0]
    used.add((f,group))
    hits = [i for i,(file,start,end,_,_) in scenes.items() if file==f and start<=b and end>=a]
    for eid in hits:
        refs.setdefault(eid,dict(book=r['book'],sourceFile=f,first=scenes[eid][1],last=scenes[eid][2]))
    index.append('\t'.join(map(str,[r['book'],f,a,b,r['sha256'],*group,r['events'],','.join(hits)])))
assert len(used)==sum(map(len,groups.values())), [(f,g[:2]) for f in groups for g in groups[f] if (f,g) not in used]
assert refs.keys()==scenes.keys(),scenes.keys()-refs.keys()
(root/'critical_index.tsv').write_text('\n'.join(index)+'\n')

cities = {p:json.loads(p.read_text()) for p in (tables/'cities').glob('*.json')}
names = json.loads(Path('content/i18n/zh.json').read_text())
labels = {c['id']:names[c['name']] for t in cities.values() for c in t['records']}
assert by_city.keys() <= labels.keys(), by_city.keys()-labels.keys()
for p,t in cities.items():
    for c in t['records']:
        c['sites'] = [i for i in c['sites'] if not i.startswith('ev-leaf-')] + by_city.get(c['id'],[])
    dump(p,t)

records = []
text = {'zh':{},'en':{}}
inventory = ['# 城市增补场景','',f'{len(scenes)} 场，分布在 {len(by_city)} 城。每城从上到下依次解锁。城市是游戏入口，故事实际地点见场景和考据笔记。','',
             '|探索入口|标题|卷号及行号|事件|','|---|---|---|---|']
for city,ids in sorted(by_city.items()):
    for j,eid in enumerate(ids):
        f,a,b,_,words = scenes[eid]
        inventory.append(f'|{labels[city]}|{words[0]}|{f} · {a}–{b}|{eid}|')
        prefix = f'ev.leaf.{f}_{a}.'
        when = dict(cities=[city])
        if j:
            when['flags'] = [ids[j-1].replace('ev-','fl-')]
        choices = []
        for n in range(2):
            k = prefix+'c'+str(n)
            flag = eid.replace('ev-','fl-')
            effects = [dict(op='flag',value=v,reason='encounter') for v in (flag,flag+'-'+str(n))]
            choices.append(dict(label=k,resultText=k+'.end',effects=effects))
        records.append(dict(id=eid,kind='site',when=when,once=True,title=prefix+'title',body=prefix+'body',
                            choices=choices,lore=dict(origin='hybrid',ref=refs[eid])))
        for lang,offset in [('zh',0),('en',6)]:
            for pos,key in enumerate(['title','body','c0','c0.end','c1','c1.end']):
                value = words[offset+pos]
                if key.endswith('.end') and j+1<len(ids):
                    title = scenes[ids[j+1]][4][offset]
                    value += ('\n\n城里还有一处可去「'+title+'」。' if lang=='zh' else '\n\nAlso in town — '+title+'.')
                text[lang][prefix+key] = value

dump(tables/'events/supplement.json',dict(contentVersion=1,table='events',records=records))
(root/'supplement.md').write_text('\n'.join(inventory)+'\n')
for lang,entries in text.items():
    meta = 'role: source' if lang=='en' else 'source: en\nsource_rev: pending'
    header = f'---\nunit: supplement\nlang: {lang}\n{meta}\nstatus: draft\n---\n\n'
    (story/(lang+'.md')).write_text(header+'\n\n'.join('## '+k+'\n\n'+v for k,v in entries.items())+'\n')
print(len(index)-1,'paragraphs',len(used),'groups',len(records),'encounters',len(by_city),'cities')
