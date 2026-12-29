"""Run the remaining stills once, sequentially, reusing only validated PNG files."""
import fcntl,json,os,subprocess,time,sys,datetime,zipfile,html
from pathlib import Path
from PIL import Image
D=Path(__file__).resolve().parents[1]
os.chdir(D)
out=D/'output'
logs=out/'logs'
logs.mkdir(exist_ok=True)
lock=open(logs/'queue.lock','a+')
fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
lock.seek(0);lock.truncate();lock.write(str(os.getpid()));lock.flush()
shots='Chira Tali Shoulder Harbour Bazaar Shore Arcade TaliDoor Palace Muchundi Mishkal Jama Mananchira River Stride'.split()
assert set(shots)==set(json.loads((D/'refs/qa.json').read_text())['cameras'])
labels='临池全景 塔利神庙 越肩市集 城区鸟瞰 大集市 海滩锚地 清真寺拱廊 神庙门廊 王宫 穆春迪 米什卡尔 贾玛礼拜堂 王室水池 河口 步态侧视'.split()
def frame(s):return 11 if s in ('Shoulder','Stride','Bazaar') else 1
def path(s):return out/s/f'{s}_{frame(s):04d}.png'
def valid(s):
 p=path(s)
 if not p.is_file():return False
 try:
  with p.open('rb') as f:assert f.read(25)[24]==16
  with Image.open(p) as a:
   assert a.size==(2560,1440) and a.info['Camera']==s and a.info['cycles.ViewLayer.samples']=='256'
   assert int(a.info['Frame'])==frame(s)
   a.load()
   assert max(y-x for x,y in a.convert('RGB').getextrema())>30
  return True
 except Exception as e:print('Invalid image',p,repr(e),flush=True);return False
finished={s for s in shots if valid(s)}
def report(active=None):
 state={'updated':datetime.datetime.now().isoformat(timespec='seconds'),'active':active,'verified':[s for s in shots if s in finished],'remaining':[s for s in shots if s not in finished]}
 print(state,flush=True)
 page='''<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>卡利卡特 · 高清静帧</title><style>body{background:#122422;color:#dec9a5;width:94%;max-width:1180px;margin:4vh auto;font:16px/1.7 system-ui}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,330px),1fr));gap:24px}a,section{color:#f2e6d4;text-decoration:none}img,div{width:100%;aspect-ratio:16/9;background:#233734;display:grid;place-items:center}small{color:#aabeba}</style>'''
 if active:page+='<meta http-equiv="refresh" content="120">'
 page+=f'<h1>古里港 · 高清静帧　{len(finished)} / {len(shots)}</h1><p>2560 × 1440　·　Cycles 256　·　16 位 PNG　·　点击成图查看原件</p><main>'
 for name,label in zip(shots,labels):
  if name in finished:
   url=str(path(name).relative_to(out))
   page+=f'<a href="{url}"><img loading="lazy" src="{url}">{label} <small>{name}</small></a>'
  else:
   msg='渲染中' if name==active else '待渲染' if active else '未完成'
   page+=f'<section><div>{msg}</div>{label} <small>{name}</small></section>'
 for file,data in [('status.json',json.dumps(state,indent=2)),('index.html',page+'</main>')]:
  temp=out/(file+'.tmp');temp.write_text(data);temp.replace(out/file)
assert 'Chira' in finished
for threads in (7,4):
 for s in shots[1:]:
  if s in finished or path(s).exists():continue
  report(s)
  with open(logs/(s+'.log'),'a') as log:
   r=subprocess.run(['/usr/bin/nice','-n','10',str(D/'tools/Blender.app/Contents/MacOS/Blender'),'-b',str(D/'Calicut_1498.blend'),'-t',str(threads),'--python-exit-code','1','-P',str(D/'src/cloud.py')],env=dict(os.environ,SHOT=s,FIRST=str(frame(s)),LAST=str(frame(s)),OUT=str(out),DEVICE='CPU',CHECK='0'),stdout=log,stderr=subprocess.STDOUT)
  if valid(s):finished.add(s)
  else:print('Failed',s,r.returncode,flush=True)
report()
if len(finished)==len(shots):
 tmp=out/'Calicut_HD.partial.zip'
 with zipfile.ZipFile(tmp,'w') as archive:
  for s in shots:archive.write(path(s),path(s).relative_to(out))
  archive.write(out/'index.html','index.html')
 with zipfile.ZipFile(tmp) as archive:assert archive.testzip() is None
 tmp.replace(out/'Calicut_HD.zip')
