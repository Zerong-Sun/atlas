"""Mirror Blender's latest sample count into the local gallery while a job is alive."""
from pathlib import Path
import fcntl, re, time, json, html
p=Path(__file__).resolve().parents[1]/'output'
logs=p/'logs'
with (logs/'queue.lock').open('r') as lock:
 while True:
  try:
   fcntl.flock(lock,fcntl.LOCK_SH|fcntl.LOCK_NB)
   break
  except BlockingIOError:pass
  status=json.loads((p/'status.json').read_text())
  s=status['active']
  if not s:break
  f=logs/(s+'.log')
  if f.exists():
   with f.open('rb') as data:
    data.seek(max(0,f.stat().st_size-12000))
    log=data.read().decode(errors='replace').split('Sample 0/256')[-1]
   matches=re.findall(r'Remaining:([\d.:]+).*?Sample (\d+)/256',log)
   if matches:
    eta,count=matches[-1]
    index=p/'index.html'
    original=index.read_text()
    updated=re.sub(r'<div>渲染中[^<]*</div>'+r'(?=[^<]*<small>'+s+r'</small>)','<div>渲染中　'+count+' / 256　·　本张预计还需 '+eta.split('.')[0]+'</div>',original)
    if original!=updated:
     tmp=p/'.monitor.tmp'
     tmp.write_text(updated)
     if original==index.read_text():tmp.replace(index)
  time.sleep(30)
