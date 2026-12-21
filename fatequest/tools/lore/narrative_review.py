"""Build the offline editorial comparison. Run from fatequest with Python 3."""
import glob, html, json, re, tarfile
from pathlib import Path
from functools import lru_cache
from itertools import accumulate
from bisect import bisect_right
from collections import Counter

def read(path):
    return json.loads(Path(path).read_text())

z = read('content/i18n/zh.json')
F = {e['id']:f for f in sorted(glob.glob('content/tables/events/*.json')) for e in read(f)['records']}
E = {e['id']:e for f in sorted(set(F.values())) for e in read(f)['records']}
with tarfile.open('archive/narrative-2026-12-15/pre-edit.tar.gz') as archive:
    old = json.load(archive.extractfile('content/i18n/zh.json'))
    before = {e['id']:e for m in archive if m.name.startswith('content/tables/events/') and m.name.endswith('.json')
              for e in json.load(archive.extractfile(m))['records']}
assert set(before) <= set(E)

books = {}
chapter = {}
for book in ['marco-polo','ibn-battuta','ibn-fadlan','ibn-jubayr']:
    db = read('assets/books/'+book+'-lore.json')
    for row in db['places'] + db['stories']:
        books[book,row['id']] = row
        src = row['source']
        for ch in set(src.get('chapterIds',[])+[src.get('chapterId'),src.get('chapterTitle')]) - {None}:
            chapter.setdefault((book,ch),row)

def words(text):
    return ' '.join(re.findall(r'[^\W_]+',text.casefold()))

raw = {}
for num,book in enumerate(['marco-polo','marco-polo','ibn-battuta','ibn-fadlan','ibn-jubayr'],1):
    path = next(Path('assets/books').glob(f'{num:02}_*.txt'))
    lines = path.read_text().split('\n')
    normalized = list(map(words,lines))
    ends = list(accumulate(len(line)+1 for line in normalized))
    raw.setdefault(book,[]).append((path.name,' '.join(normalized),ends))

@lru_cache(None)
def anchor(book,body):
    tokens = words(body).split()
    for name,flat,ends in raw.get(book,[]):
        for k in range(0,len(tokens)-11,7):
            phrase = ' '.join(tokens[k:k+12])
            pos = flat.find(phrase)
            if pos < 0 or flat.find(phrase,pos+1) >= 0:
                continue
            return name+'#L'+str(1+bisect_right(ends,pos))
    return ''

def evidence(e):
    lore = e.get('lore',{})
    ref = lore.get('ref',{})
    book = ref.get('book','')
    if e['id'].startswith('ev-leaf-'):
        return ('底本分段核读',f"{book} · {ref['sourceFile']} L{ref['first']}–{ref['last']}",'见 docs/research/critical_index.tsv 同卷对应行。')
    item = lore.get('storyId') or lore.get('placeId')
    row = books.get((book,item)) or chapter.get((book,ref.get('chapterId')))
    if not row:
        return ('无明确引文' if not book else '未匹配条目','','')
    body = row['body']
    src = row['source']
    if src.get('bodyKind') == 'editorial_summary' and src.get('lineNumbers'):
        lines = ', '.join('L'+str(n) for n in src['lineNumbers'])
        return ('编辑摘要 · '+row['id'], src['sourceFile']+' '+lines, body)
    mark = anchor(book,body)
    return (('原书词组定位' if mark else '仅书库条目')+' · '+row['id'],mark,body)

wave = dict(kinsay='杭州', cambaluc='北京', baldacum='巴格达', samarcanda='撒马尔罕',
            ormus='忽鲁谟斯', cascar='喀什', lop='罗卜')

def editorial_notes():
    notes = {}
    for doc in ['sites','chains','roads','fadlan','alexandria','tauris','zayton', *wave]:
        for line in Path('docs/narrative/'+doc+'.md').read_text().splitlines():
            if not line.startswith('|'):
                continue
            row = [cell.strip() for cell in line.split('|')[1:-1]]
            key = row[0].split()[0]
            prefix = {'roads':'ev-road-', 'fadlan':'ev-road-fadlan-',
                      'tauris':'ev-tauris-', 'zayton':'ev-zayton-'}.get(doc,'')
            i = (f"ev-{doc}-" if doc in wave else prefix) + key.strip("`")
            if i in E:
                notes[i] = re.sub(r'\[([^]]+)\]\([^)]+\)', r'\1', ' · '.join(row[1:]))
    return notes

notes = editorial_notes()
# Every previously cited event needs a dedicated note or a chapter-level review.
for key,event in before.items():
    lore = event.get('lore',{})
    if lore.get('ref') and key not in notes:
        assert lore.get('origin') == 'source', key
        notes[key] = '重构 · ' + lore['ref']['chapterId'] + '。见《旧稿 58 场出处复核》，保留能核对的地方见闻，人物行动与对白按创作处理。'


