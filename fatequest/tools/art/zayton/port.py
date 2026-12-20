"""Blender 4.2 -b -P tools/art/zayton/port.py -- [draft|all|camera name].
Build the shared cast first with tools/art/kinsay/build_models.py.
Metres, Z up, quay runs north. All shots use the same set.
"""
import bpy, sys, random
from math import sin, cos, pi, tau, radians
from mathutils import Vector
from pathlib import Path
from collections import defaultdict
root=Path(__file__).resolve().parents[3]
out=root/'build/zayton'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(root/'build/kinsay/Kinsay.blend'))
s=bpy.context.scene
s.name='Zayton | 晋江下游'
R=random.Random(1292)
u=R.uniform
kit={o.name:o for o in s.objects if not o.parent}
for module in ['people.py','surfaces.py']:
    file=Path(__file__).with_name(module)
    exec(compile(file.read_text(),str(file),'exec'))
def place(key,x,y,z=0,a=0,k=1,name=None):
    if key not in ['Willow','Basket','Sampan','Lantern']:
        return resident(key,x,y,z,a,k,name)
    src=kit[key]
    o=src.copy()
    s.collection.objects.link(o)
    o.name=name or key+' · 港'
    o.location=x,y,z
    o.scale=(k,)*3
    o.rotation_euler.z=a
    for child in src.children:
        c=child.copy()
        s.collection.objects.link(c)
        c.parent=o
        if 'Arm' in child.name:
            c.rotation_euler.x=-.78 if key=='potter' and 'R' in child.name else -.18+.22*sin(x+y)
        if 'Leg' in child.name:
            c.rotation_euler.x=.18*sin(x+y)*(1 if 'L' in child.name else -1)
    return o
parts=defaultdict(lambda:([],[]))
group='岸'
def mesh(m,v,f):
    vs,fs=parts[group,m]
    n=len(vs)
    vs.extend(v)
    fs.extend(tuple(i+n for i in face) for face in f)
def box(m,x,y,z,w,d,h):
    mesh(m,[(x+i*w/2,y+j*d/2,z+l*h/2) for l in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],
         [(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)])
def pole(m,a,b,r,n=8):
    a,b=Vector(a),Vector(b)
    t=(b-a).normalized()
    p=t.orthogonal().normalized()*r
    q=t.cross(p)
    mesh(m,[v+p*cos(tau*i/n)+q*sin(tau*i/n) for v in [a,b] for i in range(n)],
         [tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])
def grid(m,w,h,fn):
    mesh(m,[fn(i/w,j/h) for j in range(h+1) for i in range(w+1)],
         [(i,i+1,i+w+2,i+w+1) for j in range(h) for i in range(j*(w+1),j*(w+1)+w)])
def lathe(m,x,y,z,profile):
    def pt(a,b):
        r,h=profile[round(b*(len(profile)-1))]
        return x+r*cos(tau*a),y+r*sin(tau*a),z+h
    grid(m,64,len(profile)-1,pt)
wood='543121'; dark='301f19'; clay='90432b'; red='983423'; hemp='b58a57'; tile='384044'; wall='cfb994'; jade='92aaa0'
box('52483e',-12,21,-1.1,30,82,2)
for j in range(128):
    x=-10-u(0,1)
    while x<3:
        w=min(3-x,u(.75,1.62))
        box(R.choice(['928475','81796e','968e80','746d65','a19887']),x+w/2,j*.49-16,u(-.088,-.074),w-.012,.48,.15)
        x+=w
for j in range(65):
    y=j-14
    if 6<=y<11:
        for i in range(7): box('81796e',3.2+i*.38,y,-.11-i*.17,.38,.99,.2)
    else: box('746d65',3,y,-.59,.5,.99,1.27)
    if j%4==0:
        pole(wood,(3,y,-1.6),(3,y,.58),.145,12)
        for i in range(6): pole(hemp,(3,y,.27+i*.033),(3,y,.3+i*.033),.166,16)
grid('water',420,360,lambda a,b:(-60+245*a,-100+270*b,-.95+.037*sin(321*a+65*b)+u(-.035,.035)))
for j in range(3):
    group='江岸远山'
    def hill(a,b):
        angle=-1.7+4.9*a
        r=78+28*j+19*b
        return r*cos(angle),r*sin(angle),-2+b*(9+6*j+4*sin(24*a+j*4)+3*cos(51*a+j)+u(-1,1))
    grid(['566660','74817e','919c9b'][j],240,12,hill)
