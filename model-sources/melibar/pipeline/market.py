from port_common import *
import random,struct,math
from math import pi,cos,sin
from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh
rng=random.Random(1498)
U=rng.uniform;C=rng.choice
# dedicated local material slots
colors=[[.37,.214,.106],[.21,.088,.032],[.49,.30,.145],[.045,.023,.012],[.77,.291,.036],[.23,.041,.019],[.28,.25,.077],[.54,.372,.194],[.38,.185,.037],[.15,.101,.04],[.24,.116,.049],[.125,.08,.038]]
assert len(meta['mats'])==46
(D/'bazaar_palette.bin').write_bytes((D/'palette.bin').read_bytes()+np.array([c+[-1] for c in colors],'f').tobytes())
groups={};occluders=[]
def tri(a,b,c,k):
 faces.append([a,b,c]);ids.append(k)
def strip(a,b,k):
 for i in range(len(a)):
  tri(a[i-1],a[i],b[i],k);tri(a[i-1],b[i],b[i-1],k)
def lathe(x,y,z,profile,n=18,w=0):
 last=None
 for r,h,k in profile:
  ring=[(x+(r+w*sin(t*5))*cos(t),y+(r+w*sin(t*5))*sin(t),z+h+w*cos(3*t)) for t in [j*2*pi/n for j in range(n)]]
  if last:strip(last,ring,k)
  last=ring
def stick(a,b,r,k,n=5):
 axis=np.subtract(b,a);axis/=np.linalg.norm(axis)
 u=np.cross(axis,[1,0,0] if abs(axis[0])<.8 else [0,1,0]);u*=r/np.linalg.norm(u)
 v=np.cross(axis,u)
 off=[u*cos(i*2*pi/n)+v*sin(i*2*pi/n) for i in range(n)]
 strip([a+q for q in off],[b+q for q in off],k)
def sack(x,y,h,r,k):
 lathe(x,y,0,[(r*.74,.005,53),(r,.12,53),(r*.97,h*.67,53),(r*.81,h-.055,53),(r*.86,h-.045,46),(r*.9,h-.016,53),(r*.84,h,48),(r*.75,h-.02,53),(r*.76,h-.065,47),(.42*r,h+.035,k),(.003,h+.067,k)],24,.011)
 for j in range(65):
  t=U(0,2*pi);d=r*.69*U(0,1)**.5
  a=x+d*cos(t);b=y+d*sin(t);z=h+.065-max(0,d/r-.39)*.21-.07*d/r
  tri((a-.009,b,z),(a+.009,b,z),(a,b+.012,z+.013),k)
def scale(x,y):
 stick((x,y,2.27),(x,y,1.84),.006,47)
 stick((x-.365,y,1.82),(x+.365,y,1.86),.014,8+46)
 for s in [-1,1]:
  a=x+s*.323;h=1.4+s*.018
  lathe(a,y,h,[(.005,0,54),(.105,.013,54),(.16,.058,54),(.16,.067,54)],16)
  for j in range(3):
   t=2*pi*j/3;stick((a,y,h+.44),(a+.153*cos(t),y+.153*sin(t),h+.063),.003,46,3)
