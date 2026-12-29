# CC0 MakeHuman body and weights. Coordinates in metres, facing local -Y.
from mathutils import Matrix,Quaternion
section('10  |  Merchant • walk study')
source=(D/'refs/human.obj').read_text()
verts=[V((x,-z,y+8.1676))*.104 for x,y,z in [tuple(map(float,l.split()[1:4])) for l in source.splitlines() if l.startswith('v ')]]
faces=[tuple(int(a.split('/')[0])-1 for a in l.split()[1:]) for l in source.split('g body')[1].split('\ng ')[0].splitlines() if l.startswith('f ')]
riginfo=json.loads((D/'refs/default.mhskel').read_text())
weights=json.loads((D/'refs/default_weights.mhw').read_text())['weights']
def joint(key):
 ids=riginfo['joints'][key];return sum((verts[i] for i in ids),V())/len(ids)
def clothmat(name,c):
 m,p=mat(name,c,.83);p.inputs['Sheen Weight'].default_value=.19
 n=node(m,'TexNoise',-680,-110);n.inputs['Scale'].default_value=63;n.inputs['Detail'].default_value=3
 f=node(m,'Bump',-370,-180);f.inputs['Distance'].default_value=.012;f.inputs['Strength'].default_value=.24
 link(m,n,0,f,'Height');link(m,f,0,p,'Normal')
 return m
# Exclude concealed skin under the garment, keeping the underlying weights intact.
def exposed(f):
 x,y,z=sum((verts[i] for i in f),V())/len(f)
 if .338<z<.97 and abs(x)<.28:return False
 if .97<=z<1.39 and abs(x)<.17:return False
 return True
faces=[f for f in faces if exposed(f)]
cotton=clothmat('Unbleached cotton',(.39,.308,.209))
indigo=clothmat('Indigo tunic',(.024,.087,.105))
madder=clothmat('Madder scarf',(.19,.033,.019))
skin,p=mat('Warm skin',(.215,.082,.039),.48);p.inputs['Subsurface Weight'].default_value=.06
p.inputs['Subsurface Scale'].default_value=.012
def form(name,v,f,mats):
 mesh=b.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update()
 for m in mats:mesh.materials.append(m)
 for q in mesh.polygons:q.use_smooth=True
 return obj(name,mesh)
def smooth(o,level=1):
 mod=o.modifiers.new('Fine surface','SUBSURF');mod.levels=level;mod.render_levels=level+1
def parent(o,par):
 o.parent=par;return o
path=obj('Route • west to shore',None);path.location=(-58,163.62,0);path.rotation_euler.z=-pi/2
rig=parent(obj('Merchant • 2 bone leg IK',b.data.armatures.new('MakeHuman | consolidated twists')),path)
b.context.view_layer.objects.active=rig;rig.select_set(True)
b.ops.object.mode_set(mode='EDIT')
def merged(n):
 if n and n.startswith(('upperarm02','lowerarm02','upperleg02','lowerleg02')):return n.replace('02.','01.')
 return n
bones=riginfo['bones'];eb=rig.data.edit_bones
for name,info in bones.items():
 if merged(name)!=name:continue
 t=eb.new(name);t.head=joint(info['head'])
 neck=name.replace('01.','02.') if name.startswith(('upperarm01','lowerarm01','upperleg01','lowerleg01')) else name
 t.tail=joint(bones[neck]['tail'])
 if name.startswith(('lowerleg','upperleg')):t.align_roll(V((0,-1,0)))
for name,info in bones.items():
 if name==merged(name) and info['parent']:eb[name].parent=eb[merged(info['parent'])]
b.ops.object.mode_set(mode='OBJECT')
body=parent(form('Traveller | 13,380 vertex base',verts[:13380],faces,[skin,indigo,cotton]),rig)
for q in body.data.polygons:
 x,y,z=q.center
 if .91<z<1.459 and abs(x)<.19: q.material_index=1
 elif .48<z<=.91 and abs(x)<.25:q.material_index=2
for name,items in weights.items():
 n=merged(name)
 if n not in rig.data.bones:continue
 g=body.vertex_groups.get(n) or body.vertex_groups.new(name=n)
 for i,w in items:
  if i<13380:g.add([i],w,'ADD')
def bind(o):
 mod=o.modifiers.new('Skinning','ARMATURE');mod.object=rig;mod.use_deform_preserve_volume=True