def ship(x,y,k,a):
    global group
    group='海舶 %s'%x
    def P(l,b,h):return x+k*(l*cos(a)-b*sin(a)),y+k*(l*sin(a)+b*cos(a)),-.95+k*h
    def line(p,q,r=.033,m=dark):pole(m,P(*p),P(*q),k*r)
    def hull(l,t,side):
        return (l*(14.6+2.4*t),side*(2.3+2.7*t)*(1-.84*l**4+.12*l),-1.2+t*3.55+1.8*l*l)
    for side in (-1,1):
        for j in range(14):
            grid([wood,'673d25','71482d',dark][j%4],32,1,lambda f,g:P(*hull(f*2-1,(j+g)/14,side)))
        for i in range(32):
            l=i/16-1
            for t in [.6,1,1.19]:
                def rail(v):
                    p,b,z=hull(v,min(t,1),side)
                    return p,b,z+max(0,t-1)*3.55
                line(rail(l),rail(l+1/16),.085,hemp if t==1 else dark)
            line(hull(l,1,side),rail(l),.055)
    grid(wood,32,1,lambda f,g:P(*hull(f*2-1,1,g*2-1)))
    for l,h,w in [(-10,13,6),(-1,19,9),(10,15,6.6)]:
        line((l,0,2),(l,0,h+1),.17,wood)
        for side in [-1,1]:
            line((l,0,h),(l+side*5,side*3,2.6))
            line((l,0,h-.4),(l-side*4,side*3.6,2.6))
        def sail(f,g):
            return l+w*(f-.34)*(1-.29*g*g),w*(.24*f+.082*sin(f*pi)+.009*sin(g*16*pi)),h*(.33+.58*g)+w*f*(.05+.23*g**3)
        grid(R.choice(['c09765','b57447','d2b380']),16,64,lambda f,g:P(*sail(f,g)))
        for j in range(9):
            for i in range(8):line(sail(i/8,j/8),sail((i+1)/8,j/8),.054,wood)
        for f in [0,1]:
            for j in range(8):line(sail(f,j/8),sail(f,(j+1)/8))
            line(sail(f,0),(l+3,3,2.5))
        grid(red,12,1,lambda f,g:P(l+3*f,.28*sin(8*f),h+.8-.6*g-.7*f))
for args in [(23,25,1,.29),(39,13,.68,.2),(26,54,.76,.18),(56,48,.91,-.4),(12,-16,.52,1.5),(65,-12,.8,.6)]:ship(*args)
for i in [0,2,3,5,7,9,10]:place('Sampan',u(6.8,8.4),i*6-9,-.98,u(1.1,1.9))
def shop(x,y,w,d,h,temple=False):
    global group
    group='海神祠' if temple else '铺屋 '+str((x,y))
    timber=red if temple else wood
    box(wall,x-1,y,h/2,w-2,d-.2,h)
    for side in [-1,1]:
        for j in range(5):
            X=x+side*(w/2-.25)
            Y=y-d/2+j*d/4
            pole(timber,(X,Y,0),(X,Y,h+.1),.14,12)
            pole('81796e',(X,Y,0),(X,Y,.34),.21,12)
            for m in range(3):box(timber,X,Y,h-.46+m*.16,.5+m*.27,.35+m*.19,.135)
        for z in [h-.6,h-.22,h]:box(dark,X,y,z,.21,d+.65,.18)
        def roof(f,g):
            return x+side*f*(w/2+.85),y+(g-.5)*(d+2.1),h+.2+2.1*(1-f)**1.6+(.7 if temple else .35)*abs(2*g-1)**5*f**2
        grid(tile,12,18,roof)
        for j in range(int((d+2.1)*6)):
            g=j/int((d+2.1)*6)
            for i in range(7):pole('485052',roof(i/7,g),roof((i+1)/7,g),.059,6)
        for j in range(19):
            pole(dark,roof(1,j/19),roof(1,(j+1)/19),.108)
    pole(tile,(x,y-d/2-1.2,h+2.35),(x,y+d/2+1.2,h+2.35),.18)
    X=x+w/2-1.98
    for j in range(4):
        Y=y+(j-1.5)*d/4
        box(dark,X,Y,1.45,.12,d/4-.12,2.9)
        if j!=1:
            for i in range(12):box(timber,X+.08,Y+(i-5.5)*d/50,1.48,.07,.047,2.79)
            for i in range(6):box(timber,X+.1,Y,.56+i*.36,.07,d/4-.1,.048)
    for j in [-1,1]:place('Lantern',x+w/2,y+j*d*.38,h-1.13,0,1.15)
