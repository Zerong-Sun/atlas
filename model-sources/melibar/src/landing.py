"""Cargo at the beach. No fixed pier. Props placed with the sloping foreshore."""
section('07  |  Roadstead & Kallayi craft')
from mathutils.bvhtree import BVHTree
terrain=next(o.data for o in S.objects if o.name.startswith('Tidal strand'))
terrain.calc_loop_triangles()
terrain_bvh=BVHTree.FromPolygons([v.co for v in terrain.vertices],[p.vertices[:] for p in terrain.loop_triangles],all_triangles=True)
def altitude(x,y):
 hit=terrain_bvh.ray_cast(V((x,y,6)),V((0,0,-1)))[0]
 return hit.z
coir=scan('16 | Coir rope','thatch_roof_angled',.165,(.91,.701,.44),.95)
wraps=[scan('17 | Bound matting','thatch_roof_angled',.683,c,.97) for c in [(.73,.59,.373),(.53,.37,.196),(1.1,.85,.54)]]
dockrng=random.Random(220)
def coil(x,y,z,r,h=0,n=24):
 def spot(t):return V((x+r*cos(t*2*pi),y+r*sin(t*2*pi),z+h*t))
 for i in range(n):rod(coir,spot(i/n),spot((i+1)/n),.017,N=5)
def hamper(x,y,z,w,h):
 # Gathered woven sacks with tied necks
 m=dockrng.choice(wraps)
 def loop(t,r,a):
  ang=2*pi*t/24;rr=r*w*(1+.062*sin(5*ang+5*a)+.033*sin(9*ang+a))
  return V((x+rr*cos(ang)+.061*a,y+.795*rr*sin(ang),z+a*h))
 rows=[(.67,0),(.88,.047),(1,.23),(.98,.53),(.895,.74),(.38,.877),(.211,.911),(.378,1)]
 for (r,a),(q,c) in zip(rows,rows[1:]):
  for k in range(24):
   face(m,[loop(k,r,a),loop(k+1,r,a),loop(k+1,q,c),loop(k,q,c)],[(w*u*.25,h*v) for u,v in [(k,a),(k+1,a),(k+1,c),(k,c)]])
 for i in range(2):coil(x+.056,y,z+h*(.874+.024*i),w*(.35-.08*i),n=12)
 face(teak,[loop(i,.364,.994) for i in range(24)])
 for j in range(12):
  p=loop(j*2,.342,.995)
  rod(m,p,p+V((.006*cos(j),.004*sin(j),.023+.012*sin(j))),.008,.002,5)
def bale(x,y,z,w,d,h):
 box(dockrng.choice(wraps),x,y,z,w,d,h)
 for s in [-1,1]:
  for t in [-1,1]:
   rod(coir,(x+s*w*.319,y+t*d*.511,z),(x+s*w*.319,y+t*d*.511,z+h+.013),.016,N=6)
   rod(coir,(x+s*w*.51,y+t*d*.298,z),(x+s*w*.51,y+t*d*.298,z+h+.013),.015,N=6)
  rod(coir,(x+s*w*.319,y-d*.51,z+h+.013),(x+s*w*.319,y+d*.51,z+h+.013),.016,N=6)
  rod(coir,(x-w*.51,y+s*d*.298,z+h+.013),(x+w*.51,y+s*d*.298,z+h+.013),.016,N=6)
def lighter_detail():
 start()
 def profile(t,side):return V((t*6,side*1.52*(1-t*t),.89+.92*t**4))
 for s in [-1,1]:
  for j in range(18):
   a=j/9-1;c=(j+1)/9-1
   rod(teak,profile(a,s),profile(c,s),.068,N=6)
   if j%2==1:
    q=profile(a,s)
    rod(beam,q-V((0,0,.3)),q+V((0,0,.123)),.065,N=5)
  for j in range(5):
   u=(j-2)*1.46;side=profile(u/6,s)
   rod(coir,side,side+V((0,0,.13)),.086,N=7)
 for u in [-3.6,2.9,4.33]:box(beam,u,0,.872,.42,2.84*(1-(u/6)**2),.085)
 for u,v in [(0,.53),(.083,-.58),(1.29,-.56),(1.29,.64),(-1.48,-.54),(-1.48,.54)]:bale(u,v,.55,1.177,.94,.76)
 bale(-.77,0,1.351,1.23,.83,.74)
 for i in range(3):hamper(-2.68,(i-1)*.704,.542,.377,1.08)
 rod(beam,(-2,1.006,1.41),(3.69,1.61,1.191),.054,.071,9)
 rod(beam,(3.69,1.61,1.191),(4.75,1.793,1.159),.153,.104,9)
 return template(end('Cargo on the lighter'))
