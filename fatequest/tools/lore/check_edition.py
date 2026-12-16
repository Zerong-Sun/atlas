"""Audit the active campaign against the editor's story index. Run from fatequest."""
import json
from pathlib import Path
from collections import Counter

def read(path):
    return json.loads(Path(path).read_text())

def table(name):
    return {row['id']: row for path in Path('content/tables', name).glob('*.json')
            for row in read(path)['records']}

cities = table('cities')
events = table('events')
zh = read('content/i18n/zh.json')
index = read('docs/edition/index.json')
books = ['marco-polo', 'ibn-battuta', 'ibn-fadlan', 'ibn-jubayr']
expected = Counter((book, story['id']) for book in books
                   for story in read('assets/books/' + book + '-lore.json')['stories'])
assert Counter((row[0], row[1]) for row in index) == expected
assert len(set(row[3] for row in index)) == len(index)
for book, story, city, event, title in index:
    scene = events[event]
    assert event in cities[city]['sites'] and scene['when']['cities'] == [city], event
    assert scene['lore']['storyId'] == story and scene['lore']['ref']['book'] == book, event
    assert zh[scene['title']] == title, event
for lang in ['zh', 'en']:
    strings = read('content/i18n/' + lang + '.json')
    for event, scene in events.items():
        labels = [strings[ch['label']] for ch in scene['choices']]
        assert len(set(labels)) == len(labels), (lang, event, labels)
        assert strings[scene['body']].strip(), event

out = ['# 城市与人物索引', '',
       '进城时选「去看看」可直接进入一场当地事件。已进过城的存档可从城内地点进入。每座城都可重读街谈。表中续篇在初遇任选一项后开放。游记列列出该城所有相关场景，包括须先完成前置任务的场景。', '',
       '## 试走阿卡', '',
       '阿卡「无人收信」 → 「空着的座位」 → 耶路撒冷「一盏灯」 → 回阿卡「追回去的船」 → 「同行的修士」。取油之前无法交付，交付只付一次船钱。', '',
       '## 城市清单', '',
       '|城市|入城直达|人物初遇|续篇|游记场景|','|---|---|---|---|---|']
def title(event):
    return zh[events[event]['title']]
for city, row in cities.items():
    start = 'ev-thread-' + city
    end = start + '-return'
    assert {start, end, start+'-view'} <= set(row['sites'])
    entry = events[row['entryEvent']]
    target, = [effect['value'] for choice in entry['choices'] for effect in choice.get('effects', [])
               if effect['op'] == 'queue_event' and effect['value'].startswith('ev-thread-')]
    assert target in row['sites'] and not events[target]['when'].get('flags'), city
    for choice in events[start]['choices']:
        assert title(end) in zh[choice['resultText']], start
    local = '、'.join(x[4] for x in index if x[2] == city)
    out.append('|'+ '|'.join([zh[row['name']],title(target),title(start),title(end),local or '—'])+'|')
Path('docs/edition/cities.md').write_text('\n'.join(out)+'\n')
print(len(cities), 'cities,', len(index), 'indexed stories,', len(events), 'events')
