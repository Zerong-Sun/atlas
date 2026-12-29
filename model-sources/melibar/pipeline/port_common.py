from pathlib import Path
import numpy as np,zlib,json,os
from PIL import Image
os.chdir(Path(__file__).resolve().parents[1])
D=Path('godot/data')
D.mkdir(parents=True,exist_ok=True)
meta=json.loads(Path('explore/assets/meta.json').read_text())
buf=zlib.decompress(Path('explore/assets/data.z').read_bytes())
def read(m,k,dt,n):
 return np.frombuffer(buf,dt,n,m[k])
def meshes():
 for m in meta['meshes']:
  n=m['n'];p=read(m,'p','f',9*n).reshape(-1,3);uv=read(m,'uv','f',6*n).reshape(-1,2);ids=read(m,'m','B',n)
  for a in m['instances']:
   t=np.array(a,'f').reshape(3,4)
   yield m,(p@t[:,:3].T+t[:,3]).reshape(-1,3,3),uv,ids
