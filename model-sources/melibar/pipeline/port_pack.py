from port_common import *
from collections import defaultdict
import hashlib,struct
def god(p):
 return np.ascontiguousarray(p[..., [0,2,1]]*[1,1,-1],dtype='f')
cells=defaultdict(list)
for m,p,uv,ids in meshes():
 c=m['c']
 key='base' if c in [1,8] or m['name']=='Garden floors' else tuple(np.floor((p.min((0,1))+p.max((0,1)))[0:2]/96).astype(int))
 cells[key].append((p,uv.reshape(-1,3,2),ids,c,m['name']))
stems=sorted(set(v[2] for v in meta['mats'] if v[2]))
sc=np.array([v[3] for v in meta['mats']],'f')
palette=np.array([[*v[1],stems.index(v[2]) if v[2] else (-2 if v[0] in ['Shallow water','Chira','Arabian Sea'] else -1)] for v in meta['mats']],'f')
(D/'palette.bin').write_bytes(palette.tobytes())
def pack(p,uv,ids,norm=None):
 if norm is None:
  a=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);a/=np.maximum(np.linalg.norm(a,axis=1)[:,None],1e-10)
  norm=np.repeat(a[:,None,:],3,1)
 uv=uv*sc[ids,None,None];uv[:,:,1]=1-uv[:,:,1]
 # UV2 carries material number, secondary channel reserved for animated geometry
 tag=np.zeros_like(uv);tag[:,:,0]=ids[:,None]
 return b''.join([god(p[:,::-1]).tobytes(),god(norm[:,::-1]).tobytes(),uv[:,::-1].tobytes(),tag.tobytes()])
index=[]
tot=[0]*3
for key,parts in cells.items():
 name='base' if key=='base' else '%d_%d'%key
 if key!='base':index.append([int(key[0])*48+24,int(key[1])*48+24,name])
 lod=[[],[],[]]
 for p,uv,ids,c,kind in parts:
  lod[0].append((p,uv,ids))
  if key=='base' or kind=='Underplanting':continue
  area=np.linalg.norm(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]),axis=1)
  for l,cut in [(1,.035),(2,.43)]:
   if c in (2,3,7):cut*=.23
   if kind.startswith('Wind'):cut*=.45
   if kind=='Coconut':cut*=.12
   good=area>cut
   if good.any():lod[l].append((p[good],uv[good],ids[good]))
 for l,parts2 in enumerate(lod):
  if key=='base' and l:continue
  raw=pack(*(np.concatenate(v) for v in zip(*parts2))) if parts2 else b''
  tot[l]+=len(raw)//120
  (D/f'{name}_{l}.bin').write_bytes(struct.pack('<I',len(raw))+zlib.compress(raw,1))
print('geometry',len(index),tot,flush=True)
for f in range(14):
 parts=[]
 for m in meta['actors']:
  v=m['v'];n=m['n'];p=read(m,'p','h',v*3*14).reshape(14,v,3)[f].astype('f')*.0001
  idx=read(m,'idx','H',n*3).reshape(n,3);ids=read(m,'m','B',n)
  q=p[idx];a=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]);norm=np.zeros_like(p)
  for j in range(3):np.add.at(norm,idx[:,j],a)
  norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-10)
  parts.append((q,np.zeros((n,3,2),'f'),ids,norm[idx]))
 raw=pack(*(np.concatenate(v) for v in zip(*parts)))
 (D/f'walk{f}.bin').write_bytes(struct.pack('<I',len(raw))+zlib.compress(raw,1))
blocks=meta['blocks']+[[0,0,35,26],[277,420,69,58],[483,42,26,25],[0,46,15.5,10.5],[53,6,9.5,12.5],[39,-51,7.5,5.5,-.55],[485,117,7,9],[526,117,5,8.5],[326,247,20.5,12.5],[365,107,15,9]]
(D/'city.json').write_text(json.dumps([index,blocks,stems]))
source={}
for p in [Path('Calicut_1498.blend'),*sorted(Path('textures').glob('*'))]:
 source[str(p)]=hashlib.sha256(p.read_bytes()).hexdigest()
 if p.suffix=='.jpg':
  pic=Image.open(p).convert('RGB')
  for size in (1024,2048):
   pic.resize((size,size),Image.Resampling.LANCZOS).save(D/f'{p.stem}{size}.bin','JPEG',quality=94)
Path('godot/master.sha256').write_text(''.join(f'{v}  {k}\n' for k,v in source.items()))