def verdict(e):
    i = e['id']
    if i.startswith('ev-leaf-'):
        return '新增','取材于游记。对白、场景衔接和行动结果为改编，城市是探索入口。'
    if i.startswith('ev-voyage-'):
        return '新增','五城远行。民俗题材与游戏人物结合的原创剧情，路线和选择见 docs/campaign/index.md。'
    if i.startswith('ev-thread-'):
        return '新增', ('底本提供故事线索。场景落点、对白与玩家行动经过改编。' if e['lore'].get('storyId') else '本地人物与可探索场景为游戏创作。')
    if i not in before:
        return '新增',('原书记载任命，提书、两年后重逢和两个选择为虚构。' if 'judge' in i else '第三声问候取自白图泰的自述，刺桐桥下相认与捎回口信为虚构。')
    src = before[i].get('lore',{})
    text = old[e['body']]
    if z[e['body']] != text:
        return '已改写','展开比较旧稿。详见对应城市或道路事件说明。'
    if i in notes:
        note = notes[i]
        action = '重写'
        for term,decision in [('转原创','改标原创'),('合并','合并候选'),('并入','合并候选'),('重构','重构'),('保留','保留候选')]:
            if term in note:
                action = decision
                break
        return action,note
    if e['kind']=='mentor' or any('divination' in c for c in e['choices']):
        return '保留机制','保留可操作的占问或授课，复核费用和失败分支，师徒对白按原创处理。'
    marks = list(dict.fromkeys(re.findall('抄写|誊|核对|核账|账本|账页|货签|纸条|名字|名册|路单|收件人|登记|写错|记错|再念|对账',text)))
    if e['kind']=='consequence' and marks:
        return '合并候选','复核前一页是否已经交代「'+'、'.join(marks[:3])+'」。保留有分歧的选项和状态变化。'
    if src.get('origin')=='source':
        return '重构','旧稿把角色对话标成原书。按 source-check.md 的章节边界重做决定点。'
    if marks:
        return '重写','压缩「'+'、'.join(marks[:3])+'」的手续，先交给玩家一个尚未解决的问题。'
    if e['kind']=='entry':
        return '重写','保留入城出口和当地风物，把问路信息放到行动之后。'
    if e['kind']=='road' and src.get('ref'):
        return '重构','对照引文，区分旅人转述和当场见闻，复核年代与路线。'
    return '保留候选','保留场景。复读选项是否改变人物处境，再决定是否精简。'

h=html.escape
def j(x):return h(json.dumps(x,ensure_ascii=False,indent=2))
def loc(k):return h(S.get(k,'content/i18n/zh.json')+' · '+k)
S={}
for f in glob.glob('content/story/*/zh.md'):
 for n,l in enumerate(open(f),1):
  if l.startswith('## '):S[l[3:].strip()]=f+':'+str(n)
