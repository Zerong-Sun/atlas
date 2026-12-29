from port_common import *
from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh
scene=EmbreeScene()
pts=[];mids=[]
for m,p,uv,i in meshes():
 if m['c'] in [1,8] or m['name']=='Garden floors':continue
 pts.append(p);mids.append(i)
mat=np.array([a[1] for a in meta['mats']],'f')[np.concatenate(mids)]
tri=np.concatenate(pts)
mesh=TriangleMesh(scene,tri)
del pts,mids
print(len(tri),flush=True)
rng=np.random.default_rng(1498)
# cosine-weighted diffuse gather, upper hemisphere; indirect return from occluding surfaces
for layer,(size,h,samples) in enumerate([(2048,.10,16),(768,1.8,12),(768,5,12),(768,10,10),(768,16,8)]):
 out=np.empty((size,size,3),'B')
 for j in range(0,size,64):
  y,x=np.mgrid[j:j+64,0:size].reshape(2,-1)
  origin=np.stack([(x+.5)*1024/size-224,(y+.5)*1024/size-352,x*0+h],1).astype('f')
  result=np.zeros_like(origin)
  for k in range(samples):
   u=(k+rng.random(len(x)))/samples
   phi=k*2.39996+rng.random(len(x))*1.6
   d=np.stack([np.sqrt(u)*np.cos(phi),np.sqrt(u)*np.sin(phi),np.sqrt(1-u)],1).astype('f')
   hit=scene.run(origin,d)
   valid=hit>=0
   result+=1
   result[valid]+=mat[hit[valid]]*np.array([.31,.27,.22],'f')-.91
  out[j:j+64]=np.uint8(np.clip(result.reshape(64,size,3)/samples*255,0,255))
  if j%512==0:print(layer,j,flush=True)
 for _ in range(3):
  out=(sum(np.roll(out.astype('f'),s,axis=a) for a in [0,1] for s in [-1,1])*.25).astype('B')
 (D/f'light{layer}.bin').write_bytes(out.tobytes())
 print('baked',layer,out.mean(),flush=True)