for i in range(8):shop(-7.6,i*7-9,7,6.9,u(3.55,4.65))
for i in range(6):shop(-16,i*8-7,7,7.8,u(5.2,7))
shop(-.8,35,8,9,5,True)
for i in range(8):shop(-12+i*7,49,6.95,8,u(4,7))
for x,y in [(2.8,12),(-4,24),(-5,30),(3,40),(-5,41)]:
    place('Willow',x,y,0,y,.67)
group='祠前'
for x in [-3.6,2]:
    pole(red,(x,28,0),(x,28,4.15),.17)
    pole('81796e',(x,28,0),(x,28,.54),.26)
    place('Lantern',x+(.62 if x<0 else -.62),28,2.57,0,1.3)
    for h in range(4):box(wood,x,28,3.42+.17*h,.58+h*.36,.56+h*.31,.16)
for z in [3.18,3.48,3.95]:box(red,-.8,28,z,7,.33,.22)
for i in range(59):
    x=(i-29)*.14
    for d in [-1,1]:
        def eave(t):return (x-.8,28+d*t*1.4,4.05+.93*(1-t)**1.6+.55*(x/4)**6)
        for j in range(6):pole(tile,eave(j/6),eave((j+1)/6),.105)
box(wood,-.8,27.77,3.52,1.86,.17,.69)
box('675b47',-43,20,-1.28,60,100,2.4)
for i in range(6):place('Willow',-21,i*9-7,0,i,1.5)
for i in range(4):
    group=['汤铺','画铺','番坊','货栈'][i]
    y=i*7
    for Y in [y-2,y+2]:
        pole(wood,(-1.3,Y,0),(-1.3,Y,2.86),.063)
        pole(wood,(-4.5,Y,3.3),(-1.25,Y,2.8),.049)
    grid([hemp,'996142','536867',hemp][i],20,40,lambda f,g:(-4.5+3.3*f,y-2+4*g,3.35-.54*f-.24*sin(f*pi)+.036*sin(g*31)))
    for j in range(8):
        grid([hemp,'996142','536867',hemp][i],10,2,lambda f,g:(-1.21+.035*sin(6*f),y-2+.5*(j+f),2.81-g*(.32+.08*sin(pi*f))))
    box(wood,-2.45,y,.85,1,3,.1)
    for X in [-2.82,-2.08]:
        for Y in [y-1.31,y+1.31]:box(dark,X,Y,.43,.11,.11,.85)
    for j in range(6):
        place('Basket',-1.4+u(-.25,.25),y+2.6+j*.75,0,j,.74)
    for j in range(5):
        X,Y=-2.42,y-1.2+.52*j
        if i==2:
            for l in range([3,2,1,2,3][j]):pole([red,jade,'c28f44','3c555a'][(l+j)%4],(X-.37,Y,.99+l*.18),(X+.37,Y,.99+l*.18),.093,16)
        elif i==1:
            box('e6cea1',X,Y,.912,.62,.41,.017)
            pole(dark,(X+.25,Y-.19,.94),(X+.27,Y+.19,.94),.015)
        elif i==0:
            if j<2:continue
            lathe(jade,X,Y,.9,[(0,0),(.07,0),(.16,.12),(.15,.13),(.06,.025),(0,.024)])
            pole('71482d',(X,Y,.978),(X,Y,.984),.112,24)
        else:lathe(clay,X,Y,.9,[(0,0),(.14,0),(.22,.32),(.19,.44),(.1,.49),(.1,.56),(.13,.58),(.1,.6),(.075,.54)])
for j in range(100):
    x,y=[(-2.15,-.5),(-2.16,.06),(-2.17,.48)][0 if j<10 else 1 if j<54 else 2]
    x+=u(-.13,.13);y+=u(-.12,.12)
    pole(dark,(x,y,.902),(x,y,.916),.009)