bind(body);smooth(body)
# Fluted, wrapped overgarments. Hem moves with the lead leg.
def wrap(name,rows,col,bindname,hem,steps=72):
 v=[];f=[]
 for j,(z,w,d,y) in enumerate(rows):
  for i in range(steps):
   a=i*2*pi/steps;r=1+.013*sin(13*a+z*5)+.009*cos(21*a+z*8)
   if name in ('Mundu','Tunic','Stole'):
    r+=.035*sin(14*a+2.1*sin(z*7))+.023*sin(24*a-z*6)+.017*sin(8*a-z*5)
   v.append((w*r*cos(a),y+d*r*sin(a),z+.006*cos(5*a+z*4)))
   if j:
    t=(j-1)*steps+i;u=(j-1)*steps+(i+1)%steps;f.append((t,u,u+steps,t+steps))
 o=parent(form(name,v,f,[col,hem]),rig)
 for q in o.data.polygons:
  if q.index//steps in [1,len(rows)-3] and name!='Head wrap':q.material_index=1
 o.vertex_groups.new(name=bindname).add(list(range(len(v))),1,'REPLACE')
 if name=='Mundu':
  o.shape_key_add(name='Rest')
  for sign in (-1,1):
   key=o.shape_key_add(name='Stride '+str(sign))
   for pt in key.data:
    x,y,z=pt.co
    pt.co.y-=max(0,(.87-z)/.44)*(.069*sign*sin(x*6)+.009)
   anim(key,'value',f'max(0,{sign}*cos((frame-1)*pi/14))')
 bind(o);smooth(o);o.modifiers.new('Selvedge','SOLIDIFY').thickness=.003
 return o
wrap('Mundu',[(.312,.242,.286,-.036),(.334,.245,.283,-.04),(.348,.246,.281,-.041),(.59,.235,.231,-.06),(.8,.225,.17,-.017),(.921,.196,.162,-.035),(.94,.193,.158,-.035)],cotton,'root',dyes[3])
wrap('Tunic',[(.816,.25,.204,-.02),(.838,.248,.208,-.02),(.847,.249,.206,-.02),(.95,.216,.19,-.025),(1.09,.168,.124,-.064),(1.23,.172,.135,-.057),(1.33,.199,.142,-.041),(1.406,.22,.116,-.019),(1.455,.168,.108,-.029),(1.48,.081,.086,-.051)],indigo,'spine03',dyes[3])
wrap('Head wrap',[(1.607,.088,.105,-.066),(1.635,.111,.123,-.066),(1.65,.115,.127,-.066),(1.679,.132,.137,-.066),(1.725,.127,.138,-.066),(1.77,.103,.108,-.064),(1.791,.061,.08,-.064),(1.796,.001,.001,-.064)],cotton,'head',dyes[3])
# Overlapping, oblique turns of the headcloth
for j in range(5):
 v=[];f=[]
 for k in range(7):
  for i in range(64):
   a=i*pi/32;r=1-.018*cos(k*pi/3)+.013*sin(8*a+.52*j)+.003*k-.03*(j-2)**2
   z=1.622+.022*j+.009*k+.037*cos(a+.87*j)+.004*cos(3*a)
   v.append((.129*r*cos(a),-.068+.146*r*sin(a),z))
   if k:
    t=(k-1)*64+i;u=(k-1)*64+(i+1)%64;f.append((t,u,u+64,t+64))
 o=parent(form('Wrapped fold',v,f,[cotton,dyes[1]]),rig)
 for q in o.data.polygons:
  if q.index//64==1 and j in (0,4):q.material_index=1
 o.vertex_groups.new(name='head').add(list(range(len(v))),1,'REPLACE')
 bind(o);smooth(o);o.modifiers.new('Edge','SOLIDIFY').thickness=.004
for side,sign in [('L',1),('R',-1)]:
 v=[];f=[]
 a=rig.data.bones['upperarm01.'+side].head_local;c=rig.data.bones['upperarm01.'+side].tail_local
 axis=(c-a).normalized();u=axis.orthogonal().normalized();q=axis.cross(u)
 for j,(t,r) in enumerate([(-.19,.04),(.12,.081),(.37,.077),(.57,.072),(.61,.073),(.64,.073),(.65,.073)]):
  for i in range(36):
   phi=i*pi/18
   v.append(a.lerp(c,t)+(cos(phi)*u+sin(phi)*q)*r*(1+.025*sin(phi*9)))
   if j:
    k=(j-1)*36+i;l=(j-1)*36+(i+1)%36;f.append((k,l,l+36,k+36))
 o=parent(form('Sleeve',v,f,[indigo,dyes[3]]),rig)
 for poly in o.data.polygons:
  if poly.index//36==4:poly.material_index=1
 o.vertex_groups.new(name='upperarm01.'+side).add(list(range(len(v))),1,'REPLACE')
 bind(o);smooth(o);o.modifiers.new('Sleeve edge','SOLIDIFY').thickness=.003