A={'source':'标为据书','hybrid':'混合演绎','authored':'创作','fictional_scene':'虚构场景',None:'未标注'}
K=dict(entry='入城',site='探索',road='途中',consequence='后续',mentor='导师')
from io import StringIO
out=StringIO()
def p(*s):print(*s,file=out)
p('''<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1"><title>远行之书 · 剧情审阅</title><style>body{max-width:900px;margin:3em auto;padding:0 4%;background:#f8f5ed;color:#292f2c;font:16px/1.8 system-ui}nav{position:sticky;top:0;background:#f8f5ed;padding:12px 0}input,select,button{font:inherit;padding:4px;margin:3px;max-width:90%}article{border-top:1px solid #c6c1af;padding:12px 0}summary{cursor:pointer}b,a{color:#12665a}small{color:#736349;display:block}p,pre{white-space:pre-wrap;overflow-wrap:anywhere}section{border-left:3px solid #bd9247;padding-left:16px;margin:20px 0}details details{background:#eeeadd;padding:8px}pre{max-height:360px;overflow:auto}</style>
<h1>远行之书 · 剧情审阅</h1><a href="narrative/README.md">整修计划</a> · <a href="narrative/source-check.md">旧稿 58 场出处复核</a> · <a href="narrative/fadlan.md">北行 35 场</a> · <a href="narrative/roads.md">道路</a> · <a href="narrative/sites.md">探索</a> · <a href="narrative/chains.md">后续</a> · <a href="narrative/alexandria.md">亚历山大</a> · <a href="narrative/tauris.md">大不里士</a> · <a href="narrative/zayton.md">刺桐</a><br><a href="narrative/seven-cities.md">七城考据与试玩路线</a> · 筛选编辑决定，展开对照旧稿与出处。有编者意见的场景以分域报告为准，其他场景为规则初筛。词组定位只证明摘录可查，未核实整场剧情。路径相对 fatequest。
<nav><input id=q placeholder="搜正文、事件 ID 或书名代号"><select id=a><option value="">全部来源</option>''')
for v in A.values():p('<option>'+v+'</option>')
p('</select><select id=k><option value="">全部类型</option>')
for v in K.values():p('<option>'+v+'</option>')
p('</select><select id=v><option value="">全部取舍</option>')
for name in sorted(set(verdict(e)[0] for e in E.values())):p('<option>'+name+'</option>')
p('</select><select id="region"><option value="">全部城市</option><option value="wave">本轮七城</option>')
cities = {c['id']:z[c['name']] for file in glob.glob('content/tables/cities/*.json') for c in read(file)['records']}
for city, name in sorted(cities.items()):p(f'<option value="{city}">{name}</option>')
p('</select><button onclick="resetAll()">清除筛选</button> <span id=count></span></nav>')
matched=0
for i,e in sorted(E.items(),key=lambda t:(list(K).index(t[1]['kind']),t[0])):
 l=e.get('lore',{});a=A[l.get('origin')];k=K[e['kind']];r=l.get('ref',{});b=r.get('book','');s=l.get('storyId',l.get('placeId',''));why,mark,t=evidence(e);matched+=bool(mark);decision,reason=verdict(e)
 city = e.get("when",{}).get("cities",[i.split("-")[1]])[0]
 p(f'<article id="{i}" data-city="{city}" data-v="{decision}" data-a="{a}" data-k="{k}"><details><summary><b>{k}　{h(z[e["title"]])}</b>　{decision}　{a}　{b}　{i}</summary><small>{F[i]}<br>{loc(e["body"])}</small><p>{h(z[e["body"]])}</p>')
 p('<small>'+h(reason)+'<br>'+h(why)+' '+h(mark)+'</small>')
 if i in notes and reason!=notes[i]:p('<p>'+h(notes[i])+'</p>')
 if i in before and before[i].get('lore')!=l:p('<small>旧出处 '+h(str(before[i].get('lore',{})))+'</small>')
 if i in before and old[e['body']]!=z[e['body']]:
  p('<details><summary>整修前 · '+h(old[e['title']])+'</summary><p>'+h(old[e['body']])+'</p>')
  for c in before[i]['choices']:p('<b>'+h(old[c['label']])+'</b><p>'+h(old.get(c.get('resultText'),''))+'</p>')
  p('</details>')
 if l:p('<small>'+h(str(l))+'</small>')
 if t:p('<details><summary>对照书库条目 · '+h(why)+'</summary><pre>'+h(t)+'</pre></details>')
 for c in e['choices']:
  x=c.get('resultText','');p('<section><b>'+h(z[c['label']])+'</b><small>'+loc(c['label'])+'</small><p>'+h(z.get(x,'无单独结果页，见效果'))+'</p>',('<small>'+loc(x)+'</small>' if x else ''))
  for fx in c.get('effects',[]):
   if fx['op']=='queue_event':p(f'<a href="#{fx["value"]}">后续 → {fx["value"]}</a> ')
  p('<details><summary>条件与效果</summary><pre>'+j(c)+'</pre></details></section>')
 p('<details><summary>事件触发条件</summary><pre>'+j(e.get('when',{}))+'</pre></details></details></article>')
p('<script>const wave='+json.dumps(list(wave))+';</script>')
p('''<script>const rows=[...document.querySelectorAll('article')],texts=rows.map(r=>r.textContent.toLowerCase());function filter(){let n=0;rows.forEach((r,i)=>{r.hidden=!!((region.value && (region.value==="wave" ? !wave.includes(r.dataset.city) : r.dataset.city!==region.value))||(a.value&&r.dataset.a!==a.value)||(v.value&&r.dataset.v!==v.value)||(k.value&&r.dataset.k!==k.value)||!texts[i].includes(q.value.trim().toLowerCase()));if(!r.hidden)n++});count.textContent=n+' / '+rows.length}function resetAll(){region.value=v.value=a.value=k.value=q.value='';filter()}function jump(){let r=document.getElementById(location.hash.slice(1));if(r){resetAll();r.firstChild.open=true;r.scrollIntoView({block:'center'})}}onhashchange=jump;document.oninput=filter;if(location.hash==="#seven")region.value="wave";filter();jump()</script>''')
Path('docs/story-review-zh.html').write_text(re.sub(r'[ \t]+$', '', out.getvalue(), flags=re.M))
print(len(notes),len(E),matched,Counter(verdict(e)[0] for e in E.values()))