group='寻人画像'
for j in range(3):
    mid=6.05+j*.88
    box('dec696',-4.02,mid,1.87,.025,.71,1.05)
    pole(wood,(-3.99,mid-.39,2.4),(-3.99,mid+.39,2.4),.019)
    def ink(points,r=.005):
        for (a,b),(c,d) in zip(points,points[1:]):
            pole(dark,(-3.99,mid+a,1.87+b),(-3.99,mid+c,1.87+d),r)
    for side in [-1,1]:
        def path(points,r=.005):ink([(side*x,z) for x,z in points],r)
        path([(0,-.166),(.066,-.15),(.138,-.063),(.163,.073),(.16,.21),(.105,.29),(0,.31)])
        path([(.158,.09),(.19,.115),(.198,.065),(.163,.006),(.15,.019)])
        path([(.035,.08),(.066,.098),(.106,.099),(.128,.088)])
        path([(.045,.079),(.089,.074),(.116,.084)],.003)
        path([(.082,.091),(.082,.079)],.011)
        path([(.032,.13),(.067,.144),(.08 if side==1 and j==0 else .137,.139)],.011)
        path([(.015,.086),(.02,.027),(.039,.004),(.022,-.006),(0,0)],.003)
        path([(0,-.062),(.022,-.056),(.06,-.063),(0,-.076)],.004)
        path([(.092,-.136),(.1,-.205),(.27,-.29),(.31,-.38)])
        path([(.109,-.2),(.014,-.35)])
        for k in range(10+j*3):
            path([(0,.224+k*.009),(.088,.203+k*.009),(.16,.17+k*.009)],.006)
        if j:
            for k in range(11):path([(.009+k*.005,-.029),(.045+k*.005,-.055),(.081+k*.004,-.093)])
    ink([(-.15,-.19),(.082,-.39)])
for key,x,y,a in [('potter',-3.15,.1,1.08),('letter',-3.29,7,1.4),('reader',-3.33,14,1.66),('ming',-3.3,21,1.5),('qiao',1.7,4,-1),('fang',1,5,2.7),('player',-.7,8,-1.8),('sage',1.6,12,2.5),('indigo',-.3,16,-.23),('ochre',2,17,-1.3)]:
    place(key,x,y,0,a,1,'阿禾' if key=='potter' else None)
for j in range(14):
    key=R.choice(['sage','indigo','ochre','letter','player'])
    x,y=u(-2.7,2.4),u(22,29)
    if 23.5 < y < 26.7 and x < .2:
        x=.5+j*.105
    place(key,x,y,0,u(0,tau),u(.9,1.04))
# Turn the sanctuary entrance to the riverfront gate.
for (g,m),(verts,faces) in parts.items():
    if g=='海神祠':
        verts[:]=[(y-35-.8,35-(x+.8),z) for x,y,z in verts]
for obj in list(s.objects):
    if not obj.parent and obj.name.startswith('Lantern') and 30 < obj.location.y < 40 and obj.location.x > 0:
        x,y,z=obj.location
        obj.location=(y-35-.8,35-(x+.8),z)
group='香案'
box(wood,-.8,29.3,.89,2.2,.76,.14)
for x in [-1.68,.08]:box(red,x,29.3,.45,.16,.67,.91)
lathe('504533',-.8,29.3,.96,[(0,0),(.2,0),(.17,.11),(.32,.2),(.33,.35),(.26,.4),(.34,.46),(.28,.47)])
for j in range(16):
    x=-.8+u(-.15,.15)
    pole(red,(x,29.3,1.21),(x+u(-.08,.08),29.3,u(1.66,1.96)),.008)
group='缆绳'
for x,y in [(2.4,-1),(2.45,3),(2.4,15),(1.7,19)]:
    for j in range(12):
        r=.22+.033*(j%4)
        z=.04+j//4*.066
        lathe(hemp,x,y,z,[(r+.034*cos(tau*i/7),.034*sin(tau*i/7)) for i in range(8)])
# Story inserts. The underside of the overturned bowl is visible at the stall.
group='碗底的海'
x,y=-2.4,-.94
lathe('835336',x,y,.902,[(.185,0),(.191,.008),(.172,.062),(.126,.11),(.078,.136),(.072,.15),(.061,.15),(.057,.139),(0,.139)])
for i in range(17):
    t=.26+i*.29
    r=.083
    pole(dark,(x+r*cos(t),y+r*sin(t),1.036),(x+.117*cos(t+.08),y+.117*sin(t+.08),1.017),.0012,5)
