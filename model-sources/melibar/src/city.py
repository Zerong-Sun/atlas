"""Calicut c.1498. Z up, x east, y north. Run with Blender 4.3."""
import bpy as b,math,os,sys,random,json
from math import sin,cos,pi,sqrt,radians
from mathutils import Vector as V
from pathlib import Path
D=Path(__file__).resolve().parents[1]
random.seed(1498)
U=random.uniform; C=random.choice
b.ops.wm.read_factory_settings(use_empty=True)
S=b.context.scene
S.render.engine='CYCLES'
S.cycles.samples=256
S.cycles.use_denoising=True
S.cycles.denoiser='OPENIMAGEDENOISE'
S.cycles.max_bounces=7
S.cycles.diffuse_bounces=3
S.cycles.volume_bounces=1
S.cycles.use_adaptive_sampling=False
S.cycles.adaptive_threshold=.008
S.render.resolution_x=2560;S.render.resolution_y=1440;S.render.resolution_percentage=100
S.render.fps=24;S.frame_end=144
S.view_settings.view_transform='AgX'
S.view_settings.look='AgX - Medium High Contrast'
S.view_settings.exposure=0.45
S.render.image_settings.color_depth='16'
S.render.image_settings.file_format='PNG'
S.world=b.data.worlds.new('Malabar | monsoon break')
S.world.use_nodes=True
bg=S.world.node_tree.nodes.get('Background')
world=S.world;bg.inputs[1].default_value=.79
sky=world.node_tree.nodes.new('ShaderNodeTexEnvironment');sky.location=(-440,170)
sky.image=b.data.images.load(str(D/'textures'/'kloppenheim_01_puresky_4k.hdr'))
coord=world.node_tree.nodes.new('ShaderNodeTexCoord');coord.location=(-1050,160)
turn=world.node_tree.nodes.new('ShaderNodeMapping');turn.location=(-790,180)
turn.inputs['Rotation'].default_value[2]=2.12
world.node_tree.links.new(coord.outputs['Generated'],turn.inputs[0])
world.node_tree.links.new(turn.outputs[0],sky.inputs[0])
world.node_tree.links.new(sky.outputs['Color'],bg.inputs[0])
groups={}
def section(name):
 global group
 if name not in groups:
  groups[name]=b.data.collections.new(name);S.collection.children.link(groups[name])
 group=groups[name]
def obj(name,data,loc=(0,0,0)):
 o=b.data.objects.new(name,data);group.objects.link(o);o.location=loc;return o
def aim(o,target):
 o.rotation_euler=(V(target)-o.location).to_track_quat('-Z','Y').to_euler()
def mat(name,color,rough=.65):
 m=b.data.materials.new(name);m.use_nodes=True
 m.diffuse_color=(*color,1)
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1)
 p.inputs['Roughness'].default_value=rough
 return m,p
def node(m,t,x,y):
 n=m.node_tree.nodes.new('ShaderNode'+t);n.location=(x,y);return n
def link(m,n,a,p,k):m.node_tree.links.new(n.outputs[a],p.inputs[k])
def anim(o,k,expr,index=-1):o.driver_add(k,index).driver.expression=expr
def scan(name,asset,span,tone,wet=.78):
 m,p=mat(name,tone)
 p.location=(440,240);m.node_tree.nodes.get('Material Output').location=(790,200)
 tc=node(m,'TexCoord',-1450,300)
 scale=node(m,'VectorMath',-1200,300);scale.operation='SCALE';scale.inputs['Scale'].default_value=1/span
 link(m,tc,'UV',scale,0)
 for i,(key,slot) in enumerate([('Diffuse','Base Color'),('Rough','Roughness'),('nor_gl','Normal')]):
  t=node(m,'TexImage',-940,540-i*350)
  t.image=b.data.images.load(str(D/'textures'/(asset+'_'+key+'.jpg')),check_existing=True)
  link(m,scale,0,t,0)
  if i:t.image.colorspace_settings.name='Non-Color'
  if i==0:
   a=node(m,'MixRGB',-600,530);a.blend_type='MULTIPLY';a.inputs[0].default_value=1;a.inputs[2].default_value=(*tone,1);link(m,t,0,a,1)
   f=node(m,'TexNoise',-900,910);f.inputs['Scale'].default_value=.55;f.inputs['Detail'].default_value=6
   link(m,tc,'Object',f,0)
   r=node(m,'ValToRGB',-610,900);r.color_ramp.elements[0].position=.28;r.color_ramp.elements[0].color=(.27,.31,.21,1)
   r.color_ramp.elements[1].position=.63;link(m,f,0,r,0)
   n=node(m,'MixRGB',-220,520);n.blend_type='MULTIPLY';n.inputs[0].default_value=.78
   link(m,a,0,n,1);link(m,r,0,n,2)
  elif i==1:
   n=node(m,'Math',-520,130);n.operation='MULTIPLY';n.inputs[1].default_value=wet;link(m,t,0,n,0)
  else:
   n=node(m,'NormalMap',-520,-200);n.inputs[0].default_value=.75;link(m,t,0,n,1)
  link(m,n,0,p,slot)
 return m