hold=lighter_detail()
for i,o in enumerate([x for x in list(group.objects) if x.name.startswith(('Lighter','Trader'))]):
 k=o.scale.x
 # Clear a strip around the mast on sailing vessels.
 if o.data==cargo:
  start()
  for s in [-1,1]:
   for j in range(2):
    b0=(s*(3.93-j*2.1),0,.87)
    rod(beam,b0,(0,0,9.48-2.11*j),.027,N=5)
    rod(coir,(3,0,12.6),(s*4.4,0,1.31),.018,N=5)
   for u in [1.3,2.56]:bale(s*u,0,.548,1.19,.96,.61)
  box(wood,3.76,0,.58,1.7,1.48,.8)
  roof(3.76,0,1.41,2.62,1.78,.641,palm)
  rigging=end('Rigging, shelter and loads');rigging.parent=o
 elif i%3:
  part=obj('Cargo',hold);part.parent=o
# Tide line and a beached transport. The frame is from the edge of the landing.
for x,y,k,a in [(-202.3,139.52,.84,-1.27),(-211.1,164.13,.75,-.46),(-195.6,169.3,.71,-.81)]:
 o=clone(canoe,'Beached transport',x,y,altitude(x,y)+.127*k,a,k)
 part=obj('Cargo',hold);part.parent=o
start()
for j in range(4):
 x=-200.11+.54*j;y=128.9-.54*j;z=altitude(x,y)
 hamper(x,y,z-.046,.358+.025*j,.878+.056*j)
 if j==1:
  for k in range(3):bale(x-.875,y-.976,z-.053+k*.496,1.275,.764,.468)
for i in range(6):
 x=-199.93;y=130.768
 coil(x,y,altitude(x,y)+.012+i*.019,.164+.026*i,.008)
for i in range(110):
 x=dockrng.uniform(-207,-196.4);y=dockrng.uniform(125,159);z=altitude(x,y)
 a=dockrng.uniform(0,pi);radius=dockrng.uniform(.012,.064)
 rod(dockrng.choice([stone,wood,coir]),(x,y,z-.003),(x+radius*.38*cos(a),y+radius*.38*sin(a),z+radius*.37),radius,.57*radius,7)
x=-200.23;y=133.41;z=altitude(x,y)
rod(wood,(x,y,z-.125),(x+.16,y,z+.816),.095,.075,11)
for i in range(5):coil(x+.129,y,z+.554+.029*i,.101)
startpt=V((x+.13,y,z+.583));target=V((-201.16,135.39,altitude(-202.3,139.52)+1.234))
def rope(t):return startpt.lerp(target,t)-V((0,0,.27*sin(pi*t)))
for j in range(12):rod(coir,rope(j/12),rope((j+1)/12),.02,N=6)
end('Coir, cargo & tide post')
# Interrupted whitecaps along the wet strand, avoiding a hard line across the image.
bs=foam.node_tree.nodes.get('Principled BSDF')
tc=node(foam,'TexCoord',-940,-430);foggy=node(foam,'TexNoise',-736,-281)
foggy.inputs['Scale'].default_value=4.54;foggy.inputs['Detail'].default_value=4
link(foam,tc,'Object',foggy,'Vector')
dissolve=node(foam,'MapRange',-450,-246)
dissolve.inputs[1].default_value=.44;dissolve.inputs[2].default_value=.63;dissolve.inputs[4].default_value=.69
link(foam,foggy,0,dissolve,0);link(foam,dissolve,0,bs,'Alpha')
