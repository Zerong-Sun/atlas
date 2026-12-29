from port_common import *
import math,random,struct
rng=random.Random(796)
U=rng.uniform;C=rng.choice
groups={}
for m in meta['meshes']:
 if not m['name'].startswith('Leaf'):continue
 t=np.array(m['instances'][0],'f').reshape(3,4)
 bands=read(m,'p','f',9*m['n']).reshape(-1,3,3)
 ids=read(m,'m','B',m['n'])
 good=(np.abs(bands[:,:,2]-1.21)<.001).any(1)&(np.abs(bands[:,:,2]-1.03)<.001).any(1)
 top=bands[good];rows=ids[good]
 start=len(groups.get(math.floor(t[0,3]/24),[]))
 g=groups.setdefault(math.floor(t[0,3]/24),[])
 for x in [-2.29,-1.58,-.87,.87,1.58,2.29]:
  idx=np.abs(top[:,:,0].mean(1)-x)<.36
  a=top[idx].reshape(-1,3)
  if not len(a):continue
  y=a[np.abs(a[:,2]-1.21)<.001,1].mean()
  r=np.max(abs(a[:,0]-x))
  k={30:49,28:50,25:51,23:52}.get(int(rows[idx][0]),50)
  def pos(theta,d,h):
   return [x+d*math.cos(theta),y+d*math.sin(theta),h]
  prev=None
  for j in range(9):
   d=.003+(r-.003)*j/8
   z=1.03+.2*(1-(d/r)**1.35)
   ring=[pos(math.pi*i/10,d,z+U(.002,.022)) for i in range(20)]
   if prev:
    for i in range(20):
     g.append(([prev[i-1],ring[i-1],ring[i]],k))
     g.append(([prev[i-1],ring[i],prev[i]],k))
   prev=ring
  for _ in range(200):
   d=U(.005,.98)**.5*r;z=1.03+.2*(1-(d/r)**1.35)
   u,v,h=pos(U(0,6.28),d,z)
   s=U(.006,.014)
   g.append(([(u-s,v,h+.005),(u+s,v+.003,h+.012),(u,v+s,h+.024)],k))
 for i in range(start,len(g)):
  poly,slot=g[i];g[i]=(np.array(poly,"f")@t[:,:3].T+t[:,3],slot)
for key,group in groups.items():
 if not group:continue
 tris,ids=zip(*group)
 p=np.array(tris,'f');p[:,:,1]*=-1
 # Convert directly to right-handed Y-up space.
 p=p[:,:,[0,2,1]]
 n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);n/=np.maximum(1e-7,np.linalg.norm(n,axis=1)[:,None])
 def convert(v):return np.ascontiguousarray(v[:,::-1],dtype='f').tobytes()
 tag=np.zeros((len(ids),3,2),'f');tag[:,:,0]=np.asarray(ids)[:,None]
 raw=convert(p)+convert(np.repeat(n[:,None,:],3,1))+bytes(tag.nbytes)+tag.tobytes()
 (D/f'goods{key}.bin').write_bytes(struct.pack('<I',len(raw))+zlib.compress(raw,1))
 print(key,len(ids))
