"""Architectural studies. Local façades point to -Y. The dimensions are design hypotheses."""
teak=scan('10 | Rain-darkened teak','rough_wood',1.1,(.31,.16,.084),.69)
chunam=scan('11 | Shell lime on laterite','worn_mossy_plasterwall',4.8,(1.33,1.24,1.08),.89)
# Gradual rain-staining below the eaves, concentrated at the base.
paint=chunam.node_tree.nodes.get('Principled BSDF')
wash=node(chunam,'MixRGB',75,720);wash.inputs[0].default_value=.39
wash.inputs[2].default_value=(.68,.57,.412,1)
link(chunam,paint.inputs['Base Color'].links[0].from_node,0,wash,1)
link(chunam,wash,0,paint,'Base Color')
earthred=scan('13 | Mineral red over lime','worn_mossy_plasterwall',2.1,(.66,.124,.048),.91)
rock=scan('14 | Carved stone','mossy_stone_wall',4.7,(.39,.41,.39),.66)
bronze,bs=mat('15 | Aged bronze',(.32,.151,.036),.39)
bs.inputs['Metallic'].default_value=.85
def bead(x,y,z,r,material=gold):
 rod(material,(x,y,z),(x,y-.067,z),r,r*.74,10)
def flower(x,y,z,r,m=bronze,n=12):
 # Carved bosses with pointed petals, modelled in relief on the panel
 for j in range(n):
  a=j*2*pi/n
  def pt(t,l,b):
   return (x+t*r*cos(a)-l*r*sin(a),y-b*r,z+t*r*sin(a)+l*r*cos(a))
  corners=[pt(.12,0,0),pt(.54,.119,0),pt(1,0,0),pt(.54,-.119,0)]
  for h in range(4):face(m,[corners[h-1],corners[h],pt(.54,0,.11)])
 bead(x,y-.018,z,.115*r,m)
def relief_column(x,y,z,h,r,material=teak):
 # Bell capital, faceted shaft, square bearing block, raised stone shoe.
 box(rock,x,y,z,r*3.1,r*3.1,.21)
 for t,s,k in [(0.21,1.38,.11),(.32,1.19,.085),(.405,1.42,.05),(.455,1.08,.07)]:
  rod(material,(x,y,z+t),(x,y,z+t+k),r*s,r*s*.94,12)
 rod(material,(x,y,z+.515),(x,y,z+h-.52),r,r*.82,12)
 for off,size,t,m in [(.57,1,.055,material),(.52,1.15,.065,bronze),(.46,1.24,.15,material),(.31,1.61,.078,material)]:
  rod(m,(x,y,z+h-off),(x,y,z+h-off+t),r*size,r*(size+.17),12)
 for i in range(3):box(material,x,y,z+h-.237+i*.078,(3.1+i*1.78)*r,3.3*r,.079)
 for sign in [-1,1]:
  for u in range(3):
   f=u/3
   rod(material,(x+sign*(.114+.18*f),y,z+h-.58+.24*f),(x+sign*(.25+.45*f),y,z+h-.185),.051,.068,6)
def portal(x,y,z,width,rise,mat0,framed=True):
 # Solid spandrels between the curved opening and a timber header.
 r=width*.5;spring=z+rise-.86*r
 def u(i):return r*cos(i*pi/18)
 def v(i):return spring+.86*r*sin(i*pi/18)
 for i in range(18):
  a=x+u(i);c=x+u(i+1);f=v(i);g=v(i+1)
  face(mat0,[(c,y,g),(a,y,f),(a,y,z+rise+.23),(c,y,z+rise+.23)])
  face(mat0,[(a,y,f),(c,y,g),(c,y+.31,g),(a,y+.31,f)])
  if framed:
   rod(beam,(a,y-.026,f),(c,y-.026,g),.047,N=6)
   rod(teak,(a,y-.024,f+.109),(c,y-.024,g+.109),.065,N=6)
 for s in [-1,1]:
  box(mat0,x+s*(r+.103),y+.145,z,.219,.33,rise+.23)
  box(mat0,x+s*r,y+.106,spring-.098,.35,.42,.13)
  if framed:box(beam,x+s*r,y-.021,z,.086,.082,spring-z)
 box(mat0,x,y+.15,z+rise+.23,width+.43,.32,.085)
