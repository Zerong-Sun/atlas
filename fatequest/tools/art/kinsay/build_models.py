"""Build the Kinsay cast and lantern kit in Blender 4.2.
Run from fatequest with blender -b -t 4 -P tools/art/kinsay/build_models.py.
The .blend stays outside Godot's importer. All articulated pieces share a
single vertex-colour material, so the runtime needs no Blender installation.
"""
from pathlib import Path
from math import sin, cos, pi, tau, sqrt
from random import Random
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "assets/kinsay"
EDIT = ROOT / "build/kinsay"
OUT.mkdir(parents=True, exist_ok=True)
EDIT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
rng = Random(1292)
paint = bpy.data.materials.new("Silk, wood and porcelain")
paint.use_nodes = True
nodes = paint.node_tree.nodes
bsdf = nodes.get("Principled BSDF")
bsdf.inputs["Roughness"].default_value = .74
pigment = nodes.new("ShaderNodeVertexColor")
pigment.layer_name = "Pigment"
paint.node_tree.links.new(pigment.outputs["Color"], bsdf.inputs["Base Color"])

# Coordinates are expressed in game axes (+Y up, +Z towards the viewer).
# Keep horizontal bands continuous, with deliberately faceted gold trim.
def xyz(p):
    return (p[0], -p[2], p[1])