crack=[(.018,.018,.14),(.057,.014,.14),(.066,.001,.152),(.086,-.006,.133),(.11,-.028,.119),(.123,-.025,.109),(.143,-.047,.086),(.158,-.048,.071),(.174,-.065,.024),(.178,-.071,.006)]
for p,q in zip(crack,crack[1:]):
    pole('231b14',Vector((x,y,.904))+Vector(p),Vector((x,y,.904))+Vector(q),.0015)
group='签摊'
x,y=-1.4,25.3
box(wood,x,y,.82,1.16,1.82,.098)
for i in [-1,1]:
    for j in [-1,1]:box(dark,x+i*.48,y+j*.79,.4,.09,.09,.8)
lathe('673922',x,y+.28,.87,[(0,0),(.107,.005),(.11,.34),(.101,.36),(.092,.36),(.089,.06)])
for i in range(43):
    t=i*2.39996323+u(-.019,.019)
    r=.074*(i/43)**.5
    pole(hemp,(x+r*cos(t),y+.28+r*sin(t),.96),(x+1.55*r*cos(t),y+.28+1.55*r*sin(t),1.29+.064*sin(i*6)),.008,6)
for side in [-1,1]:
    def crescent(f,g):
        r=.033*sin(pi*f)**.7
        return x+.05+side*(.032+.052*sin(pi*f)+r*cos(tau*g)),y-.27+.21*f,.872+r*(1+sin(tau*g))
    grid('ad2715',36,16,crescent)
for i in range(3):
    box('d0a569',x+.28+i*.036,y,.879,.027,.315,.014)
place('reader',x-.91,y,0,1.51)
group='胡椒货栈'
for x,y in [(-.7,21),(-.66,21.72),(.03,21.34)]:
    lathe('937044',x,y,.01,[(.008,0),(.246,.01),(.314,.18),(.297,.49),(.265,.63),(.28,.67),(.25,.7),(.235,.66),(.24,.59)])
    pole('32271d',(x,y,.60),(x,y,.657),.243,32)
    for i in range(1850):
        t=i*2.39996323+u(-.019,.019)
        r=.237*(i/1850)**.5+u(-.004,.004)
        X,Y=x+r*cos(t),y+r*sin(t)
        z=.66+.053*(1-r/.237)+.006*sin(i*3)
        pole(['30211b','473327','584335'][i%3],(X,Y,z),(X,Y,z+.009),.006,5)

file=Path(__file__).with_name('market.py')
exec(compile(file.read_text(),str(file),'exec'))
for o in figures.values():bpy.data.objects.remove(o,do_unlink=True)
for o in kit.values():
    for c in list(o.children):bpy.data.objects.remove(c,do_unlink=True)
    bpy.data.objects.remove(o,do_unlink=True)
mats={}
for (name,m),(v,f) in parts.items():
    data=bpy.data.meshes.new(name)
    data.from_pydata(v,[],f)
    data.update()
    if m in ('835336','ad2715',jade,'937044','445768','6f5442','374b55','886344','584737'):
        for face in data.polygons:face.use_smooth=True
    o=bpy.data.objects.new(name,data)
    s.collection.objects.link(o)
    if m not in mats:
        mat=mats[m]=bpy.data.materials.new(m)
        mat.use_nodes=True
        N=mat.node_tree.nodes
        link=mat.node_tree.links.new
        bs=N.get('Principled BSDF')
        sea=m=='water'
        color='325457' if sea else m
        rgb=[(int(color[i:i+2],16)/255)**2.2 for i in [0,2,4]]
        tex=N.new('ShaderNodeTexNoise')
        tex.inputs['Scale'].default_value=3 if sea else 6
        tex.inputs['Detail'].default_value=7
        coord=N.new('ShaderNodeTexCoord')
        if m in (wood,dark,hemp,red):
            scale=N.new('ShaderNodeVectorMath')
            scale.operation='MULTIPLY'
            scale.inputs[1].default_value=(11,1.1,4)
            link(coord.outputs['Object'],scale.inputs[0])
            link(scale.outputs[0],tex.inputs[0])
        else:
            link(coord.outputs['Object'],tex.inputs[0])
        ramp=N.new('ShaderNodeValToRGB')
        for el,fac,pos in zip(ramp.color_ramp.elements,[.34,1.45],[.29,.71]):
            el.color=(*[c*fac for c in rgb],1)
            el.position=pos
        link(tex.outputs[0],ramp.inputs[0])
        link(ramp.outputs[0],bs.inputs[0])
        bump=N.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.32
        bump.inputs['Distance'].default_value=.07 if sea else .023
        link(tex.outputs[0],bump.inputs['Height'])
        link(bump.outputs[0],bs.inputs['Normal'])
        bs.inputs['Roughness'].default_value=.145 if sea else .69
        if sea:bs.inputs['Metallic'].default_value=.38
        surface(mat,m,name)
    data.materials.append(mats[m])
    if name=='岸' and m!='water':
        mod=o.modifiers.new('磨边','BEVEL')
        mod.width=.013
        mod.segments=2