def roof_band(w,d,z,inw,ind,h,material,cap=False):
 # Truncated hips, never penetrating upper galleries. Low courses flare slightly.
 def rim(a,c,t):return [V((-a/2,-c/2,t)),V((a/2,-c/2,t)),V((a/2,c/2,t)),V((-a/2,c/2,t))]
 rings=[rim(w,d,z),rim(w*.8+inw*.2,d*.8+ind*.2,z+.147*h),rim(inw,ind,z+h)]
 for j in range(4):
  f=(j+1)%4
  for a,c in zip(rings,rings[1:]):
   face(material,[a[j],a[f],c[f],c[j]])
   rod(material,a[j],c[j],.137,N=9)
   for k in range(1,1+int((c[j]-a[j]).length/.44)):
    pt=a[j].lerp(c[j],k/(1+int((c[j]-a[j]).length/.44)))
    rod(material,pt,pt+(c[j]-a[j]).normalized()*.052,.153,N=8)
  e=rings[0][j];g=rings[0][f]
  rod(teak,e-V((0,0,.11)),g-V((0,0,.11)),.129,N=8)
  rod(beam,e-V((0,0,.218)),g-V((0,0,.218)),.051,N=6)
  n=int((g-e).length/.245)
  for i in range(n):
   t=(i+.5)/n;p=e.lerp(g,t);q=rings[-1][j].lerp(rings[-1][f],t)
   rod(teak,p-V((0,0,.195)),p.lerp(q,.56)-V((0,0,.199)),.076,N=4)
   rod(material,p-V((0,0,.027)),p.lerp(q,.092)-V((0,0,.035)),.079,.074,6)
 if cap:
  rod(material,(-inw/2,0,z+h),(inw/2,0,z+h),.187,N=9)
  for s in (-1,1):
   x=s*inw*.5
   rod(wood,(x,0,z+h),(x,0,z+h+.45),.12,.064,9)
   rod(bronze,(x,0,z+h+.34),(x,0,z+h+.65),.089,.013,10)
def mishkal():
 # Physical analogues from the GSD field documentation. Floor five inferred.
 start();w=31;d=21;base=.94
 for k in range(5):box(stone,0,0,.188*k,w+1.5-.28*k,d+1.5-.28*k,.19)
 for i in range(6):box(rock,0,-13.34+i*.405,0,5.8,.43,(i+1)*base/6)
 for i in (-1,1):
  box(chunam,i*9.045,0,base,10.61,18.26,4.28)
  box(chunam,i*1.27,-9.03,base,.906,.203,3.22)
  box(chunam,i*3.56,-9.03,base,.41,.203,3.22)
 box(chunam,0,5.18,base,8,8,4.28)
 box(chunam,0,-9.03,base+2.61,8,.203,1.68)
 # A sheltered passage separates the openings of the outer gallery from the teak doors.
 for s in (-1,1):
  y=s*9.16
  for i in range(-5,6):
   x=i*2.54
   if s<0 and abs(i)<=1:
    for side in (-1,1):box(teak,x+side*.873,y,base,.162,.262,2.84)
    box(teak,x,y,base+2.59,1.91,.275,.256)
    for side in (-1,1):box(beam,x+side*.979,y-.153,base,.063,.085,2.935)
    continue
   box(teak,x,y,base,1.862,.161,2.86)
   box(shadow,x,y+.092*s,base+.045,1.65,.035,2.61)
   for side in [-1,1]:
    if i in [-1,0,1]:continue
    u=x+side*.391
    box(wood,u,y+.144*s,base+.08,.764,.078,2.48)
    for j in range(3):
     box(teak,u,y+.19*s,base+.184+.809*j,.631,.04,.668)
     bead(u,y+.221*s,base+.504+.809*j,.047)
   box(beam,x,y+.141*s,base+2.78,2.06,.175,.105)
  for k in range(8):
   x=(k-3.5)*3.78
   box(chunam,x,s*10.28,base,.73,.48,3.61)
   box(rock,x,s*10.28,base,.892,.62,.37)
   box(chunam,x,s*10.28,base+2.24,.91,.68,.137)
  for k in range(-3,4):portal(k*3.78,s*10.28-.248,base,2.92,3.21,chunam,False)
  for side in [-1,1]:
   box(chunam,side*14.6,s*10.28,base,2.1,.47,3.65)
   for k in range(6):box(teak,side*(14.29+.128*k),s*10.53,base+1,.085,.089,1.34)
  box(chunam,0,s*10.28,base+3.49,w,.46,.42)
  for j in range(7):
   v=(j-3)*2.77
   box(chunam,s*15.25,v,base,.44,2.81,3.81)
   box(teak,s*15.51,v,base+.42,.139,1.581,2.42)
   for t in range(10):box(beam,s*15.58,v+(t-4.5)*.144,base+.58,.114,.064,2.11)
  box(teak,s*15.25,0,base+3.68,.38,d,.23)
  box(teak,0,s*10.28,base+3.68,w,.32,.23)
 end('Mishkal 01 • lime-rendered laterite arcade',(0,46,0))
 z=4.83
 for idx,(a,c,iw,ic,rise,storey) in enumerate([(35.6,25.8,27.5,17.2,2.72,1.72),(31.4,21.3,22.2,13.1,2.89,1.41),(25.8,16.7,17.1,9.64,2.67,1.38),(20.5,13.1,12.6,6.7,2.38,1.34),(16,10,6,.025,3.53,0)]):
  start();roof_band(a,c,z,iw,ic,rise,tile,idx==4)
  end('Mishkal • tier %02d • rain screen'%(idx+1),(0,46,0));z+=rise
  if idx==4:break
  start()
  box(teak,0,0,z-.184,iw+.15,ic+.15,.266)
  box(chunam if idx==0 else shadow,0,0,z,iw-1.83,ic-1.86,storey+.79)
  for s in (-1,1):
   y=s*(ic*.5-.104)
   if idx==0:
    for j in range(-5,6):
     box(teak,j*2.25,y-.76*s,z+.06,1.28,.142,1.913)
    box(chunam,0,y,z,iw,.22,.512)
   else:
    for j in range(10):box(wood,0,y,z+.063+j*storey/10,iw,.124,.071)
   box(beam,0,y,z+.47,iw,.21,.102)
   box(teak,0,y,z+storey-.16,iw,.18,.23)
   for j in range(1+int(iw/1.37)):
    u=(j/int(iw/1.37)-.5)*(iw-.23)
    box(teak,u,y+s*.056,z,.144,.177,storey)
    box(beam,u,y+s*.056,z+storey-.28,.32,.236,.106)
   for j in range(10):box(wood,s*iw/2,0,z+.065+j*storey/10,.116,ic,.071)
   for j in range(1+int(ic/1.3)):box(teak,s*iw/2,(j/int(ic/1.3)-.5)*(ic-.164),z,.159,.167,storey)
  end('Mishkal %02d • shaded gallery'%(idx+2),(0,46,0));z+=storey