def rgb(hexcode, shade=1):
    values = [int(hexcode[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(min(c*shade,1)**2.2 for c in values) + (1.,)

class Piece:
    def __init__(self, name, pivot=(0,0,0)):
        self.name, self.pivot = name, Vector(pivot)
        self.v, self.f, self.c = [], [], []

    def vert(self, v, tint, ao=1):
        self.v.append(xyz(Vector(v) - self.pivot))
        self.c.append(rgb(tint, ao))
        return len(self.v)-1

    def connect(self, low, high):
        for i, a in enumerate(low):
            n=(i+1)%len(low)
            self.f.append((a, high[i], high[n], low[n]))

    def lathe(self, bands, color, sides=24, folds=0, amount=0, phase=0, wrinkle=0):
        """Each ring has height, two radii, offset and optional baked occlusion."""
        first, prev = None, None
        for row, spec in enumerate(bands):
            y, rx, rz, x, z, ao = (list(spec)+[0,0,1][len(spec)-3:])[:6]
            loop=[]
            for j in range(sides):
                a=tau*j/sides
                ripple=cos(a*folds+phase+.3*row)+.34*sin(a*(folds+2)-.24*row)
                radius=1+amount*ripple
                dy=wrinkle*(sin(3*a+phase)+.3*cos(7*a))
                loop.append(self.vert((x+rx*radius*sin(a),y+dy,z+rz*radius*cos(a)),color,
                                      ao*(1+amount*ripple*1.38)))
            if prev:
                self.connect(prev,loop)
            else:
                first=loop
            prev=loop
        self.f += [tuple(first),tuple(reversed(prev))]

    def egg(self, center, radii, color, n=12, rings=7, tilt=0):
        x,y,z=center
        sx,sy,sz=radii
        prev=None
        for k in range(rings+1):
            b=pi*(k/rings-.5)
            loop=[]
            for j in range(n):
                a=tau*j/n
                dx=sin(a)*sx*max(.002,cos(b))
                dy=sy*sin(b)
                loop.append(self.vert((x+dx*cos(tilt)-dy*sin(tilt),y+dy*cos(tilt)+dx*sin(tilt),
                                       z+cos(a)*sz*max(.002,cos(b))),color,.95+.05*sin(b)))
            if prev:
                self.connect(prev,loop)
            prev=loop

    def cord(self, path, radius, color, n=7):
        prev=None
        for i, item in enumerate(path):
            p=Vector(item[:3])
            d=(Vector(path[min(i+1,len(path)-1)][:3])-Vector(path[max(0,i-1)][:3])).normalized()
            ref=Vector((0,0,1)) if abs(d.z)<.89 else Vector((1,0,0))
            b=d.cross(ref).normalized()
            c=b.cross(d)
            r=item[3] if len(item)>3 else radius
            loop=[self.vert(p+r*(b*sin(tau*j/n)+c*cos(tau*j/n)),color) for j in range(n)]
            if prev:
                self.connect(prev,loop)
            else:
                self.f.append(tuple(loop))
            prev=loop
        self.f.append(tuple(reversed(prev)))

    def binding(self,path,width,tint,edge):
        # Flat woven facing, with narrow piping on either side.
        previous=[]
        for j,point in enumerate(path):
            delta=Vector(path[min(j+1,len(path)-1)])-Vector(path[max(j-1,0)])
            across=Vector((-delta.y,delta.x,0)).normalized()*width
            row=[]
            for f,col,bow in [(-1,edge,0),(-.83,tint,.002),(0,tint,.005),(.83,tint,.002),(1,edge,0)]:
                row.append(self.vert(Vector(point)+across*f+Vector((0,0,bow)),col))
            if previous:
                for k in range(4):
                    self.f.append((previous[k],previous[k+1],row[k+1],row[k]))
            previous=row

    def box(self, center, size, color, bevel=.012):
        # A bevelled rectangular profile for lacquered and leather pieces.
        x,y,z=center
        w,h,d=[a*.5 for a in size]
        b=min(w*.55,h*.55,d*.55,bevel)
        prev=None
        for dh,inset in [(-h,b*.62),(-h+b,0),(h-b,0),(h,b*.62)]:
            loop=[]
            for s,t in [(1,1),(1,-1),(-1,-1),(-1,1)]:
                pts=[(w-b,d-inset),(w-inset,d-b)]
                if s*t<0:
                    pts.reverse()
                for px,pz in pts:
                    loop.append(self.vert((x+s*px,y+dh,z+t*pz),color))
            if prev:
                self.connect(prev,loop)
            else:
                self.f.append(tuple(loop))
            prev=loop
        self.f.append(tuple(reversed(prev)))

    def finish(self, parent):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.v,[],self.f)
        mesh.update()
        for poly in mesh.polygons:
            poly.use_smooth=len(poly.vertices)==4
        attr=mesh.color_attributes.new(name="Pigment",type="FLOAT_COLOR",domain="POINT")
        attr.data.foreach_set("color",[channel for col in self.c for channel in col])
        mesh.materials.append(paint)
        obj=bpy.data.objects.new(self.name,mesh)
        scene.collection.objects.link(obj)
        obj.parent=parent
        obj.location=xyz(self.pivot)
        if "_" in self.name and not self.name.endswith("_Head"):
            # Keep the shoulder and hip pivots coincident with the narrowed robe.
            obj.location.x*=.8
            obj.location.y*=.82
            for v in mesh.vertices:
                v.co.x*=.8
                v.co.y*=.82
        return obj

INK="241c22"
HAIR="231b21"
CREAM="d6c297"
GOLD="98723f"
BRASS="f7c564"
LEATHER="552b20"
SKIN="e9aa78"
COSTUME={
    "player":("344f55","6c3023","153745","c79974"),
    "ming":("444b50","865035","233847","c08157"),
    "qiao":("533b36","85663a","3d2932","d99964"),
    "lan":("405a59","8d5d42","203b54","cf9f78"),
    "potter":("7e433a","ad956e","644044","dcad8c"),
    "reader":("674a60","d2a761","44354b","dba377"),
    "fang":("355952","ac793b","313338","bf8055"),
    "letter":("4b5f89","d28c35","2d3549","e9aa74"),
    "ochre":("766149","938354","4f3834","e4a273"),
    "indigo":("3c5769","9d422b","283d4c","daa171"),
    "sage":("66794b","a69069","354634","d5a072"),
}

# CC0 head topology and age targets from MakeHuman MPFB. Only the face,
# cranium and upper neck are retained. See the accompanying asset notes.
import gzip
import json
from math import exp
with gzip.open(Path(__file__).with_name("heads.json.gz"),"rt") as source:
    heads=json.load(source)

def face(parent, kind, skin, robe, trim):
    grey=kind in ("ming","reader","fang")
    bun=kind in ("lan","reader","potter","player")
    hair="443c36" if grey else "211e1b"
    p=Piece(kind+"_Head",(0,1.57,0))
    form=heads[("female" if bun else "male")+("-old" if grey else "-young")]
    wide={"qiao":1.1,"fang":.96,"lan":.966,"reader":.97,"potter":1.04}.get(kind,1.)
    tint=rgb(skin)
    lip=rgb("963f37" if bun else "985746")
    blush=rgb("c66a57")
    # Paint at anatomical landmarks rather than sticking flat cheek patches on the mesh.
    for x,y,z in form["p"]:
        taper=max(0,min(1,(-y-.121)/.05))
        i=p.vert((wide*x*(1-.59*taper),1.585+y,(.062+z)*(1-.66*taper)),skin)
        mouth=-.067 if bun else -.077
        lipstick=exp(-((x/.023)**4+((y-mouth)/.008)**4)) if z>.013 else 0
        rouge=exp(-(((abs(x)-.049)/.025)**2+((y+.029)/.023)**2))*(.43 if bun else .19) if z>-.01 else 0
        shadow=.22*exp(-(((abs(x)-form["eye"])/.019)**2+(y/.013)**2)) if z>0 else 0
        shade=.95-shadow-.28*max(0,min(1,(-y-.112)/.038))
        p.c[i]=tuple(((tint[j]*(1-rouge)+blush[j]*rouge)*(1-lipstick)+lip[j]*lipstick)*shade for j in range(3))+(1.,)
        # Colour the roots directly on the skull, including a narrow widow's peak.
        hairline=.058-.032*min(1.,(abs(x)/.071)**3)-.005*exp(-(x/.012)**2)
        if z<-.02: hairline-=min(.155,(-z-.02)*2.)
        if y>hairline and (abs(x)<.079 or y>.025):
            p.c[i]=rgb(hair,.78+.18*cos(470*x))
    p.f.extend(form["f"])
    for side in [-1,1]:
        x=form["eye"]*side*wide
        p.egg((x,1.585,.063),(.0148,.0144,.0161),"cbb8a2",16,9)
        p.egg((x,1.584,.0776),(.0061,.0061,.0017),"38241b",14,6)
        p.egg((x,1.584,.0787),(.0037,.0037,.0011),"160f0c")
        p.egg((x+.002,1.586,.0802),(.0013,.0013,.0007),"e9d1a1",6,4)
        # Fit the brows to the skin on each individual brow ridge.
        brow=[]
        for j in range(9):
            px=side*(.014+.0058*j)
            py=.016+.006*sin(j*.41)
            z=max((v[2] for v in form['p'] if abs(v[0]-px)<.007 and abs(v[1]-py)<.01),default=.014)
            brow.append((px*wide,1.585+py,.063+z,(.002 if bun else .0035)*(1-.068*j)))
        p.cord(brow,.003,hair,6)
    # Hairline swept from the brow to the nape. Fine silk filaments catch the sun.
    def scalp(a,t,extra=0):
        theta=(1.92-.735*cos(a))*t
        return ((.095+extra)*sin(a)*sin(theta),1.584+(.139+extra)*cos(theta),
                -.029+(.133+extra)*cos(a)*sin(theta))
    prev=[]
    for row in range(13):
        ring=[p.vert(scalp(tau*i/48,.001+row/12),hair,.76+.19*sin(i*13.5)) for i in range(48)]
        if prev: p.connect(prev,ring)
        prev=ring
    for j in range(56):
        a=tau*j/56
        p.cord([scalp(a+.12*sin(t*pi),t,.001) for t in [1.,.84,.68,.5,.33,.15,.06]],
               .00125,"56463b" if grey else "322922",4)
    for s in [-1,1]:
        p.cord([(s*.079,1.625,.019,.017),(s*.081,1.584,.01,.011),(s*.078,1.546,.003,.003)],.008,hair)
    if bun:
        h={"reader":1.697,"potter":1.735,"lan":1.667,"player":1.636}[kind]
        p.egg((0,h,-.115),(.073,.067,.074),hair,24,12)
        for j in range(9):
            p.egg((0,h+(j-4)*.009,-.115),(.078-abs(j-4)*.003,.009,.077-abs(j-4)*.003),
                  "372d26" if j%2 else hair,18,5,.27)
        if kind!="player":
            p.cord([(-.099,h-.019,-.102),(.113,h+.027,-.094)],.0038,"977346")
            p.egg((.107,h+.026,-.094),(.012,.009,.01),"90a694" if kind=="potter" else "aa8951")
            for s in [-1,1]:
                p.egg((s*.095,1.531,-.023),(.004,.009,.004),"d7b981")
    if kind=="player":
        # Bamboo rain hat with narrow split-cane rings and a plaited rim.
        p.lathe([(1.649,.345,.345),(1.665,.35,.35),(1.723,.24,.24),
                 (1.797,.096,.096),(1.818,.038,.038),(1.819,.008,.008)],"a07948",64)
        for k in range(20):
            r=.347-.016*k
            y=1.666+.51*(.35-r)
            p.lathe([(y-.0017,r,r),(y+.0017,r,r)],"684625" if k%4==0 else "b8955e",64)
        for k in range(44):
            a=tau*k/44
            p.cord([(.032*sin(a),1.82,.032*cos(a)),(.354*sin(a),1.665,.354*cos(a))],.0017,"ceb17b",4)
        p.lathe([(1.649,.35,.35),(1.658,.356,.356),(1.666,.352,.352)],"684928",64)
        for s in [-1,1]:
            p.cord([(s*.134,1.67,.028),(s*.091,1.515,.039),(0,1.439,.057)],.003,LEATHER)
    elif not bun:
        # Soft cloth kerchiefs for labourers, a dark round cap for the merchant.
        cap="292728" if kind=="qiao" else ("3c4443" if grey else "474138")
        p.lathe([(1.629,.101,.137,0,-.031),(1.665,.11,.147,0,-.033),
                 (1.717,.091,.118,0,-.049),(1.754,.053,.069,0,-.065),
                 (1.759,.017,.019,0,-.073)],cap,36,9,.029,.32,.007)
        p.lathe([(1.622,.106,.142,0,-.03),(1.655,.112,.148,0,-.031)],"302e2c",36,6,.01,.62,.006)
        if kind!="qiao":
            for s in [-1,1]:
                p.cord([(0,1.64,-.173,.024),(s*.034,1.55,-.15,.019),(s*.055,1.435,-.136,.01)],.014,cap)
    if kind in ("ming","fang","qiao"):
        for s in [-1,1]:
            for j in range(6):
                p.cord([(s*.003,1.526-j*.001,.092,.0018),(s*.018,1.518-j*.001,.092,.002),
                        (s*(.031+j*.001),1.499-j*.001,.078,.0008)],.002,hair,4)
        if grey:
            for j in range(-10,11):
                x=j*.0022
                p.cord([(x,1.476,.083,.004),(x*.88,1.444,.075,.004),
                        (x*.57,1.377+abs(j)*.004,.06,.0008)],.003,"6d6255" if j%3==0 else hair,5)
    obj=p.finish(parent)
    obj["skin_faces"]=len(form["f"])
    obj.location.z-=.024
    obj.location.y-=.013
    for poly in obj.data.polygons: poly.use_smooth=True

def pack(p):
    # Split bamboo carrier, cloth bundle and a capped roll of maps.
    for side in [-1,1]:
        x=side*.196
        p.cord([(x,.806,-.241),(x,1.412,-.241)],.017,"75502f")
        p.cord([(x,.872,.113),(x,1.281,.126),(x,1.384,.022),(x,1.368,-.214)],.022,"725534")
    for j in range(14):
        y=.826+j*.037
        p.cord([(-.226,y,-.25),(.226,y,-.25)],.011,"ae8550")
    p.lathe([(.868,.186,.115,0,-.342),(.935,.219,.134,0,-.342),
             (1.117,.201,.131,0,-.342),(1.218,.153,.116,0,-.342),
             (1.261,.036,.048,0,-.342)],"424e50",36,9,.055,.33,.012)
    for side in [-1,1]:
        x=side*.137
        p.cord([(x,1.353,-.256),(x*.72,1.228,-.44),(x*.6,1.031,-.486),
                (x,.878,-.46),(x,.811,-.246)],.014,"957753")
    p.cord([(-.305,1.31,-.332),(.305,1.31,-.332)],.067,"c1a473",24)
    for x in [-.315,-.145,.122,.299]:
        p.cord([(x,1.31,-.332),(x+.021,1.31,-.332)],.073,LEATHER,14)

def figure(kind,index):
    robe,trim,under,skin=COSTUME[kind]
    female=kind in ("lan","potter","reader")
    parent=bpy.data.objects.new(kind,None)
    scene.collection.objects.link(parent)
    parent.location=(index%4*1.75,index//4*2,0)
    p=Piece(kind+"_Body")
    hem=.094 if female else (.525 if kind in ("ming","letter") else .298 if kind=="player" else .147)
    r=.349 if female else .3
    # Outer robe hangs from a cinched waist. A darker underlayer shows between pleats.
    p.lathe([(hem-.068,r*.928,.224,0,0,.8),(hem+.059,r*.89,.213),(1.024,.167,.126)],
            under,40,11,.047,.7,.013)
    p.lathe([(hem,r,.248,0,0,.9),(hem+.051,r*.996,.246),
             (hem+(1-hem)*.44,.265,.218),(hem+(1-hem)*.8,.217,.164),
             (.962,.183,.146,0,0,.78),(1.014,.178,.15)],under if female else robe,72,18 if female else 12,.049,1,.012)
    for dy,height,tint in [(0,.033,trim),(.042,.008,CREAM)]:
        p.lathe([(hem+dy,r+.008,.256),(hem+dy+height,r+.006,.255)],
                tint,72,18 if female else 12,.049,1,.012)
    p.lathe([(.942,.182,.141),(.99,.192,.153),(1.043,.186,.144),
             (1.113,.21,.173),(1.258,.244,.164),(1.316,.28,.15),
             (1.358,.211,.135),(1.382,.092,.086)],robe,36,8,.024,.45,.007)
    p.lathe([(1.331,.087,.079,0,-.024),(1.384,.07,.066,0,-.019),
             (1.429,.064,.063,0,-.011),(1.468,.063,.062,0,-.006)],skin,28)
    p.lathe([(1.337,.157,.113),(1.375,.123,.101),(1.398,.089,.088)],
            robe,36,8,.019,.2,.004)
    p.lathe([(1.391,.094,.091),(1.406,.088,.087)],CREAM,36,7,.011,.2,.003)
    if female:
        # Open, bound edges over a contrasting inner vest and wrapped skirt.
        p.lathe([(.612,.304,.244),(.76,.268,.204),(.954,.214,.176),
                 (1.06,.205,.176)],robe,52,9,.037,.22,.009)
        p.binding([(0,1.391,.109),(0,1.359,.14),(0,1.323,.17),(0,1.253,.188),(0,1.143,.199),
                   (0,1.066,.193),(0,1.014,.187)],.081,"c9ac85","957455")
        for side in [-1,1]:
            x=side*.082
            path=[(x*.79,1.401,.102),(x*.91,1.365,.146),(x,1.313,.18),(x,1.243,.19),
                  (x,1.147,.205),(x,1.058,.198),(x,1.009,.186),(x,.773,.218),(x,.61,.259)]
            p.binding(path,.027,trim,CREAM)
            if kind=="potter":
                for a,b in zip(path[1:5],path[2:6]):
                    for k in range(4):
                        v=Vector(a).lerp(Vector(b),k/4)+Vector((0,0,.006))
                        p.egg(v,(.005,.008,.0025),"bba571",8,4,.5*side)
    else:
        # The two edges overlap at the sternum. Only one runs on to the sash.
        p.binding([(-.076,1.397,.092),(-.09,1.365,.132),(-.103,1.335,.154),(-.09,1.287,.182),
                   (-.031,1.217,.199),(.054,1.152,.182)],.033,CREAM,trim)
        p.binding([(.076,1.397,.105),(.102,1.361,.143),(.116,1.332,.16),(.098,1.274,.185),
                   (.035,1.203,.212),(-.046,1.137,.206),(-.119,1.079,.166),
                   (-.184,1.009,.107)],.036,trim,CREAM)
    p.lathe([(.932,.228,.192),(.947,.227,.19),(.999,.219,.183),
             (1.014,.218,.181)],trim if female else "4c3629",36,6,.022,.4,.007)
    p.cord([(-.129,.98,.155),(-.103,.857,.216),(-.151,.659,.246)],.018,trim)
    p.cord([(-.124,.984,.156),(-.079,.864,.211),(-.056,.724,.226)],.012,trim)
    p.egg((.258,.804,-.021),(.095,.121,.094),LEATHER)
    p.cord([(.194,.985,.04),(.25,.908,.01),(.26,.859,.008)],.013,trim)
    if kind=="player":
        pack(p)
        p.lathe([(1.308,.18,.136),(1.335,.217,.195),
                 (1.384,.194,.18),(1.418,.152,.138)],trim,32,7,.041,.9,.016)
        p.cord([(-.159,1.389,.106),(-.093,1.328,.169),
                (.044,1.32,.203),(.136,1.358,.141)],.022,"803126")
        silk=Piece("player_Scarf",(.183,1.365,-.148))
        silk.cord([(.174,1.362,-.142,.048),(.256,1.299,-.281,.065),
                   (.318,1.124,-.406,.061),(.344,1.033,-.458,.045),
                   (.401,.895,-.52,.017)],.04,trim,6)
        silk.cord([(.18,1.365,-.168,.052),(.28,1.282,-.234,.049),
                   (.368,1.161,-.264,.045),(.413,1.054,-.272,.009)],.036,"8f3829",5)
        silk.finish(parent)
    if kind=="lan":
        p.egg((-.036,.947,.26),(.192,.253,.096),"9d5124",18,10,-.65)
        p.egg((-.04,.948,.295),(.176,.238,.078),"dda054",18,10,-.65)
        p.cord([(-.011,1.008,.331),(.383,1.51,.302)],.045,LEATHER)
        for j in range(4):
            x=j*.013
            p.cord([(-.149+x,.858,.371),(.349+x,1.483,.356)],.003,CREAM,4)
            p.egg((.339+x,1.477+j*.024,.316),(.055,.015,.016),GOLD,7,4)
    if kind=="ming":
        p.lathe([(.749,.264,.218),(.896,.235,.195),(.919,.224,.176)],"835233",24,5,.032)
        for j in range(3):
            p.box((-.151+.107*j,.85,.201),(.076,.123,.035),"b67443")
            p.cord([(-.16+.11*j,.9,.2),(-.184+.11*j,1.047,.195)],.015,LEATHER)
    p.finish(parent)
    face(parent,kind,skin,robe,trim)
    for s,suffix in [(-1,"L"),(1,"R")]:
        x=s*.115
        p=Piece(kind+"_Leg"+suffix,(x,.71,0))
        p.lathe([(.136,.071,.071,x,0),(.267,.082,.086,x,0),(.342,.102,.104,x,0),
                 (.431,.096,.096,x,.024),(.699,.125,.116,x,0)],under,16,6,.037)
        p.lathe([(.081,.079,.079,x,0),(.24,.081,.086,x,0),(.278,.087,.09,x,0)],"d7c5a4",14)
        for j in range(3):
            p.lathe([(.143+j*.048,.084,.091,x,0),(.157+j*.048,.085,.092,x,0)],LEATHER,14)
        p.lathe([(.009,.089,.137,x,.039),(.034,.096,.149,x,.048),(.084,.094,.137,x,.042),
                 (.12,.079,.108,x,.027),(.157,.077,.078,x,.0)],INK,16)
        p.lathe([(.01,.091,.141,x,.042),(.028,.098,.149,x,.046)],"b18d5a",16)
        p.finish(parent)
        x=s*.226
        p=Piece(kind+"_Arm"+suffix,(x,1.298,0))
        p.lathe([(.84,.124,.139,x,0,.86),(.917,.127,.142,x,0),
                 (1.077,.112,.123,x,-.009),(1.236,.12,.122,x,0),
                 (1.297,.104,.111,x,0),(1.346,.064,.072,x,0),(1.356,.018,.029,x,0)],robe,32,7,.077,.16,.012)
        p.lathe([(.814,.116,.13,x,0),(.826,.13,.145,x,0),(.875,.131,.145,x,0)],trim,20)
        p.lathe([(.869,.132,.146,x,0),(.881,.132,.146,x,0)],CREAM,20)
        p.egg((x,.772,.027),(.053,.077,.066),skin,16,9)
        for j in range(4):
            z=-.017+j*.027
            p.cord([(x,.767,z,.019),(x,.711,z,.016),
                    (x-s*.017,.669+abs(1-j)*.011,z,.01)],.014,skin,8)
        p.egg((x-s*.048,.782,.073),(.021,.05,.026),skin,10,7)
        p.finish(parent)

for index, name in enumerate(COSTUME):
    figure(name,index)

# One mesh of silk panels under separate dark hoops, plus the fringe and tail.
def lantern():
    parent=bpy.data.objects.new("Lantern",None)
    scene.collection.objects.link(parent)
    parent.location=(5.3,4,1.75)
    p=Piece("Silk")
    p.lathe([(-.26,.106,.106,0,0,.63),(-.23,.154,.154,0,0,.72),
             (-.17,.205,.205,0,0,.9),(0,.23,.23),(.17,.205,.205,0,0,.9),
             (.23,.154,.154,0,0,.74),(.26,.106,.106,0,0,.63)],"fa4516",24,12,.016)
    p.finish(parent)
    p=Piece("Frame")
    for s in [-1,1]:
        y=s*.263
        p.lathe([(y-.035,.113,.113),(y,.138,.138),(y+.035,.11,.11)],LEATHER,18)
        p.lathe([(y-.012,.141,.141),(y+.012,.141,.141)],BRASS,18)
    for j in range(8):
        a=tau*j/8
        p.cord([(r*sin(a),y,r*cos(a)) for y,r in [(-.24,.149),(-.17,.211),(0,.235),(.17,.211),(.24,.149)]],
               .004,"be4721",4)
    p.cord([(0,.286,0),(0,.694,0)],.008,LEATHER)
    p.cord([(0,-.286,0),(0,-.351,0)],.013,BRASS)
    p.egg((0,-.347,0),(.035,.037,.035),BRASS,8,4)
    for k in range(8):
        a=tau*k/8
        p.cord([(.014*sin(a),-.365,.014*cos(a)),(.03*sin(a),-.512,.03*cos(a))],.0065,"c82e13",4)
    p.finish(parent)
lantern()

def prop(name, x, y):
    node=bpy.data.objects.new(name,None)
    scene.collection.objects.link(node)
    node.location=(x,y,0)
    return node

def tree(is_willow):
    """Branch paths are tapered sweeps. Leaves are curved, double-sided fans."""
    name="Willow" if is_willow else "Peach"
    parent=prop(name,10,0 if is_willow else 8)
    bark=Piece(name+"Wood")
    foliage=Piece(name+"Leaf")
    trunk="49302a" if is_willow else "50332c"
    bark.cord([(0,-.09,0,.42),(-.055,.33,.025,.27),(.092,1.086,.056,.232),
               (.052,1.72,-.086,.187),(-.195,2.51,-.02,.166),(.083,3.22,.19,.097),
               (.29,4.01,.47,.034)],.2,trunk,10)
    for i in range(7):
        a=i*2.4
        bark.cord([(0,.48,0,.16),(.34*sin(a),.08,.34*cos(a),.118),
                   (.65*sin(a+.19),.006,.65*cos(a+.19),.016)],.12,trunk,6)
    def leaf(p,u,v,col):
        coords=[p-u,p+v,p+u+Vector((0,-.04,0)),p-v]
        idx=[foliage.vert(pt,col,shade) for pt,shade in zip(coords,[.87,1,1.08,.96])]
        foliage.f.append(tuple(idx))
    for k in range(10):
        a=k*2.4
        out=Vector((sin(a),0,cos(a)))
        tangent=Vector((cos(a),0,-sin(a)))
        length=2.65-k*.174+rng.uniform(-.24,.26)
        y=3.55+k*.265
        base=Vector((-.071,1.61+k*.14,-.04))
        end=out*length+Vector((0,y,0))
        elbow=base.lerp(end,.52)+tangent*rng.uniform(-.36,.36)-Vector((0,.414,0))
        bark.cord([(*base,.142-k*.005),(*elbow,.096),(*elbow.lerp(end,.58)+tangent*.132,.055),
                   (*end,.014)],.129,trunk,7)
        for j in range(4):
            start=elbow.lerp(end,.23+j*.18)
            side=(-1 if j%2 else 1)
            tip=start+out*.39+tangent*rng.uniform(.41,.89)*side+Vector((0,rng.uniform(.275,.738),0))
            middle=start.lerp(tip,.56)+out*.14
            bark.cord([(*start,.048),(*middle,.041),(*tip,.009)],.05,"644032",5)
            # A shaded core supports overlapping sprays, without opaque spheres
            # defining the outer silhouette of the canopy.
            for c in range(3):
                centre=middle.lerp(tip,c*.51)+tangent*rng.uniform(-.34,.34)
                tone=rng.choice(["476732","647e3e","648838"] if is_willow else
                                ["c85e60","d86f73","dd7777"])
                bark.cord([(*middle,.018),(*centre,.007)],.01,trunk,4)
                for _ in range(59 if not is_willow else 32):
                    theta=rng.uniform(0,tau)
                    radial=Vector((cos(theta),0,sin(theta)))
                    turn=Vector((-sin(theta),0,cos(theta)))
                    dy=rng.uniform(-.88,1.)
                    pos=centre+radial*(rng.uniform(.22,.62)*sqrt(1-dy*dy))+Vector((0,dy*.327,0))
                    tone=rng.choice(["54602c","777d3d","8b9245","737c39"] if is_willow else
                                    ["cf938c","dfa59a","e4b1a5","f1d1c4","b5706d","8d8c50","606433"])
                    if dy<-.26:
                        tone="515c32" if is_willow else "a8625e"
                    blade=radial*rng.uniform(.068,.147)+Vector((0,rng.uniform(-.1,.126),0))
                    leaf(pos,blade,turn*rng.uniform(.039,.094),tone)
                    if not is_willow:
                        leaf(pos,turn*.087+Vector((0,.063,0)),radial*.055,tone)
            if is_willow:
                for strand in range(3):
                    q=tip+out*rng.uniform(-.19,.64)+tangent*rng.uniform(-.42,.41)
                    height=rng.uniform(1.62,3.74)
                    tip2=q-Vector((0,height,0))+out*.16
                    for i in range(14):
                        p=q.lerp(tip2,i/14)+tangent*(.122*sin(i*.4+strand))
                        blade=out*.044+Vector((0,-.163,0))
                        col=rng.choice(["83883f","52612f","738039","939854"])
                        leaf(p,blade,tangent*.024,col)
                        if i%2==0:
                            leaf(p+tangent*.064,blade+tangent*.089,out*.019,col)
    bark.finish(parent)
    foliage.finish(parent)

def sampan():
    boat=Piece("Hull")
    parent=prop("Sampan",1,-5)
    # Curve both ends above the waterline and taper the bow.
    rows=[]
    for j in range(17):
        u=j/8-1
        x=u*3.18
        y=.092+.51*(abs(u)**4)
        w=.922-.619*abs(u)**3
        ring=[]
        for t,h in [(-.74,-.19),(-1,.28),(-1,.399),(-.9,.405),(-.85,.22),
                    (.85,.22),(.9,.405),(1,.399),(1,.28),(.74,-.19)]:
            ring.append(boat.vert((x,y+h,t*w),"814124" if h<.28 else "bc7437",.9+.12*abs(u)))
        if rows:
            boat.connect(rows[-1],ring)
        rows.append(ring)
        if 1<=j<=15:
            boat.box((x,y+.216,0),(.38,.05,w*1.67),"ad6536" if j%2 else "995330")
    boat.f.extend([tuple(rows[0]),tuple(reversed(rows[-1]))])
    for s in [-1,1]:
        for lift,tint,thick in [(0,"3e2620",.049),(.069,"d4a05b",.022),(-.18,"48251e",.034)]:
            path=[]
            for j in range(17):
                u=j/8-1
                path.append((3.18*u,.501+.51*abs(u)**4+lift,s*(.923-.613*abs(u)**3),thick))
            boat.cord(path,thick,tint)
        boat.box((s*1.872,.541,0),(.33,.086,1.46),"60301d")
        boat.cord([(s*2.29,.48,.594),(s*2.29,1.726,.594)],.031,LEATHER)
        for j in range(4):
            x=s*(2.38+j*.03)
            boat.cord([(x,.49,-.44),(x,.702,-.44)],.024,GOLD,5)
    for j in range(30):
        a,b=pi*j/30,pi*(j+1)/30
        z=.89*(cos(a)+cos(b))*.5
        y=.517+1.172*(sin(a)+sin(b))*.5
        boat.cord([(-1.61,y,z),(1.116,y,z)],.065,["755332","86623e","7a5b36"][j%3],6)
    for j in range(5):
        x=-1.619+j*.688
        boat.cord([(x,.516+1.245*sin(pi*i/18),.964*cos(pi*i/18)) for i in range(19)],.034,LEATHER,6)
    boat.cord([(-.86,.722,.588),(2.53,-.072,2.1)],.043,LEATHER)
    boat.egg((2.46,-.02,2.054),(.34,.053,.119),"a55925",8,4,-.18)
    boat.finish(parent)

def wicker():
    basket=Piece("Woven")
    parent=prop("Basket",5,-5)
    basket.lathe([(.01,.31,.31),(.076,.337,.337),(.52,.406,.406),(.574,.413,.413)],"ae6d32",20)
    for i in range(12):
        a=tau*i/12
        basket.cord([(.304*cos(a),.035,.304*sin(a)),(.415*cos(a),.573,.415*sin(a))],
                    .017,"784326",5)
    for j in range(11):
        y=.043+.052*j
        r=.339+.0079*j
        basket.lathe([(y-.009,r,r),(y+.009,r,r)],"a07a4b" if j%3 else "754121",24)
    for i in range(3):
        x=.196*cos(i*tau/3)
        z=.196*sin(i*tau/3)
        for y in [.614,.683]:
            basket.lathe([(y-.057,.075,.075,x,z),(y-.03,.113,.113,x,z),
                          (y+.027,.141,.141,x,z),(y+.043,.147,.147,x,z),
                          (y+.041,.131,.131,x,z),(y+.012,.104,.104,x,z),
                          (y-.01,.071,.071,x,z)],"94a99d",14)
            basket.lathe([(y+.024,.145,.145,x,z),(y+.032,.147,.147,x,z)],"2d5c6e",14)
    basket.finish(parent)

tree(True)
tree(False)
sampan()
wicker()

# Keep each piece an editable mesh and its object origin at the animation pivot.
import bmesh
for obj in scene.objects:
    if obj.type!="MESH":
        continue
    bm=bmesh.new()
    bm.from_mesh(obj.data)
    # The cropped neck is an open surface. Its authored outward winding is
    # authoritative, since volume-based inference can flip it inside out.
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[int(obj.get("skin_faces",0)):])
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()

bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(EDIT/"Kinsay.blend"),compress=True)
bpy.ops.export_scene.gltf(filepath=str(OUT/"kinsay.glb"),export_format="GLB",
                          export_yup=True, export_animations=False,
                          export_materials="EXPORT",export_normals=True)
