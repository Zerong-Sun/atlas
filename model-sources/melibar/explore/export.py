import bpy as b,numpy as np,json,os,math,collections,zlib
from pathlib import Path
from mathutils import Vector
D=Path(__file__).parent/'assets'
s=b.context.scene
mats=list(b.data.materials)
meta={'mats':[],'meshes':[],'actors':[],'blocks':[]}
buf=bytearray()
def put(a):
 off=len(buf);buf.extend(a.tobytes())
 while len(buf)%4:buf.append(0)
 return off
for m in mats:
 tex='';span=1
 for node in m.node_tree.nodes if m.use_nodes else []:
  if node.type=='TEX_IMAGE' and node.image and '_Diffuse' in node.image.name:tex=node.image.name.split('_Diffuse')[0]
  if node.type=='VECT_MATH' and node.operation=='SCALE':span=node.inputs['Scale'].default_value
 meta['mats'].append([m.name,list(m.diffuse_color[:3]),tex,span])
def arr(coll,k,n,dtype):
 a=np.empty(len(coll)*n,dtype=dtype);coll.foreach_get(k,a);return a.reshape(-1,n)
def info(m):
 m.calc_loop_triangles()
 vs=arr(m.vertices,'co',3,'f');ids=arr(m.loop_triangles,'vertices',3,'i')
 mi=arr(m.loop_triangles,'material_index',1,'i').ravel()
 mat=np.array([mats.index(i.original) for i in m.materials],np.uint8)[mi]
 return vs,ids,mat
def geom(m):
 vs,ids,mat=info(m)
 loop=arr(m.loop_triangles,'loops',3,'i')
 uv=arr(m.uv_layers.active.data,'uv',2,'f')[loop] if m.uv_layers.active else np.zeros((len(ids),3,2),'f')
 # Strip zero area faces. Store one material per triangle.
 p=vs[ids]
 good=(np.linalg.norm(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]),axis=1)>1e-8)
 p=p[good];uv=uv[good];mat=mat[good]
 return dict(n=len(p),p=put(p.astype('f')),uv=put(uv.astype('f')),m=put(mat))
seen={}
for col in b.data.collections:
 code=int(col.name[:2])
 if code>8:continue
 for o in col.objects:
  if o.type!='MESH' or (code==8 and not o.name.startswith(('Earth','Swash'))):continue
  m=o.data
  if m not in seen:
   rec=geom(m);rec.update(name=o.name.split('.')[0],c=code,instances=[])
   seen[m]=rec;meta['meshes'].append(rec)
  rec=seen[m]
  rec['instances'].append([round(x,5) for r in o.matrix_world for x in r][:12])
  x,y,z=o.location
  def block(a,c,w,d,ang=0):
   p=o.matrix_world@Vector((a,c,0));meta['blocks'].append([round(t,3) for t in (p.x,p.y,w*o.scale.x/2,d*o.scale.y/2,o.rotation_euler.z+ang)])
  name=rec['name']
  if code==5 and name!='Garden wall' or name=='Veranda':
   w=max(v[0] for v in o.bound_box)*2;h=max(v[1] for v in o.bound_box)*2
   block(0,.16,w-1.35,h-1.5)
  if name=='Coconut':block(0,0,.42,.42)
  if name=='Garden wall':
   for t in [-1,1]:block(7.6*t,0,.26,14)
   block(0,7,15,.24)
  if name.startswith('Leaf & cloth'):
   for t in [-1,1]:block(1.62*t,-5.1,3.12,2.54)
  if name=='Walled court':
   w,d={485:(78,74),326:(147,118),365:(78,68)}[round(x)]
   for t in [-1,1]:
    block(t*w/2,0,.6,d)
    for u in [-1,1]:block(u*(w/4+2),t*d/2,w/2-4,.54)
print('world',len(buf),len(seen),flush=True)
# Bake one cycle of the scene's real IK deformations in traveller coordinates.
objects=[o for col in b.data.collections if col.name.startswith('10') for o in col.objects if o.type=='MESH']
for o in objects:
 for mod in o.modifiers:
  if mod.type in ['SUBSURF','SOLIDIFY']:mod.show_viewport=False
frames=[[] for o in objects]
for f in range(1,38):
 s.frame_set(f)
 if f<10 or f%2:continue
 dg=b.context.evaluated_depsgraph_get()
 for j,o in enumerate(objects):
  ev=o.evaluated_get(dg);m=ev.data
  vs,idx,mat=info(m)
  if not frames[j]:
   meta['actors'].append(dict(name=o.name,n=len(idx),idx=put(idx.astype('H')),m=put(mat),v=len(vs)))
  vs[:,0]+=163.62-ev.matrix_world.translation.y
  vs[:,2]+=ev.matrix_world.translation.z
  frames[j].append(vs)
for rec,vs in zip(meta['actors'],frames):rec.update(p=put(np.round(np.array(vs)*10000).astype('h')),samples=len(vs))
(D/'data.z').write_bytes(zlib.compress(buf,4))
(D/'meta.json').write_text(json.dumps(meta,separators=(',',':')))
print('done',len(buf),len(meta['blocks']))