mishkal()

def tali_sanctum():
 # A terraced chariot-like plan. Painted bands stand for narrative mural registers.
 start()
 for k,(z,w,d,h,m) in enumerate([(0,18.7,14.6,.31,rock),(.31,18.1,14,.13,stone),(.44,17.63,13.6,.48,rock),(.92,18.14,14.1,.16,stone),(1.08,18.48,14.44,.17,rock),(1.25,18.15,14,.15,wood)]):
  box(m,0,0,z,w,d,h)
  for side in (-1,1):
   box(m,side*w*.5,0,z,.99,5,h)
   box(m,0,side*d*.5,z,6.8,1.36,h)
   for a in (-1,1):box(m,side*(w*.5-.48),a*(d*.5-.52),z,1.44,1.66,h)
 for j in range(8):box(rock,0,-10.54+.416*j,0,4.12,.43,.175*(j+1))
 box(earthred,0,0,1.4,16.4,12.45,3.73)
 for sign in [-1,1]:
  # Cut-stone projections carrying stepped surrounds.
  for j in range(-3,4):
   x=j*2.12
   box(rock,sign*8.21,j*1.74,1.4,.39,.432,3.6)
   for h,wd in [(1.46,.57),(1.79,.44),(4.14,.44),(4.41,.57)]:box(bronze,sign*8.21,j*1.74,h,wd,wd,.099)
   if abs(j)<2:continue
   box(teak,x,6.31*sign,1.5,1.79,.19,3.37)
   box(earthred,x,6.43*sign,1.7,1.51,.086,2.95)
   for k in [-1,1]:
    box(bronze,x+.758*k,sign*6.5,1.67,.061,.068,2.99)
    box(bronze,x,sign*6.5,3.14+k*1.483,1.59,.062,.068)
   if sign<0:
    flower(x,-6.51,3.20,.681,bronze,16)
    for dz in (2.05,4.3):flower(x,-6.51,dz,.237,beam,10)
  for j in range(-4,5):
   u=j*2.12
   if j and abs(j)<5:
    relief_column(u,sign*6.9,1.4,3.59,.169,rock)
  for h,r in [(1.45,.15),(1.78,.087),(4.64,.127),(4.81,.21)]:box(teak,0,sign*6.72,h,17.98,.56,r)
  for j in range(50):box(bronze,(j-24.5)*.35,sign*7.022,4.794,.141,.075,.192)
 for sign in (-1,1):
  box(rock,sign*2.46,-6.84,1.4,1.36,1.4,3.84)
  for i in range(5):box(bronze if i in (1,3) else teak,sign*(1.27+i*.106),-7.57,1.43,.109,.215,3.17-i*.041)
  for j in range(9):
   y=-7.748;z=1.73+.292*j
   bead(sign*1.395,y,z,.052)
  box(wood,sign*.614,-7.51,1.41,1.217,.12,3.03)
  for i in range(3):
   x=sign*.607;z=1.952+i*.941
   box(teak,x,-7.61,z-.412,1.028,.096,.813)
   flower(x,-7.67,z,.326,bronze,10)
  relief_column(sign*2.357,-7.79,1.4,3.56,.21,rock)
 for j in range(4):
  box(wood if j%2 else bronze,0,-7.642,4.35+.134*j,3.69+j*.415,.373,.122)
 end('Tali • stepped granite and painted bays',(485,117,0),pi/2)
 start();roof_band(21.8,18.9,4.96,13.6,10.13,3.09,tile)
 box(teak,0,0,7.92,13.61,10.13,2.06)
 for sign in [-1,1]:
  for j in range(31):
   x=(j-15)*.431
   box(wood,x,sign*5.111,8.094,.301,.171,1.734)
   if j%3==0:
    box(beam,x,sign*5.22,8.08,.112,.16,1.84)
    box(bronze,x,sign*5.22,9.29,.192,.179,.11)
  for j in range(24):box(wood,sign*6.852,(j-11.5)*.424,8.094,.172,.294,1.737)
  box(bronze,0,sign*5.22,8.223,13.7,.107,.094)
 roof_band(17.65,14.16,9.88,4,.032,4.98,tile,True)
 for x in [-1.51,0,1.51]:
  for z,r,t,h in [(14.93,.18,.24,.16),(15.09,.17,.34,.27),(15.36,.34,.168,.26),(15.62,.23,.036,.47)]:
   rod(gold,(x,0,z),(x,0,z+h),r,t,16)
 end('Tali • upper sanctum & ridge vessels',(485,117,0),pi/2)