s.world=bpy.data.worlds.new('潮气')
s.world.use_nodes=True
N=s.world.node_tree.nodes
sky=N.new('ShaderNodeTexSky')
sky.sun_elevation=radians(16)
sky.sun_rotation=radians(115)
sky.air_density=1.25
sky.dust_density=3
bg=N.get('Background')
s.world.node_tree.links.new(sky.outputs[0],bg.inputs[0])
bg.inputs[1].default_value=.28
s.render.engine='CYCLES'
s.cycles.samples=4
s.cycles.max_bounces=3
s.cycles.use_denoising=True
s.cycles.sample_clamp_indirect=3
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.view_settings.exposure=-1.46
s.render.resolution_x=1280
s.render.resolution_y=720
s.render.resolution_percentage=100
shots={
'quay':((.9,-5.4,1.72),(3.3,8,2.85),23),
'soup':((-1.35,-1.08,1.49),(-3.15,.11,1.32),44),
'studio':((-.28,5.1,1.71),(-3.45,7.15,1.49),36),
'silk':((.25,15.62,1.74),(-3.1,14,1.29),36),
'shrine':((1.4,19.7,1.78),(-.8,28,2.55),27),
'bowl':((-1.84,-1.37,1.52),(-2.4,-.94,1),44),
'lot':((-.55,24.84,1.44),(-1.38,25.28,.99),36),
'pepper':((1.52,20.18,1.19),(-.48,21.4,.78),37),
'weave':((-2.41,11.99,1.46),(-3.18,12.25,1.02),47),
'hall':((2.55,-9,1.48),(-3,-9,1.41),38),
'song':((2.4,-5.15,1.49),(-2,-4.28,1.19),39),
'cakes':((-.03,-13.88,1.45),(-2.5,-13.13,1.11),40),
'bazaar':((.45,-15.4,1.74),(-1.68,-6,1.62),24),
'chart':((36,11,52),(-2,11,0),30)}
cams={}
for name,(eye,at,lens) in shots.items():
    cam=bpy.data.objects.new(name,bpy.data.cameras.new(name))
    s.collection.objects.link(cam)
    cam.location=eye
    cam.rotation_euler=(Vector(at)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
    # Compose the speaker in the open left third of the dialogue frame.
    cam.data.shift_x={'soup':.21,'silk':.21,'shrine':.14,'bowl':.21,'pepper':.16,'lot':.19}.get(name,0)
    if name in ('soup','silk','studio','cakes','bowl','lot','pepper'):
        cam.data.dof.use_dof=True
        cam.data.dof.focus_distance=(Vector(at)-Vector(eye)).length
        cam.data.dof.aperture_fstop=3.2 if name in ('soup','silk','studio','cakes') else 7
    cams[name]=cam
s.camera=cams['quay']
bpy.context.preferences.filepaths.save_version=0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).parent/'source/Zayton.blend'),compress=True)
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
if 'draft' in args:
    s.render.resolution_percentage=48
    s.cycles.samples=3
for name,cam in cams.items():
    if name not in args and 'all' not in args:continue
    s.camera=cam
    if 'draft' not in args:
        s.cycles.samples=9 if name in ('soup','studio') else 4
    s.render.filepath=str((out if 'draft' in args else root/'assets/zayton')/(name+'.png'))
    bpy.ops.render.render(write_still=True)
