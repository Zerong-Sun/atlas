"""Compile authored five-city arcs. Run from fatequest, then story.mjs stamp zh and build."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check', action='store_true', help='compare the original arcs with the game without writing files')
args = parser.parse_args()

source = Path('docs/campaign')
tables = Path('content/tables')
unit = Path('content/story/voyages')

def read(path):
    return json.loads(path.read_text())

def save(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n')

cities = {x['id']:x for p in (tables/'cities').glob('*.json') for x in read(p)['records']}
roads = {frozenset([r['from'],r['to']]):r['id'] for r in read(tables/'routes.json')['records'] if r['reverse']}
languages = ['zh','en']
names = [read(Path('content/i18n')/(lang+'.json')) for lang in languages]
events = []
text = {}
toc = ['# 五城故事路线','', '到首城找表中第一幕。接下故事后，可在行囊查看目的地。第三列为编辑用的分支提示，含剧透。', '', '|第一幕|依次经过|第一处选择|第四城的两组选择|','|---|---|---|---|']
groups = {}
for line in (source/'routes.txt').read_text().splitlines():
    parts = line.split()
    if len(parts)==1:
        group = parts[0]
        groups[group] = []
    elif parts:
        assert len(set(parts)) == len(parts) == 5
        groups[group].append(parts)

def emit(key, pair):
    assert key not in text
    text[key] = pair
    return key

def effect(op, value, **more):
    return dict(op=op,value=value,reason='voyage',**more)

def parse(row, size):
    # Keep authored paragraphs in one physical PSV row per scene.
    columns = [part.strip().replace(r'\n', '\n') for part in row.split('|')]
    assert len(columns)==size*2 and all(columns), (size,row)
    return list(zip(columns[:size],columns[size:]))

def compile_arc(stem,path,lines):
    rows = [parse(line,n) for line,n in zip(lines,[6,4,4,4,4,6,6,7,7])]
    assert len({row[0][0] for row in rows})==9, stem
    opening = rows[0]
    toc.append('|'+opening[0][0]+'|'+' → '.join(names[0][cities[c]['name']] for c in path)+'|'+' / '.join(x[0] for x in opening[2:4])+'|'+'；'.join(' / '.join(x[0] for x in r[2:4])for r in rows[5:7])+'|')
    nodes={'1':opening}
    for i,branch in enumerate('ab'):
        for stage in (2,3,4):
            nodes[str(stage)+branch] = rows[2*stage-3+i]
        end = rows[7+i]
        for j,side in enumerate('cd'):
            # A legacy shared title remains valid. A slash between two titles
            # names the two distinct final actions without changing save IDs.
            titles = [item.split(' / ') for item in end[0]]
            assert len(titles[0]) == len(titles[1]) in (1, 2), (stem, end[0])
            heading = tuple(parts[j % len(parts)] for parts in titles)
            nodes['5'+branch+side]=[heading,end[1+j],end[3+j],end[5+j]]
    for step,row in nodes.items():
        stage = int(step[0])
        city = path[stage-1]
        code = stem+'-'+step
        key = 'ev.voyage.'+code.replace('-','_')
        when = {'cities':[city]}
        if stage>1:
            when['flags']=['fl-voyage-'+code]
        title = row[0]
        if stage==1:
            title = ('远行 · '+title[0], 'Voyage · '+title[1])
        choices=[]
        count=(len(row)-2)//2
        for i in range(count):
            label,result=row[2+i],row[2+count+i]
            effects=[]
            if stage<5:
                target = str(stage+1)+step[1:]+({1:'ab',4:'cd'}[stage][i] if count==2 else '')
                dest = path[stage]
                route = roads[frozenset((city,dest))]
                effects=[effect('flag','fl-voyage-'+stem+'-'+target),effect('reveal_city',dest,level=1),effect('reveal_route',route,level=1)]
                task = (f'first.east5.{target}.todo' if stem == 'east5'
                        else f'ui.track.task.{stem}.{target}')
                result = [r+'\n\n'+names[n][cities[dest]['name']]+' · '+names[n][task]
                          + ('　' if n == 0 else '  ') + '→ '+nodes[target][0][n]
                          for n,r in enumerate(result)]
            else:
                effects=[effect('reputation',1,scope='city',id=city)]
            choices.append(dict(label=emit(key+'.act'+str(i),label),resultText=emit(key+'.after'+str(i),result),effects=effects))
        events.append(dict(id='ev-voyage-'+code,kind='site',once=True,when=when,title=emit(key+'.title',title),body=emit(key+'.body',row[1]),choices=choices,lore={'origin':'authored'}))

for group,paths in groups.items():
    lines = (source/(group+'.psv')).read_text().splitlines()
    assert len(lines)==len(paths)*9,(group,len(lines))
    for i,path in enumerate(paths):
        compile_arc(group+str(i+1),path,lines[i*9:i*9+9])
# The original campaign owns only voyages.json. Ports and their crossovers
# into older cities are maintained separately, including their site ordering.
ports = {c['id'] for c in read(tables/'cities/ports.json')['records']}
assert {ev['when']['cities'][0] for ev in events} == cities.keys() - ports
if args.check:
    # Check before any writes. A change made only in voyages/*.md would be
    # silently replaced the next time the campaign is compiled.
    stale = [lang + ':' + key for key, pair in text.items()
             for n, lang in enumerate(languages) if names[n].get(key) != pair[n]]
    if events != read(tables/'events/voyages.json')['records']:
        stale.append('content/tables/events/voyages.json')
    if (source/'index.md').read_text() != '\n'.join(toc)+'\n':
        stale.append('docs/campaign/index.md')
    if stale:
        raise SystemExit('Campaign source and game differ. Check docs/campaign/format.md\n' + '\n'.join(stale))
    print(len(events), 'scenes,', len(text), 'bilingual entries and campaign index match')
    raise SystemExit(0)
owned = {e['id'] for e in read(tables/'events/voyages.json')['records']} | {e['id'] for e in events}
for file in (tables/'cities').glob('*.json'):
    data=read(file)
    changed = False
    for c in data['records']:
        sites = c['sites']
        new = [e['id'] for e in events if c['id'] in e['when']['cities']]
        if [s for s in sites if s in owned] == new:
            continue
        pos = next((i for i, s in enumerate(sites) if s in owned), 1)
        other = [s for s in sites if s not in owned]
        c['sites'] = other[:pos] + new + other[pos:]
        changed = True
    if changed:
        save(file,data)
save(tables/'events/voyages.json',dict(contentVersion=1,table='events',records=events))
unit.mkdir(parents=True, exist_ok=True)
for n,lang in enumerate(languages):
    meta = 'role: source' if lang=='en' else 'source: en\nsource_rev: pending'
    header = f'---\nunit: voyages\nlang: {lang}\n{meta}\nstatus: {"translated" if lang == "zh" else "draft"}\n---\n\n'
    (unit/(lang+'.md')).write_text(header+'\n\n'.join('## '+k+'\n\n'+pair[n] for k,pair in text.items())+'\n')
(source/'index.md').write_text('\n'.join(toc)+'\n')
print(len(events),'scenes in',len(events)//11,'voyages')