wrap('Stole',[(1.365,.212,.139,-.029),(1.379,.223,.144,-.029),(1.398,.217,.143,-.031),(1.427,.219,.144,-.033),(1.457,.186,.139,-.04),(1.494,.118,.112,-.05),(1.514,.089,.091,-.05)],madder,'spine01',dyes[3])
# Free end with pinning and physical bending
v=[];f=[]
for j in range(29):
 for i in range(11):
  v.append((-.144+.015*i,.128+.009*cos(i*2+.15*j)+.0022*j,1.416-j*.0168))
  if i*j:
   k=j*11+i;f.append((k-12,k-11,k,k-1))
scarf=parent(form('Shoulder cloth • simulated',v,f,[madder,dyes[3]]),rig)
for q in scarf.data.polygons:
 if q.index%10 in (0,9) or q.index//10 in (24,26):q.material_index=1
scarf.vertex_groups.new(name='Pins').add(list(range(33)),1,'REPLACE')
scarf.vertex_groups.new(name='spine01').add(list(range(len(v))),1,'REPLACE')
bind(scarf)
cloth=scarf.modifiers.new('Cloth • shoulder pins','CLOTH')
cloth.settings.quality=6;cloth.settings.air_damping=.4;cloth.settings.mass=.18;cloth.settings.vertex_group_mass='Pins';cloth.settings.bending_stiffness=.65
cloth.point_cache.frame_end=S.frame_end
# Keep the hanging scarf outside the torso. Limit collision work to the lead actor.
cloth.collision_settings.use_collision=True
cloth.collision_settings.distance_min=.006
cloth.collision_settings.collision_quality=5
tunic=next(ob for ob in rig.children if ob.name=='Tunic')
tunic.modifiers.new('Shoulder contact','COLLISION')
tunic.collision.thickness_outer=.006
smooth(scarf);scarf.modifiers.new('Weave','SOLIDIFY').thickness=.002
exec((D/'src/cloth_contact.py').read_text())
pb=rig.pose.bones
def key(o,attr,i):o.keyframe_insert(data_path=attr,frame=i)
def pose(n,rx,ry,rz,frame):
 bone=pb[n];rot=bone.bone.matrix_local.to_quaternion()
 bone.rotation_quaternion=rot.inverted() @ (Quaternion((1,0,0),rx) @ Quaternion((0,1,0),ry) @ Quaternion((0,0,1),rz)) @ rot
 key(bone,'rotation_quaternion',frame)
targets={}
for side in ['L','R']:
 n='lowerleg01.'+side
 target=parent(obj('Foot plant • '+side,None),path);target.empty_display_size=.08
 ik=pb[n].constraints.new('IK');ik.target=target;ik.chain_count=2;ik.use_stretch=False
 pole=parent(obj('Knee guide • '+side,None),path);pole.empty_display_size=.065
 pole.location=(.1 if side=='L' else -.1,-1.4,.47);ik.pole_target=pole;ik.pole_angle=1.23 if side=='L' else 1.88
 lock=pb['foot.'+side].constraints.new('COPY_ROTATION');lock.target=target;lock.owner_space='WORLD';lock.target_space='WORLD'
 targets[side]=target