def solid(*args):return mat(*args)[0]
wood=scan('01 | Oiled jackwood','rough_wood',1.25,(.53,.34,.226),.63)
beam=scan('02 | Worn timber','rough_wood',.86,(.94,.69,.44))
lime=scan('03 | Limewash & algae','worn_mossy_plasterwall',3.4,(1,.91,.73))
stone=scan('04 | Wet plinth','mossy_stone_wall',2.85,(.56,.49,.41),.67)
tile=scan('05 | Fired clay','clay_roof_tiles_02',2.7,(.52,.414,.333),.61)
palm=scan('06 | Palm leaf weave proxy','thatch_roof_angled',1.35,(.7,.55,.4))
soil=scan('07 | Rain soaked earth','brown_mud_02',2.65,(.52,.47,.42),.82)
sand=scan('08 | Tidal sand','damp_beach_sand',3,(.95,.79,.62))
bark=scan('09 | Coconut trunk','palm_bark',1.9,(.6,.51,.42))
leaf=[solid('Cocos | '+str(i),c,.42) for i,c in enumerate([(.033,.096,.023),(.068,.123,.031),(.022,.083,.024),(.098,.163,.037),(.29,.194,.049)])]
shadow=solid('Deep reveals',(.013,.007,.004))
gold=solid('Hammered brass',(.67,.34,.06),.32);gold.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=.75
dyes=[solid('Cotton | '+str(j),x) for j,x in enumerate([(.43,.075,.029),(.68,.45,.22),(.045,.135,.154),(.56,.28,.054),(.62,.54,.39)])]
def water(name,color,size,amp):
 m,p=mat(name,color,.115)
 p.inputs['IOR'].default_value=1.335;p.inputs['Coat Weight'].default_value=.32
 n=node(m,'TexNoise',-680,80);n.noise_dimensions='4D';n.inputs['Scale'].default_value=size;n.inputs['Detail'].default_value=4
 tc=node(m,'TexCoord',-970,100);link(m,tc,'Object',n,'Vector')
 anim(n.inputs['W'],'default_value','frame*.013')
 bump=node(m,'Bump',-290,-150);bump.inputs['Distance'].default_value=amp;bump.inputs['Strength'].default_value=.42
 link(m,n,0,bump,'Height');link(m,bump,0,p,'Normal')
 return m
sea=water('Arabian Sea',(.023,.082,.09),.66,.35)
pond=water('Chira',(.028,.079,.064),3,.035)
wet=water('Shallow water',(.044,.03,.018),7,.007)
# Each batch has metre UVs, with U along the eave and V uphill.
def start():
 global vv,ff,mm,uv
 vv=[];ff=[];mm=[];uv=[]
def face(m,pts,tex=None):
 j=len(vv);vv.extend(pts);ff.append(tuple(range(j,j+len(pts))));mm.append(m)
 if tex is None:
  a=V(pts[0]);u=(V(pts[1])-a).normalized();v=u.cross(V(pts[-1])-a).normalized().cross(u)
  tex=[(V(pt).dot(u),V(pt).dot(v)) for pt in pts]
 uv.extend(tex)
def end(name,loc=(0,0,0),angle=0,edge=0):
 mesh=b.data.meshes.new(name);mesh.from_pydata(vv,[],ff);mesh.update()
 ids={m:i for i,m in enumerate(dict.fromkeys(mm))}
 for m in ids:mesh.materials.append(m)
 mesh.polygons.foreach_set('material_index',[ids[m] for m in mm])
 layer=mesh.uv_layers.new();layer.data.foreach_set('uv',[a for p in uv for a in p])
 o=obj(name,mesh,loc);o.rotation_euler.z=angle
 if name=='Leaf & cloth • spice stall':
  import bmesh
  bm=bmesh.new();bm.from_mesh(mesh)
  clay=set()
  for poly in bm.faces:
   if mesh.materials[poly.material_index] in pots:
    poly.smooth=True;clay.update(poly.verts)
  if clay:bmesh.ops.remove_doubles(bm,verts=list(clay),dist=.0001)
  bm.to_mesh(mesh);bm.free()
 if edge:
  mod=o.modifiers.new('Weathered corners','BEVEL');mod.width=edge;mod.segments=2;mod.use_clamp_overlap=True;mod.harden_normals=True
 return o