def lamp(x,y,z):
 rod(bronze,(x,y,z-.28),(x,y,z+.04),.078,.056,12)
 rod(bronze,(x,y,z),(x,y,z+.065),.07,.224,14)
 for k in range(4):
  p=V((x+.155*cos(k*pi/2),y+.155*sin(k*pi/2),z+.066))
  rod(wick,p,p+V((.009,0,.087)),.022,.002,6)
def spill(x,y,z,w):
 data=b.data.lights.new('Oil • reflected light','POINT')
 data.energy=w;data.color=(1,.395,.084);data.shadow_soft_size=.29
 obj('Oil • reflected light',data,(x,y,z))
wick,wbs=mat('Oil • flame',(1,.46,.065),.21)
wbs.inputs['Emission Color'].default_value=(1,.235,.028,1)
wbs.inputs['Emission Strength'].default_value=14
def temple_lights():
 start()
 for i in (-1,1):
  for j in range(4):
   x=498+j*3.2;y=117+4*i
   lamp(x,y,1.88)
   if j<2:spill(x,y,2.02,13)
  rod(bronze,(492.65,117+i*1.98,1.27),(492.65,117+i*1.98,3.89),.052,.038,12)
  rod(rock,(492.65,117+i*1.98,1.21),(492.65,117+i*1.98,1.53),.217,.142,12)
  for j in range(4):
   lamp(492.65,117+i*1.98,1.99+j*.59)
  spill(493.08,117+i*1.98,2.83,43)
 end('Tali • oil lamp stands')
def gallery():
 start()
 # Recessed gallery behind three real door openings
 for x in (-4.04,-2.54,0,2.54,4.04):
  for y in (-7.6,-3.8,1.4):
   relief_column(x,y,.94,3.75,.147,teak)
 for i in (-1,1):
  lamp(1.16*i,-8.38,2.42)
  rod(bronze,(1.16*i,-8.38,2.47),(1.16*i,-8.38,4.56),.017)
  spill(1.16*i,37.44,2.67,49)
 for i in range(18):
  box(beam,(i-8.5)*.494,-4.71,4.58,.105,9.25,.21)
 box(teak,0,-3.46,4.75,11,12,.145)
 box(rock,0,-3.93,.923,9.44,10.09,.054)
 # Weathered base ledges and paving, cut to avoid the step faces
 rng=random.Random(302)
 for j in range(8):
  y=-18.97+.734*j
  for k in range(29):
   x=(k-14)*1.29+(.645 if j%2 else 0)
   if y>-14 and abs(x)<3.65: continue
   box(stone if rng.random()>.28 else rock,x,y,-.027,1.278,.72,rng.uniform(.037,.055))
 for i in (-1,1):
  for j in range(6):
   x=i*(4.12+2.14*j)
   box(rock,x,-10.85,.05,2.123,.39,.215)
 end('Mishkal • teak gallery & forecourt',(0,46,0))
gallery()