cam=camera('Shoulder',(-56,164,1.61),(-83,164,1.51),35)
cam.data.dof.use_dof=True;cam.data.dof.aperture_fstop=9;cam.data.dof.focus_distance=3.5
camera('Stride',(-58.55,166.12,1.09),(-58.55,163.62,.9),24)
speed=.94
trail=V((-56.32,164.12,1.59))
for i in range(1,S.frame_end+23):
 t=(i-1)/28;phase=2*pi*t;progress=(i-1)*speed/24
 rig.location=(.022*sin(phase),-progress,-.057-.018*cos(2*phase));key(rig,'location',i)
 pose('spine03',.043,.022*sin(phase),.071*cos(phase),i)
 pose('head',-.024,0,-.043*cos(phase)+.076*sin(.31*phase),i)
 for side,sgn in [('L',1),('R',-1)]:
  f=(t+(0 if sgn==1 else .5))%1
  lift=max(0,(f-.56)/.44);roll=sin(pi*lift)
  shift=(.28-f+lift*lift*(3-2*lift))*28*speed/24
  pole=pb['lowerleg01.'+side].constraints[0].pole_target;pole.location.y=-1.4-progress;key(pole,'location',i)
  ankle=targets[side];ankle.location=(sgn*.093,-progress-shift,.075+.085*roll**1.4)
  ankle.rotation_mode='QUATERNION';ankle.rotation_quaternion=Quaternion((1,0,0),.23*roll) @ rig.data.bones['foot.'+side].matrix_local.to_quaternion()
  key(ankle,'location',i);key(ankle,'rotation_quaternion',i)
  swing=sgn*.255*cos(phase-.18)
  parent_q=Quaternion((1,0,0),.043) @ Quaternion((0,1,0),.022*sin(phase)) @ Quaternion((0,0,1),.071*cos(phase))
  for prefix,vec in [('upperarm01.',(.202*sgn,swing,-1)),('lowerarm01.',(.12*sgn,swing*1.18-.28,-1)),('wrist.',(.045*sgn,swing-.2,-1))]:
   bone=pb[prefix+side];rest=bone.bone.matrix_local.to_quaternion()
   absolute=(bone.bone.tail_local-bone.bone.head_local).rotation_difference(V(vec))
   bone.rotation_quaternion=rest.inverted() @ parent_q.inverted() @ absolute @ rest
   key(bone,'rotation_quaternion',i);parent_q=absolute
  for j in range(2,6):
   for k in range(1,4):pose(f'finger{j}-{k}.'+side,-.034,sgn*.16,0,i)
 target=V((-56.42-progress,164.12+.019*sin(phase-.4),1.59-.012*cos(2*phase)))
 trail=trail.lerp(target,.23);cam.location=trail;aim(cam,(-78-progress,164.6,1.52));key(cam,'location',i);key(cam,'rotation_euler',i)
S.frame_set(1)
# Background figures are linked time-offset walk cycles, with lighter geometry.
section('11  |  Market travellers')
walker_parts=[ob for ob in rig.children if ob.type=='MESH' and ob!=scarf]
for idx,(x,y,heading,offset) in enumerate([(-76,165.22,-1,10),(-85,162.67,1,18),(-91,165.66,-1,7),(-98,164.3,-1,21),(-114,162.9,1,9),(-121,165.03,1,3)]):
 loc=obj('Trader route',None,(x,y,0));loc.rotation_euler.z=heading*pi/2
 sc=[.96,1.04,.94,1,.925,1.025][idx];loc.scale=(sc,sc,sc)
 def copy_action(ob,new):
  if not ob.animation_data:return
  ac=ob.animation_data.action.copy();new.animation_data_create();new.animation_data.action=ac
  for curve in ac.fcurves:
   for pt in curve.keyframe_points:pt.co.x-=offset
   curve.update()
 other=rig.copy();group.objects.link(other);other.parent=loc;copy_action(rig,other)
 for side in ['L','R']:
  ik=other.pose.bones['lowerleg01.'+side].constraints[0]
  target=ik.target.copy();group.objects.link(target);target.parent=loc;copy_action(ik.target,target);ik.target=target
  pole=ik.pole_target.copy();group.objects.link(pole);pole.parent=loc;copy_action(ik.pole_target,pole);ik.pole_target=pole
  other.pose.bones['foot.'+side].constraints[0].target=target
 for ob in walker_parts:
  extra=ob.copy();group.objects.link(extra);extra.parent=other
  for mod in list(extra.modifiers):
   if mod.type=='COLLISION':extra.modifiers.remove(mod);continue
   if mod.type=='ARMATURE':mod.object=other
   if mod.type=='SUBSURF':mod.render_levels=0;mod.levels=0
  for slot in extra.material_slots:
   if slot.material in (indigo,madder,cotton):
    old=slot.material;slot.link='OBJECT'
    slot.material=dyes[(idx+[0,2,4][[indigo,madder,cotton].index(old)])%5]
S.frame_set(1)
print('Rig',len(pb),'bones',len(faces),'faces',flush=True)