def box(m,x,y,z,w,d,h):
 l=x-w/2;r=x+w/2;s=y-d/2;n=y+d/2
 pts=[(a,c,i) for i in (z,z+h) for a,c in [(l,s),(r,s),(r,n),(l,n)]]
 for inds in [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:face(m,[pts[i] for i in inds])
def rod(m,a,c,r,t=None,N=7):
 a=V(a);c=V(c);axis=(c-a).normalized();e=axis.orthogonal().normalized();f=axis.cross(e);t=r if t is None else t
 ring=[cos(i*2*pi/N)*e+sin(i*2*pi/N)*f for i in range(N)]
 lower=[a+r*q for q in ring];upper=[c+t*q for q in ring]
 for i in range(N):face(m,[lower[i-1],lower[i],upper[i],upper[i-1]])
 face(m,upper);face(m,lower[::-1])
def roof(x,y,z,w,d,h,m,ridge=.0,detail=0):
 # truncation of a hip roof when an upper storey emerges
 a=w/2;f=d/2;g=max(.025,a-f) if not ridge else ridge/2
 R=[(x-a,y-f,z),(x+a,y-f,z),(x+a,y+f,z),(x-a,y+f,z)]
 L=(x-g,y,z+h);H=(x+g,y,z+h)
 for j,(p,q,r) in enumerate([(R[0],R[1],[H,L]),(R[1],R[2],[H]),(R[2],R[3],[L,H]),(R[3],R[0],[L])]):
  face(m,[p,q]+r)
  rod(wood,p,q,.099,N=5)
  if detail:
   rod(beam,V(p)-V((0,0,.14)),V(q)-V((0,0,.14)),.052,N=5)
   rod(m,p,r[-1],.123,N=7)
   for k in range(int((V(p)-V(q)).length/.34)):
    b0=V(p).lerp(V(q),(k+.5)/int((V(p)-V(q)).length/.34))
    b1=b0.lerp(V((x,y,z+h)),.36)
    rod(wood,b0-V((0,0,.13)),b1-V((0,0,.13)),.06,N=4)
 rod(m,L,H,.155)
 if detail:
  for q in (V(L),V(H)):
   rod(wood,q,q+V((0,0,.45)),.105,.045)
   rod(gold,q+V((0,0,.43)),q+V((0,0,.74)),.074,.008)
def post(x,y,z,h):
 box(wood,x,y,z,.21,.21,h)
 for base,width,ht,m in [(0,.36,.24,stone),(.24,.27,.09,beam),(h-.46,.26,.16,beam),(h-.3,.36,.115,wood),(h-.185,.46,.15,beam)]:
  box(m,x,y,z+base,width,width,ht)
 for s in (-1,1):rod(wood,(x,y,z+h-.61),(x+s*.65,y,z+h-.05),.075,N=4)
def shrine(name,x,y,w,d,levels,base=1.05,angle=0,temple=False):
 start()
 for i in range(4):box(stone,0,0,i*base/4,w+1.5-i*.35,d+1.5-i*.35,base/4)
 for i in range(7):box(stone,0,-d/2-2.8+i*.34,0,5,.42,base*(i+1)/7)
 z=base
 for l in range(levels):
  h=3.78 if not l else 2.85
  box(lime if not l else wood,0,0,z,w-2.6,d-2.65,h)
  for s in [-1,1]:
   if l:
    box(beam,0,s*(d/2-.26),z+.62,w-.32,.16,.13)
    box(wood,0,s*(d/2-.26),z+.89,w-.32,.18,.1)
    for j in range(int(w*3)):
     box(wood,(j/3-w/2+.24),s*(d/2-.26),z+.28,.091,.085,.56)
   n=max(3,int(w/2.6)|1)
   for i in range(n):
    u=(i-(n-1)/2)*(w-2.1)/n
    v=s*(d/2-1.305)
    box(wood,u,v,z+.08,1.65,.15,h-.24)
    box(shadow,u,v+s*.092,z+.17,1.32,.07,h-.64)
    if l or i!=n//2:
     for k in range(-4,5):box(beam,u+.14*k,v+s*.134,z+.2,.057,.076,h-.7)
    for k in range(3):box(beam,u,v+s*.112,z+h-.49+.123*k,1.52+.105*k,.125,.073)
   for i in range(n+1):post((i/n-.5)*(w-.44),s*(d/2-.22),z,h)
   for i in range(1,6):
    v=(i/6-.5)*(d-.44)
    post(s*(w/2-.22),v,z,h)
    box(shadow,s*(w/2-1.29),v,z+.57,.12,1.3,h-1.04)
    for k in range(-3,4):box(beam,s*(w/2-1.2),v+k*.175,z+.56,.083,.066,h-1.02)
   box(wood,0,s*(d/2-.22),z+h-.17,w+.5,.33,.29)
   box(wood,s*(w/2-.22),0,z+h-.17,.33,d,.29)
  z+=h
  roof(0,0,z,w+2.7,d+2.7,(d+2.7)*.32,tile,detail=1)
  if l<levels-1:
   # upper walls emerge from the lower slope
   w*=.79;d*=.79
   box(wood,0,0,z,w,d,1.86)
   z+=1.84
  elif temple:
   for t in [-2,0,2]:rod(gold,(t,0,z+(d+2.7)*.32),(t,0,z+(d+2.7)*.32+1.45),.31,.028)
 return end(name,(x,y,0),angle)
section('01  |  Coast, Kallayi & water gardens')
def rect(m,x1,y1,x2,y2,z):face(m,[(x1,y1,z),(x2,y1,z),(x2,y2,z),(x1,y2,z)])
start()
rect(sea,-7000,-5800,1800,5200,-1.15)
rect(pond,-179,-402,1800,-318,-2.0)
rect(soil,-177,-1900,1800,-398,0)
rect(soil,-177,650,1800,2000,0)
rect(soil,780,-325,1800,650,0)
for y0,y1 in [(-1900,-398),(-325,2000)]:
 for j in range(90):
  y=y0+(y1-y0)*j/90;yn=y+(y1-y0)/90
  def coast(y):return -216+6*sin(.024*y)+2*sin(.12*y)
  face(sand,[(coast(y),y,-1.38),(-177,y,0),(-177,yn,0),(coast(yn),yn,-1.38)])

# ground divided at the three tanks. Soil not under water.
tanks=[(0,0,70,52),(277,420,138,116),(483,42,52,50)]
bounds=sorted(set([-177,780]+[x+i*w/2 for x,y,w,h in tanks for i in (-1,1)]))
for l,r in zip(bounds,bounds[1:]):
 cuts=[(y-h/2,y+h/2) for x,y,w,h in tanks if l<=x<=r]
 if cuts:rect(soil,l,-325,r,cuts[0][0],0);rect(soil,l,cuts[0][1],r,650,0)
 else:rect(soil,l,-325,r,650,0)
for x,y,w,d in tanks:
 rect(pond,x-w/2,y-d/2,x+w/2,y+d/2,-.84)
 for j in range(7):
  for s in [-1,1]:
   box(stone,x+s*(w/2-.38*j-.2),y,-1.42,.42,d-.76*j,1.5-.167*j)
   box(stone,x,y+s*(d/2-.38*j-.2),-1.42,w-.76*j,.42,1.5-.167*j)
end('Tidal strand • river • stepped tanks')
start()
def green_edge(x,y,w,d,h):
 for j in range(18):
  def g(k):
   a=k*2*pi/18;r=1+.22*sin(3*a+y)+.13*sin(7*a+x)
   return (x+r*w*cos(a),y+r*d*sin(a),h)
  face(cover,[(x,y,h),g(j),g(j+1)])
cover=scan('Ground | Garden loam','brown_mud_02',4.53,(.41,.64,.24),.92)
rng=random.Random(19)
for j in range(1800):
 x=rng.uniform(-170,920);y=rng.uniform(-320,810)
 if any(abs(x-u)<w/2+24 and abs(y-v)<d/2+24 for u,v,w,d in tanks) or abs(x+64)<123 and abs(y-164)<56:continue
 if min(abs(y-164),abs(x-133-14*sin(y*.017)),abs(x+93-8*sin(y*.03)),abs(y+114-13*sin(x*.02)),abs(y-318-11*sin(x*.016)))<17:continue
 green_edge(x,y,rng.uniform(9,24),rng.uniform(8,19),.004+j*.000003)
for j in range(125):
 x=-177+10*j
 for side in [-1,1]:
  y=-325 if side==1 else -398
  def bank(t,r):
   u=x+10*t
   return (u,y-side*((10+8*sin(u*.014)+3*sin(u*.07))*(1 if side==1 else .74)+r),-.01-r*.17)
  def inland(t):return (x+10*t,y+side*2,.019)
  if j==0:
   inner=bank(0,0);outer=bank(0,8)
   def fan(t):
    a=t*pi/2
    return (-177+(coast(y)+177)*sin(a),y+(outer[1]-y)*cos(a),outer[2]-.01*sin(a))
   for k in range(20):
    face(sand,[inner,fan(k/20),fan((k+1)/20)])
   face(sand,[inner,fan(1),(-177,y,0)])
  face(soil,[inland(0),inland(1),bank(1,0),bank(0,0)])
  face(sand,[bank(0,0),bank(1,0),bank(1,8),bank(0,8)])
end('River shoals & garden clearings')
section('02  |  Kuttichira')
exec((D/'src/landmarks.py').read_text())
shrine('Jama Palli • prayer hall',53,6,25,19,2,angle=-pi/2)
shrine('Muchundi • raised double roof',39,-51,15,11,2,1.5,-.55)
section('03  |  Tali & the royal compounds')
# Carved triangular gable at Muchundi, above the roof line
start()
for i in (-1,1):
 face(wood,[(-3,-4.32,9.1),(3,-4.32,9.1),(0,-4.32,12.06)])
 rod(beam,(3.2*i,-4.42,9.04),(0,-4.42,12.19),.14)
 rod(beam,(3.2*i,-4.4,9.11),(3.2*i,0,9.11),.11)
 for j in range(1,11):rod(beam,(i*j*.24,-4.45,9.1),(i*j*.24,-4.45,11.96-j*.24),.042)
end('Muchundi • decorated gable',(39,-51,0),-.55)

tali_sanctum();temple_lights()
shrine('Tali • gateway',526,117,17,10,2,angle=pi/2)
shrine('Palace • audience hall',326,247,41,25,3,1.6)
shrine('Ampati • courtyard',365,107,30,18,2)
def court(x,y,w,d):
 start()
 for s in [-1,1]:
  box(lime,s*w/2,0,0,.58,d,2.15)
  box(tile,s*w/2,0,2.15,.75,d,.24)
  for t in [-1,1]:
   box(lime,t*(w/4+2),s*d/2,0,w/2-4,.53,2.15);box(tile,t*(w/4+2),s*d/2,2.15,w/2-4,.73,.24)
  roof(0,s*d/2,3.7,12,6,2.5,tile)
  for t in [-1,1]:box(wood,t*3.8,s*d/2,0,.5,1.2,3.8)
 end('Walled court',(x,y,0))
court(485,117,78,74);court(326,247,147,118);court(365,107,78,68)
start()
# stone lamps & carved stone courses
for i in (-1,1):
 for j in range(4):
  x=498+j*3.2;y=117+4*i
  rod(stone,(x,y,0),(x,y,1.84),.26,.117,12)
  for k in range(4):
   z=.72+.32*k
   rod(gold,(x,y,z),(x,y,z+.08),.12,.36-.036*k,16)
for i in (-1,1):
 for a in range(9):
  x=326+i*3.2;y=221+a*1.21
  rod(stone,(x,y,0),(x,y,.5),.15,.145,8)
  rod(beam,(x,y,.5),(x,y,1.35),.094,.08)
  rod(gold,(x,y,1.35),(x,y,1.6),.085,.008)
box(stone,326,226,.01,5.64,12,.07)
for side in (-1,1):
 for j in range(3):
  x=326+side*6.3;y=227+j*2.8
  post(x,y,.04,4.4)
 roof(326+side*6.3,229.8,4.43,4.4,8.6,2.2,tile,detail=1)
rod(gold,(508,117,0),(508,117,16),.23,.12,12)
for j in range(5):rod(gold,(508,117,12+j*.66),(508,117,12.14+j*.66),.45,.36)
end('Temple flagstaff')
def house(w,d,h,m,detail=False):
 start()
 box(stone,0,0,0,w+.5,d+.55,.48)
 box(lime,0,.52,.48,w,d-1.04,h-.48)
 roof(0,0,h,w+1.8,d+2,h*.73,m,detail=detail)
 for s in [-1,1]:
  box(wood,s*(w/2-.2),-d/2,.45,.19,.22,h-.45)
  box(wood,s*(w/2+.028),0,1.23,.12,1.36,1.13)
  box(shadow,s*(w/2+.093),0,1.3,.03,1.16,.93)
  box(wood,s*w*.29,-d/2+1.005,1.14,1.31,.14,1.35)
  box(shadow,s*w*.29,-d/2+.923,1.2,1.12,.05,1.2)
  for j in range(-2,3):box(beam,s*w*.29+.185*j,-d/2+.88,1.2,.048,.07,1.2)
 box(wood,0,-d/2+1,.46,1.73,.19,2.59);box(shadow,0,-d/2+.88,.49,1.39,.12,2.35)
 box(wood,0,-d/2,h-.25,w,.23,.32)
 for j in range(2):box(stone,0,-d/2-.79+j*.32,0,2.1,.45,.16*(j+1))
 if detail:
  for s in [-1,1]:post(s*1.48,-d/2,.48,h-.48)
  for j in range(13):
   x=(j-6)*w/13
   box(beam,x,d/2,h-.7,.11,.08,.7)
 return end('Veranda',edge=.012 if detail else 0)
def clone(mesh,name,x,y,z=0,a=0,k=1):
 o=obj(name,mesh,(x,y,z));o.rotation_euler.z=a;o.scale=(k,k,k);return o
def template(o):
 mesh=o.data;b.data.objects.remove(o,do_unlink=True);return mesh
types=[template(house(U(7,11),U(5.4,8),U(3.1,4.22),palm if i<6 else tile)) for i in range(8)]
# Spice stalls, stacked trays and awnings
pots=[]
for k,col in enumerate([(.27,.102,.051),(.128,.051,.022),(.35,.19,.098),(.23,.15,.1)]):
 m,p=mat('Wheel thrown • '+str(k),col,.51)
 n=node(m,'TexNoise',-590,-140);n.inputs['Scale'].default_value=122
 bump=node(m,'Bump',-310,-160);bump.inputs['Strength'].default_value=.28;bump.inputs['Distance'].default_value=.007
 link(m,n,0,bump,'Height');link(m,bump,0,p,'Normal')
 attr=node(m,'TexCoord',-1150,440)
 marbling=node(m,'TexNoise',-940,440)
 marbling.inputs['Scale'].default_value=8.1;marbling.inputs['Detail'].default_value=6.
 link(m,attr,'Object',marbling,0);link(m,attr,'Object',n,0)
 tint=node(m,'ValToRGB',-653,486)
 tint.color_ramp.elements[0].position=.296
 tint.color_ramp.elements[0].color=tuple(c*.51 for c in col)+(1,)
 tint.color_ramp.elements[1].position=.69
 tint.color_ramp.elements[1].color=tuple(c*1.13 for c in col)+(1,)
 link(m,marbling,0,tint,0);link(m,tint,0,p,'Base Color')
 pots.append(m)
def vessel(x,y,r,h,m):
 profile=[(.6,0),(.69,.025),(.71,.074),(.89,.21),(.982,.34),(1,.45),(.976,.54),(.9,.63),(.7,.73),(.45,.8),(.39,.86),(.39,.92),(.47,.94),(.5,.97),(.47,1),(.37,1),(.31,.94),(.34,.81),(.56,.72),(.63,.48),(.025,.45)]
 for k,((u,a),(v,c)) in enumerate(zip(profile,profile[1:])):
  def pt(q,t,z):return (x+r*t*cos(q*pi/16),y+r*t*sin(q*pi/16),h*z)
  for j in range(32):face(shadow if k>=18 else m,[pt(j,u,a),pt(j+1,u,a),pt(j+1,v,c),pt(j,v,c)])
def shop(i):
 w=U(6.3,7.05);d=6.6;h=U(3.17,4.36)
 o=house(w,d,h,palm,True);start()
 for s in (-1,1):
  rod(beam,(s*3.05,-5.55,0),(s*3.05,-5.55,2.53),.061)
  rod(beam,(s*3.05,-5.55,2.24),(s*3.05,-3.15,3.05),.045)
 rod(wood,(-3.19,-5.56,2.28),(3.19,-5.56,2.28),.055)
 col=C(dyes);stripe=C([dyes[4],dyes[3],dyes[1]])
 def canopy(u,v):
  return ((u-.5)*6.14,-3.19-2.43*v,3.15-.86*v-.15*sin(v*pi)-.15*sin(pi*u)+.024*cos(34*u))
 for j in range(32):
  u=j/32;t=(j+1)/32;m=stripe if j in (1,3,28,30) else col
  for k in range(7):
   a=k/7;c=(k+1)/7
   face(m,[canopy(u,a),canopy(u,c),canopy(t,c),canopy(t,a)])
  p=V(canopy(u,1));q=V(canopy(t,1));down=V((0,0,U(.1,.17)))
  face(m,[p,p-down,q-down,q])
 for l in [-1,1]:
  x=1.58*l
  if U(0,1)<.43:
   for k in range(6):
    col=C(dyes)
    rod(col,(x-.83+.044*k,-4.89,.117*k+.875),(x+.83-.071*k,-4.89,.117*k+.875),.074,N=14)
    for a in (-.51,.51):rod(beam,(x+a,-4.89,.117*k+.875),(x+a+.035,-4.89,.117*k+.875),.076,N=14)
   box(beam,x,-4.82,.69,1.94,1.22,.13)
   for t in (-1,1):box(wood,x+t*.71,-4.82,.015,.16,.94,.7)
   for j in range(4):
    u=x+U(-.56,.56)
    rod(beam,(u,-4.76,1.12),(u,-5.21,1.64),.118,N=12)
  else:
   box(wood,x,-4.65,.69,2.32,1.14,.105)
   for s in [-1,1]:
    for t in [-1,1]:box(beam,x+s*.98,-4.65+t*.45,0,.083,.083,.7)
   for j in range(3):
    u=x+.71*(j-1);r=U(.25,.35);y=U(-4.92,-4.46)
    rod(beam,(u,y,.79),(u,y,1.03),r*.77,r,14)
    for f in range(4):rod(wood,(u,y,.815+.055*f),(u,y,.829+.055*f),r*(.82+.059*f),N=16)
    rod(C([shadow,dyes[3],dyes[0],leaf[3]]),(u,y,1.03),(u,y,1.21),r*.94,.055,14)
  if U(0,1)<.78:
   hue=C(dyes);u=2.62*l;bottom=U(.4,1.4)
   for t in range(22):
    def pleat(k,z):
     return (u+.035*k*l,-5.4+.055*sin(1.4*k)-.07*z,2.41-z*(2.41-bottom+.063*cos(k*.93)))
    for e,f in [(0,.82),(.82,.85),(.85,.91),(.91,.945),(.945,1)]:
     face(dyes[4] if e in (.82,.91) else hue,[pleat(t,e),pleat(t+1,e),pleat(t+1,f),pleat(t,f)])
  if U(0,1)<.7:
   for j in range(3):
    u=U(.45,2.93)*l;v=U(-6.27,-5.82);r=U(.19,.34);height=U(.43,.81)
    vessel((.8+j*.83)*l,v,r,height,C(pots))
 # Hanging fibre ties and braided bunches under the awning
 local=random.Random(i*151+int(h*100))
 for l in (-1,1):
  for j in range(7):
   x=3.05*l
   rod(beam,(x,-5.55,2.11+j*.021),(x,-5.55,2.123+j*.021),.069,N=9)
  if local.random()<.58:
   for k in range(4):
    x=l*(1.12+.23*k);v=-5.18
    base=local.uniform(1.46,1.95);tone=local.choice([dyes[0],dyes[1],dyes[3]])
    rod(beam,(x,v,base),(x,v,2.46),.008)
    for j in range(14):
     a=V((x,v,base+j*.022));t=j*2.4
     rod(tone,a,a+V((.062*sin(t),.062*cos(t),-.066)),.035,.009,N=5)
 return (o,end('Leaf & cloth • spice stall'))
section('04  |  Valiyangadi & godowns')
for s in [-1,1]:
 for j in range(23):
  x=-155+j*8.35
  offset=U(-.77,.77);theta=U(-.074,.074)
  for o in shop(j):
   o.location=(x,164+9.1*s+offset,0);o.rotation_euler.z=(pi if s<0 else 0)+theta
 for j in range(10):
  o=house(13,9,U(3.7,4.3),palm,True);o.location=(-152+j*16,164+24*s,0);o.rotation_euler.z=pi if s<0 else 0
section('05  |  Residential gardens & peripheral hamlets')
def clear(x,y,r=0):
 if any(abs(x-a)<w+r and abs(y-c)<h+r for a,c,w,h in [(0,5,72,72),(-62,164,109,33),(485,111,49,55),(326,247,82,68),(365,107,47,42)]+[(x,y,w/2+5,h/2+5) for x,y,w,h in tanks]):return False
 if min(abs(y-164),abs(x-133-14*sin(y*.017)),abs(x+93-8*sin(y*.03)),abs(y+114-13*sin(x*.02)),abs(y-318-11*sin(x*.016)))<3+r:return False
 return True
lots={}
for j in range(53):
 for k in range(49):
  x=-166+19*k+U(-1.9,1.9)+3*sin(j*.36);y=-311+18*j+U(-2,2)+4*cos(.4*k)
  if not clear(x,y,8) or U(0,1)>(.86 if x<225 and -205<y<455 else .41):continue
  lots[j,k]=(x,y)
  clone(C(types),'Garden house',x,y,0,C([0,pi/2,pi,-pi/2])+U(-.19,.19),U(.79,1.15))
  if U(0,1)<.38:
   start()
   for s in [-1,1]:box(stone,s*7.6,0,0,.26,14,.94)
   box(stone,0,7,0,15.4,.24,.94)
   end('Garden wall',(x,y,0))
for x,y,w,d in [(326,247,147,118),(365,107,78,68),(485,117,78,74)]:
 for a in (-1,1):
  for k in (-1,0,1):
   if x==485 and a==1:continue
   clone(types[6],'Side pavilion',x+a*(w/2-10),y+k*(d*.235),0,a*pi/2,1.46)
 for a in (-1,1):
  for k in (-1,1):clone(types[7],'Gate court',x+k*w*.21,y+a*(d/2-9),0,0,1.29)
for y in (-302,-425):
 for j in range(21):clone(C(types),'River landing',-154+j*26,y+U(-9,9),0,0 if y>-400 else pi,1.36)
print('Garden dwellings:',len(lots),flush=True)
section('06  |  Coconut gardens')
def coco(fine):
 start()
 lean=U(.65,2.5);h=U(10,17)
 def point(t):return V((lean*(1-cos(t*pi*.7)),.23*sin(t*pi),h*t))
 for j in range(10):
  a=j/10;c=a+.1
  rod(bark,point(a),point(c),.24-.11*a,.24-.11*c,N=9 if fine else 5)
  if fine:
   for k in range(4):rod(wood,point(a+k*.025),point(a+k*.025+.0024),.245-.11*a,N=9)
 trunk=template(end('Cocos • trunk'));start()
 for j in range(20 if fine else 12):
  angle=j*2.4+U(-.24,.24);v=V((cos(angle),sin(angle),0));n=V((-v.y,v.x,0))
  z=V((0,0,1));length=U(3.6,5.3);slope=(j%5)*.42-.14
  m=C(leaf[:4]) if slope>0 else C([leaf[2],leaf[4]])
  def p(t):return v*(length*t*(1.03-slope*.23))+z*(length*(slope*t-.70*t*t))
  if fine:
   for k in range(9):rod(leaf[1],p(k/9),p((k+1)/9),.049-.004*k,.045-.004*k,4)
  K=35 if fine else 9
  for side in (-1,1):
   for k in range(K):
    t=.06+.93*k/K
    span=.75*sin(pi*t)**.58*U(.75,1.13)
    a=p(t);c=p(t+.96/K)
    out=(side*n*.86+v*.53-z*U(.36,.95))*span
    if fine:
     # Split tapered leaflets along a drooping midrib.
     b0=p(t+.39/K);tip=a.lerp(c,.33)+out
     b1=a.lerp(tip,.56)+V((0,0,.082))
     face(m,[a,b0,b1]);face(m,[a,b1,tip])
     face(m,[b0,c,b1]);face(m,[c,tip,b1])
    else:face(m,[a,c,c+out*.87,a+out])
 if fine:
  for i in range(8):
   a=V((.27*cos(i*2.4),.27*sin(i*2.4),-.24+U(-.2,.05)));rod(leaf[1],a,a+V((0,0,.31)),.127,.1)
 return trunk,template(end('Cocos • fronds')),point(1)
palms=[coco(i>=5) for i in range(10)]
def tree(x,y,fine=False,k=None):
 a=U(0,6.28);k=k or U(.62,1.17)
 trunk,crown,p=C(palms[5:] if fine else palms[:5]);o=clone(trunk,'Coconut',x,y,0,a,k)
 t=clone(crown,'Wind • fronds',x+k*(p.x*cos(a)-p.y*sin(a)),y+k*(p.x*sin(a)+p.y*cos(a)),p.z*k,a,k)
 if fine:
  anim(t,'rotation_euler',f'.046*sin(frame*.114+{a})+.022*sin(frame*.057)',0)
  anim(t,'rotation_euler',f'.05*sin(frame*.094+{a})',1)
for (j,k),(x,y) in lots.items():
 for i in range(C([1,2,2,3])):
  tree(x+U(-7,7),y+C([-1,1])*U(6.4,8.4),abs(x)<113 and abs(y)<110)
for j in range(125):
 a=j*pi*2/125
 tree(277+cos(a)*U(107,132),420+sin(a)*U(88,103))
for i in range(600):
 x=U(-170,739);y=U(-303,633)
 if clear(x,y) and not any(abs(x-u)<6 and abs(y-v)<6 for u,v in lots.values()):tree(x,y)
for i in range(300):
 tree(U(-166,760),U(-525,-439));tree(U(-176,-163),U(-309,628))
for xy in [(-30,32),(24,39),(-37,9),(39,-13),(37,31),(-27,52),(21,55),(28,61),(-21,37),(21,32),(-14,-30),(20,-29),(31,-32),(-34,-24),(-43,-35),(-33,25),(-19,-35),(-59,11),(-38,42),(14,-32),(-7,-31)]:tree(*xy,True)
# understorey rosettes
shrubs=[]
for i in range(4):
 start()
 for j in range(23):
  a=j*2.4;v=V((cos(a),sin(a),0));u=V((-v.y,v.x,0));z=V((0,0,1));r=U(.46,1.43);h=U(.51,1.7);m=C(leaf[:4])
  def tip(t,s):return t*v*r+z*(h*(1.65*t-t*t)-.035*abs(s))+u*s*.135*sin(pi*t)
  for k in range(5):
   for s in [-1,1]:face(m,[tip(k/5,0),tip(k/5,s),tip((k+1)/5,s),tip((k+1)/5,0)])
 shrubs.append(template(end('Underplanting')))
for x,y in lots.values():
 for i in range(2):clone(C(shrubs),'Underplanting',x+U(-7,7),y+7,0,U(0,6.28),U(1.4,4))
for i in range(130):
 x=C([U(-41,-35.8),U(35.8,39)]);y=U(-27,31)
 if i%3==0:x=U(-29,30);y=U(-31,-27.4)
 clone(C(shrubs),'Elephant ears',x,y,0,U(0,6.28),U(.28,1.35))
section('07  |  Roadstead & Kallayi craft')
def boat(sail):
 start()
 def hull(t,s,h):
  return V((t*6,s*1.5*(1-t*t)*(.4+h*.6),-.56+h*1.44+.92*t**4))
 for s in [-1,1]:
  for j in range(14):
   a=j/7-1;c=(j+1)/7-1
   for q in range(6):face(wood if q%2==0 else beam,[hull(a,s,q/6),hull(c,s,q/6),hull(c,s,(q+1)/6),hull(a,s,(q+1)/6)])
   rod(beam,hull(a,s,1),hull(c,s,1),.054)
   face(wood,[hull(a,0,.72),hull(c,0,.72),hull(c,s,.72),hull(a,s,.72)])
 if sail:
  rod(wood,(0,0,.2),(0,0,11),.17,.082)
  rod(beam,(-5,0,2),(3,0,12.6),.082)
  for i in range(12):
   def f(t,k):
    a=V((-5+t*8,0,2+10.6*t));return a.lerp(V((5,.2,2)),k)+V((0,-1.2*sin(k*pi)*(1-t),0))
   for j in range(7):face(dyes[4] if i!=2 else dyes[1],[f(i/12,j/7),f((i+1)/12,j/7),f((i+1)/12,(j+1)/7),f(i/12,(j+1)/7)])
  for s in [-1,1]:rod(beam,(s*5,0,1.22),(0,0,10),.028)
 return template(end('Sewn hull'))
cargo=boat(True);canoe=boat(False)
for i in range(32):
 x=U(-590,-260);y=U(-320,590)
 o=clone(cargo if i%4 else canoe,'Trader',x,y,-1.13,U(-1,1),U(1.35,2.67))
 anim(o,'rotation_euler',f'.047*sin(frame*.058+{i})',0)
for i in range(38):clone(canoe,'Lighter',U(-252,-211),U(-280,532),-1.13,U(-1,1),U(.56,1.21))
for i in range(21):clone(canoe,'River canoe',U(-172,700),U(-377,-345),-1.13,U(-.25,.25),U(.5,1.1))
# clusters of garden canopy and groundcover, kept clear of the main trades
start()
for (j,k),(x,y) in lots.items():
 for q in range(2):
  u=x+U(-7,7);v=y+U(-7,7)
  r=U(4,10);m=C(leaf[:3])
  for l in range(10):
   def arc(t):return (u+r*cos(t*pi/5),v+.8*r*sin(t*pi/5),.014)
   face(m,[(u,v,.018),arc(l),arc(l+1)])
end('Garden floors')
# fill the distant tract behind the town
for i in range(1650):
 x=U(-160,1140);y=C([U(-740,-435),U(652,950)])
 clone(C(shrubs),'Distant scrub',x,y,0,U(0,6.28),U(3,10))
for i in range(680):
 clone(C(shrubs),'Eastern cover',U(784,1200),U(-305,658),0,U(0,6.28),U(3,10))
section('08  |  Monsoon')
fog=b.data.materials.new('Sea mist');fog.use_nodes=True;fog.node_tree.nodes.remove(fog.node_tree.nodes.get('Principled BSDF'))
v=node(fog,'VolumeScatter',0,0);v.inputs[0].default_value=(.76,.85,.93,1);v.inputs[1].default_value= .00066;v.inputs[2].default_value=.32
link(fog,v,0,fog.node_tree.nodes.get('Material Output'),'Volume')
start();box(fog,0,80,-5,2100,1900,80);mist=end('Humid lower atmosphere');mist.display_type='WIRE'
light=b.data.lights.new('Sunbreak','SUN');light.energy=3.16;light.angle=.13;light.color=(1,.79,.57)
def bounce(name,location,target,power,diameter,color):
 a=b.data.lights.new(name,'AREA');a.energy=power;a.shape='DISK';a.size=diameter;a.color=color;o=obj(name,a,location);aim(o,target)
bounce('Pond bounce',(4,21,5),(0,39,6),2360,22,(1,.85,.65))
bounce('Market skylight',(-62,164,5),(-63,170,1.4),345,6,(1,.84,.69))
sun=obj('Sunbreak',light,(-64,-63,47));aim(sun,(0,0,0))
# Small pools with broken contours
start()
pools=[]
for i in range(140):
 x,y=(U(-158,33),U(161.4,166.6)) if i<95 else (U(-13,19),U(-35,-26.4))
 a=U(.23,1.7);d=U(.19,.81)
 pools.append((x,y,a,d))
 for j in range(42):
  def outline(t):
   r=1+.14*sin(5*t+x)+.1*sin(9*t+y)+.06*cos(16*t)
   return (x+a*cos(t)*r,y+d*sin(t)*r,.008+i*.000015)
  face(wet,[(x,y,.008+i*.000015),outline(j*pi/21),outline((j+1)*pi/21)])
end('Earth • film of water')
# Mesh waves expand and decay at staggered phases
start()
for j in range(26):
 for a,c,z,h in [(.86,1,0,.017),(1,1.08,.017,0),(.61,.69,0,.009),(.69,.78,.009,0)]:
  def q(k,r,v):return(r*cos(k*pi/13),r*sin(k*pi/13),v)
  face(wet,[q(j,a,z),q(j,c,h),q(j+1,c,h),q(j+1,a,z)])
ring=template(end('Ripple'))
for j in range(245):
 if j<140:x,y,a,d=pools[j];z=.009+j*.000015
 else:x=U(-31,31);y=U(-23,23);z=-.839;d=.95
 o=clone(ring,'Impact',x,y,z)
 t=f'((frame+{U(0,29):.2f})%{U(17,29):.2f})'
 for k in (0,1):anim(o,'scale',f'.012+{min(.009,d*.029):.5f}*{t}',k)
 anim(o,'scale',f'.18*max(0,1-{t}/15)',2)
rain,rp=mat('Rain glints',(.39,.53,.63),.14);rp.inputs['Alpha'].default_value=.41
rp.inputs['Emission Color'].default_value=(.51,.65,.78,1);rp.inputs['Emission Strength'].default_value=.55
for j in range(12):
 start()
 for i in range(980):
  x,y=(U(-104,-47),U(160.6,167.4)) if i%2 else (U(-16,28),U(-35,35))
  a=V((x,y,U(0,14)));c=a+V((-.021,.007,U(.072,.168)));dx=V((.00145,.00145,0))
  face(rain,[a-dx,a+dx,c+dx,c-dx])
 o=end('Rain • drifting band');o.visible_shadow=False
 anim(o,'location',f'-((frame*.37+{j*1.15})%14)',2)
 anim(o,'location',f'.11*((frame*.37+{j*1.15})%14)',0)
bounce('Tali • diffuse court',(505,108,5.1),(490,117,3.1),2280,10,(1,.817,.604))
exec((D/'src/wet_season.py').read_text())
exec((D/'src/landing.py').read_text())
section('09  |  Lenses')
cams={}
def camera(name,loc,to,lens=35):
 data=b.data.cameras.new(name);data.lens=lens;data.clip_end=6500;data.clip_start=.07
 o=obj(name,data,loc);aim(o,to);cams[name]=o;return o
camera('Chira',(27,-29,1.56),(1,42,9.0),37)
camera('Bazaar',(-61.6,165.43,1.45),(-87,163.9,1.956))
camera('Harbour',(-504,72,1082),(82,101,0),31)
camera('Arcade',(-11.6,27.5,1.71),(-2,35.8,2.96),29)
camera('TaliDoor',(497.25,114.84,1.86),(492,117,3.16),24)
camera('Tali',(516,103,1.93),(486,116,6.96),31)
camera('Palace',(350,203,2.1),(326,247,8.6))
camera('Shore',(-194,126,1.46),(-240,162,-.53),35)
camera('River',(-221,-377,5.6),(-98,-341,2.1),38)
camera('Muchundi',(30,-71,1.6),(39,-51,5.95),27)
camera('Mishkal',(-21,-.25,1.67),(0,44,9.68),31)
exec((D/'src/lenses.py').read_text())
S.camera=cams['Chira']
if (D/'src'/'walker.py').exists():exec((D/'src'/'walker.py').read_text())
S.use_nodes=True;nt=S.node_tree;nt.nodes.clear()
a=nt.nodes.new('CompositorNodeRLayers');a.location=(-350,0)
grade=nt.nodes.new('CompositorNodeColorBalance');grade.lift=(.988,.998,1.006);grade.gamma=(1.017,1.005,.981);grade.gain=(1.045,1.015,.97)
out=nt.nodes.new('CompositorNodeComposite');out.location=(330,0);nt.links.new(a.outputs[0],grade.inputs[1]);nt.links.new(grade.outputs[0],out.inputs[0])
S.render.filepath='//frames/Calicut_'
# Camera landmarks anchored in the reconstruction, for the atlas.
from bpy_extras.object_utils import world_to_camera_view
b.context.view_layer.update()
guide={}
for label,point in [('Mishkal',(0,46,19)),('Muchundi',(39,-51,10)),('Jama',(53,6,8)),('Mananchira',(277,420,0)),('Tali',(485,117,11)),('Palace',(326,247,13)),('Bazaar',(-98,164,3)),('Shore',(-250,80,-1)),('River',(180,-366,-1))]:
 v=world_to_camera_view(S,cams['Harbour'],V(point));guide[label]=[round(v.x*100,3),round((1-v.y)*100,3)]
(D/'refs/map.json').write_text(json.dumps(guide,indent=2))
S.frame_set(1)
for area in b.context.screen.areas if b.context.screen else []:
 if area.type=='VIEW_3D':area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.clip_end=5500
print('City ready',len(S.objects),flush=True)
if os.getenv('SAVE'):
 for im in b.data.images:
  if im.source=='FILE' and im.filepath:im.filepath='//textures/'+Path(im.filepath).name
 b.ops.wm.save_as_mainfile(filepath=str(D/'Calicut_1498.blend'),compress=True,relative_remap=False)
if os.getenv('TEST'):
 S.cycles.samples=int(os.getenv('SPP','3'));S.render.resolution_x=int(os.getenv('WIDTH','640'));S.render.resolution_y=S.render.resolution_x*9//16
 S.cycles.max_bounces=3;S.cycles.volume_bounces=1;S.render.image_settings.color_depth='8'
 S.render.use_simplify=True;S.cycles.texture_limit_render='1024'
 S.render.use_persistent_data=True
 for shot in os.environ['TEST'].split(','):
  S.camera=cams[shot]
  for t in range(1,1+int(os.getenv('FRAME','1'))):S.frame_set(t)
  S.render.filepath=str(D/'frames'/(shot+'_'+os.getenv('REV','a')+'.png'))
  b.ops.render.render(write_still=True)