for m in meta['meshes']:
 if m['c']!=4:continue
 t=np.array(m['instances'][0],'f').reshape(3,4)
 p=read(m,'p','f',m['n']*9).reshape(-1,3)
 occluders.append((p@t[:,:3].T+t[:,3]).reshape(-1,3,3))
 if not m['name'].startswith('Leaf'):continue
 faces=[];ids=[]
 # Coir binding, tassels and pegged canopy edges
 for s in [-1,1]:
  x=s*3.05
  for j in range(6):
   z=2.15+.015*j
   lathe(x,-5.55,z,[(.063,0,46),(.071,.006,46),(.065,.015,48)],10)
  for j in range(4):
   stick((x,-5.61,2.17),(x+U(-.043,.043),-5.64,U(1.91,2.07)),.005,48)
  if rng.random()<.66:
   sack(s*3.54,-5.59,U(.43,.69),.31,C([49,50,51,52]))
   sack(s*3.46,-4.89,U(.43,.71),.29,C([49,50,52]))
 # Insert scales or suspended bundles between the tabletops
 if rng.random()<.46:scale(0.,-5.56)
 else:
  for j in range(3):
   x=.19*(j-1);z=U(1.52,1.96)
   stick((x,-5.56,2.27),(x,-5.56,z),.006,46)
   for l in range(7):
    a=l*2.4
    stick((x+.024*cos(a),-5.56+.024*sin(a),z),(x+.058*cos(a),-5.56+.058*sin(a),z-U(.19,.38)),.018,C([47,56]))
   for h in (.044,.105):lathe(x,-5.56,z-h,[(.055,0,48),(.055,.012,48)],9)
 if rng.random()<.65:sack(.0,-5.42,U(.35,.56),.29,C([49,50,51,52]))
 for j in range(56):
  x=U(-3.8,3.8);y=U(-6.95,-5.5)
  if abs((np.array([x,y,0])@t[:,:3].T+t[:,3])[1]-164)<1.12:continue
  a=U(0,6.28);l=U(.023,.119);w=l*.21;k=C([55,56,57,52])
  v=(x+l*cos(a),y+l*sin(a),.007)
  for s in [-1,1]:tri((x,y,.009),v,(x+l*.51*cos(a)+s*w*sin(a),y+l*.51*sin(a)-s*w*cos(a),U(.011,.028)),k)
 # detect existing spice bins in local stall coordinates and add hoops
 bands=p.reshape(-1,3,3)
 tops=bands[(np.abs(bands[:,:,2]-1.21)<.001).any(1)&(np.abs(bands[:,:,2]-1.03)<.001).any(1)]
 for x in [-2.29,-1.58,-.87,.87,1.58,2.29]:
  top=tops[np.abs(tops[:,:,0].mean(1)-x)<.36].reshape(-1,3)
  if not len(top):continue
  y=top[np.abs(top[:,2]-1.21)<.001,1].mean()
  r=np.max(abs(top[:,0]-x))/.94
  if not .24<r<.37:continue
  for z in [1.009,1.024]:
   lathe(x,y,z,[(r,0,47),(r+.008,.006,48),(r,.014,46)],16)
 g=(np.array(faces,'f')@t[:,:3].T+t[:,3])
 occluders.append(g)
 groups.setdefault(math.floor(t[0,3]/24),[]).append((g,ids))
for key,parts in groups.items():
 p=np.concatenate([a for a,b in parts])
 i=np.concatenate([b for a,b in parts])
 a=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);a/=np.maximum(np.linalg.norm(a,axis=1)[:,None],1e-10)
 def convert(v):return np.ascontiguousarray(v[:,::-1,:][:,:,[0,2,1]]*[1,1,-1],dtype='f').tobytes()
 tag=np.zeros((len(i),3,2),'f');tag[:,:,0]=i[:,None]
 raw=convert(p)+convert(np.repeat(a[:,None,:],3,1))+bytes(tag.nbytes)+tag.tobytes()
 (D/f'stalls{key}.bin').write_bytes(struct.pack('<I',len(raw))+zlib.compress(raw,1))
 print(key,len(i),flush=True)
scene=EmbreeScene()
mesh=TriangleMesh(scene,np.concatenate(occluders))
rng=np.random.default_rng(1498)
def exposure(x,y,z,samples):
 origin=np.stack([x.ravel(),y.ravel(),np.full(x.size,z)],1).astype('f')
 result=np.zeros(len(origin),'f')
 for k in range(samples):
  u=(k+rng.random(len(origin)))/samples
  phi=k*2.39996+rng.random(len(origin))*1.6
  d=np.stack([np.sqrt(u)*np.cos(phi),np.sqrt(u)*np.sin(phi),np.sqrt(1-u)],1).astype('f')
  result+=scene.run(origin,d)<0
 a=result.reshape(x.shape)/samples
 return np.uint8((a*4+sum(np.roll(a,s,axis=i) for i in [0,1] for s in [1,-1]))*255/8)
with open(D/'market_light.bin','wb') as f:
 for j in range(0,384,32):
  y,x=np.mgrid[j:j+32,0:4096]
  f.write(exposure(-160+(x+.5)/4096*192,155+(y+.5)/384*18,.02,48).tobytes())
print('ground baked',flush=True)
with open(D/'shop_light.bin','wb') as f:
 y,x=np.mgrid[0:96,0:1024]
 for z in [.26,.61,.89,1.17,1.5,1.85,2.3,2.7]:
  f.write(exposure(-160+(x+.5)/1024*192,155+(y+.5)/96*18,z,32).tobytes())
print('done')
