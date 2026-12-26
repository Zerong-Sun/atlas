"""Original carved table players. Run with Blender 4.2 (or its Python module)."""
from pathlib import Path
from math import sin, cos, tau, radians
import bpy
from mathutils import Vector, Euler

root = Path(__file__).resolve().parents[3]
(root.parent / 'model-sources/tables').mkdir(parents=True, exist_ok=True)
(root / 'assets/minigames/players').mkdir(parents=True, exist_ok=True)
gold, cream, ink, rose = 'e2aa52', 'fff0cb', '251a21', '9e4236'
cast = {
    'venice': ('dc8f5e', '6b3426', '9e382d', '283b51'),
    'zayton': ('df9964', '251e26', '246467', '253046'),
    'ormus': ('bb6a40', '35242c', '1f5263', 'f2d49e'),
    'tauris': ('c37848', '503430', '632c40', '36807c'),
    'zhou': ('d79461','352c2b','485f72','83382b'),
    'lin': ('d58b55','282023','596245','803c28'),
    'jin': ('dc9966','aa9a88','293f53','a33825'),
    'beatrice': ('f2ae7e','85371f','902433','57452b'),
    'bjorn': ('d59967','c5b7a0','53543e','6b3927'),
    'selma': ('d4925c','332224','d99a3d','226765'),
    'mira': ('db9163','261b22','155266','ce8a37'),
    'sahl': ('b37046','2e2022','a54225','1c5055'),
    'nadir': ('b67147','46312c','254b55','963924')
}


mentors = tuple(cast)[4:]
ladies = ('jin','beatrice','selma','mira')
def form(bone, color, center, sections, tilt=(0,0,0), n=24):
    # Sections run from bottom to top. Local depth is negative toward camera.
    start = len(vertices)
    rot = Euler(tuple(map(radians,tilt))).to_matrix()
    for j, (z,rx,ry,*offset) in enumerate(sections):
        for i in range(n):
            a = tau*i/n
            pos = (rx*cos(a)+(offset[0] if offset else 0),ry*sin(a),z)
            vertices.append(Vector(center)+rot@Vector(pos))
            weights.setdefault(bone,[]).append(len(vertices)-1)
            if j:
                k = start+j*n+i
                l = start+j*n+(i+1)%n
                faces.append((k-n,l-n,l,k))
                colors.append(color)
    faces.extend([tuple(reversed(range(start,start+n))),tuple(range(len(vertices)-n,len(vertices)))])
    colors.extend([color,color])


def oval(bone,color,pos,r,tilt=(0,0,0),n=16):
    a,b,c = r
    form(bone,color,pos,[(c*sin(t),a*cos(t),b*cos(t))
                         for t in [(i/10-.5)*3.08 for i in range(11)]],tilt,n)


def shape(city):
    skin, hair, coat, wrap = cast[city]
    east = city=='zayton'
    pearls = city=='ormus'
    ven = city=='venice'
    form('Chest',coat,(0,0,0),[(0,.49,.31),(.37,.50,.34),(.58,.55,.32),
        (.71,.50,.28),(.78,.38,.25),(.83,.2,.17)])
    oval('Chest',skin,(0,0,.85),(.187,.16,.21))
    for i in (-1,1):
        # Cross collar, edging and fastenings.
        for dy, width, color in [(0,.069,wrap),(-.016,.016,gold)]:
            oval('Chest',color,(i*.126,-.298+dy,.58),(.32,.04,width),(0,-i*49,0))
        side = 'L' if i<0 else 'R'
        oval('Arm'+side,coat,(i*.504,0,.442),(.176,.194,.342),(0,-i*17,0))
        oval('Sleeve'+side,coat,(i*.478,-.226,.267),(.184,.31,.161),(-13,0,-i*24))
        for j,col in enumerate([gold,wrap,gold]):
            oval('Sleeve'+side,col,(i*(.4-.014*j),-.37-.028*j,.302+.009*j),
                 (.164,.048,.16),(-13,0,-i*24))
        oval('Hand'+side,skin,(i*.314,-.52,.348),(.127,.141,.096),(-14,0,-i*26))
        for j in range(4):
            oval('Hand'+side,skin,(i*(.208+j*.05),-.623+.014*j,.34-.008*j),
                 (.034,.095-.007*j,.043),(11,0,-i*16),10)
        oval('Hand'+side,skin,(i*.213,-.524,.389),(.051,.100,.053),(17,0,-i*42))
        if pearls or city=='tauris':
            oval('Hand'+side,gold,(i*.31,-.617,.354),(.04,.02,.046))
    for j in range(3):
        oval('Chest',gold,(0,-.34,.19+j*.072),(.032,.019,.032))
    form('Head',skin,(0,0,0),[(.83,.14,.18),(.87,.24,.24),(.98,.349,.314),
        (1.14,.407,.355),(1.32,.417,.356),(1.47,.371,.33),(1.58,.24,.24),(1.62,.12,.1)],n=32)
    oval('Head',hair,(0,.105,1.294),(.433,.345,.425))
    if not east and city not in ladies:
        form('Head',hair,(0,-.112,0),[(.685 if pearls else .795,.095,.09),
            (.853,.234,.22),(.978,.329,.244),(1.047,.342,.219),(1.10,.33,.195)])
        for j in range(-2,3):
            oval('Head',hair,(j*.092,-.263,.919),(.097,.094,(.235 if pearls else .135)-.012*abs(j)),(8,j*7,0))
    for i in (-1,1):
        oval('Head',skin,(i*.399,-.014,1.135),(.084,.073,.121))
        oval('Head',rose,(i*.431,-.068,1.137),(.035,.024,.067))
        oval('Head',hair,(i*.36,-.106,1.331),(.079,.117,.187),(0,0,i*14))
        if ven:
            for j in range(3):
                oval('Head',hair,(i*(.341+j*.027),-.036,1.026+.09*j),(.10,.154,.113))
        if not east and city not in ladies:
            oval('Head',hair,(i*.103,-.35,1.039),(.137,.060,.05),(0,i*17,i*14))
        oval('Head','c36948' if east or ven else 'a4513e',(i*.265,-.264,1.124),(.086,.015,.042),(0,0,i*38))
        side = 'L' if i<0 else 'R'
        oval('Eyes',cream,(i*.158,-.328,1.213),(.095,.036,.071),(0,0,i*20))
        oval('Eyes',ink,(i*.149,-.356,1.208),(.051,.026,.065),(0,0,i*20))
        oval('Eyes',cream,(i*.148-.014,-.38,1.232),(.014,.008,.017),n=10)
        arch = {'jin':-7,'mira':0,'selma':1,'beatrice':-3,'lin':5,'bjorn':-4,'zhou':-2,
                'sahl':2,'nadir':0}.get(city,11)
        if city in mentors:
            oval('Brow'+side,hair,(i*.168,-.328,1.342),(.116,.033,.026),(0,-i*arch,i*24))
        else:
            oval('Brow'+side,hair,(i*.168,-.328,1.33),(.128,.033,.031),(0,-i*arch,i*24))
    oval('Head',ink,(0,-.358,.989),(.079,.016,.021))
    oval('Head',skin,(0,-.353,1.146),(.069,.083,.113),(-14,0,0))
    oval('Head',skin,(0,-.39,1.097),(.091,.083,.059))
    if city in mentors:
        attire(city,hair,coat,wrap)
    elif east:
        form('Head',wrap,(0,0,0),[(1.414,.444,.386),(1.52,.46,.38),
             (1.718,.325,.27),(1.75,.192,.164)])
        oval('Head',ink,(0,.031,1.764),(.164,.148,.11))
        for j in range(2):
            oval('Head',coat,(0,.35,1.29-j*.19),(.09,.055,.433),(12,26-j*15,0))
        oval('Head',gold,(0,-.39,1.496),(.071,.017,.05))
        oval('Head',coat,(0,-.402,1.496),(.046,.012,.035))
    elif ven:
        form('Head',coat,(0,0,0),[(1.43,.45,.384),(1.55,.488,.421),
             (1.67,.45,.38,-.054),(1.76,.316,.299,-.127),(1.8,.137,.12,-.247)],(0,0,0))
        oval('Head',cream,(.352,-.26,1.686),(.053,.036,.2),(0,29,27))
        oval('Head',gold,(.289,-.316,1.565),(.058,.04,.061))
    else:
        oval('Head',coat,(0,.013,1.596),(.471,.415,.292))
        for j in range(5):
            oval('Head',wrap if j%2==0 else ('e4b973' if pearls else '28585f'),
                 (0,0,1.555+.046*j),(.535-.016*j,.453-.009*j,.127),(0,(-1)**j*14,0),32)
        oval('Head',gold,(0,-.441,1.606),(.075,.036,.105))
        oval('Head',coat,(0,-.461,1.606),(.051,.031,.076))
        if pearls:
            for j in range(-5,6):
                oval('Head',cream,(.35*sin(j*.17),-.29*cos(j*.17),.524+j*j*.009),(.032,)*3,n=10)
    if ven or east:
        form('Head',gold,(0,0,0),[(1.433,.45,.394),(1.452,.453,.394)])
    form('Table','533530',(0,-.282,0),[(.001,.84,.653),(.12,.84,.653),(.168,.863,.68),(.199,.854,.67)],n=48)
    form('Table',gold,(0,-.282,0),[(.121,.854,.671),(.143,.86,.679)],n=48)
    oval('Table',coat,(0,-.49,.196),(.581,.371,.012),n=36)
    if city in mentors:
        instrument(city,coat,wrap)
        return
    for j in range(5):
        oval('Table',gold,((j-2)*.073,-.766,.208),(.034,.034,.009))

def attire(city,hair,coat,wrap):
    if city in ('zhou','lin'):
        # Folded cap or winged hat; bound beard and ivory pin.
        form('Head',ink,(0,0,0),[(1.403,.436,.39),(1.51,.448,.39),
             (1.53,.34,.339),(1.76,.318,.295),(1.795,.26,.265)],n=12)
        oval('Head',hair,(0,-.223,.827),(.122,.119,.245),(12,0,0))
        for i in (-1,1):
            if city=='lin':
                oval('Head',ink,(i*.514,.07,1.47),(.235,.051,.072),(0,-9*i,0))
            else:
                oval('Head','524245',(i*.152,-.243,1.58),(.205,.056,.068),(0,22*i,0))
        oval('Head',gold,(0,-.395,1.467),(.054,.027,.05))
    elif city=='bjorn':
        for i in range(-2,3):
            oval('Head',hair,(.098*i,-.283,.876),(.091,.1,.244-.027*abs(i)),(7,0,0))
        form('Head','624034',(0,0,0),[(1.40,.44,.38),(1.53,.46,.409),
            (1.665,.38,.325), (1.728,.294,.242),(1.76,.15,.118)])
        form('Head','ac7243',(0,0,0),[(1.4,.448,.389),(1.46,.463,.408)])
        for i in (-1,1):
            for j in range(6):
                oval('Chest','866140' if j%2 else 'aa825a',(i*(.22+.069*j),-.122,.74-.035*j),(.116,.156,.141))
            oval('Chest',gold,(.34*i,-.277,.642),(.084,.026,.084))
    elif city in ('nadir','sahl'):
        oval('Head',cream,(0,.03,1.564),(.475,.44,.285))
        for j in range(4):
            oval('Head',('dfb176' if city=='nadir' else 'e6ca94') if j%2 else cream,
                 (0,0,1.506+.069*j),(.531-j*.018,.451-j*.022,.113),(0,(-1)**j*16,0),28)
        oval('Head',wrap,(0,-.439,1.554),(.088,.025,.125))
        oval('Head',gold,(0,-.464,1.546),(.047,.019,.071))
        oval('Chest',cream,(.453,.014,.83),(.113,.174,.61),(0,-11,0))
    else:
        veil = {'selma':'246968','mira':'ead3a7','jin':hair,'beatrice':'ffedd1'}[city]
        oval('Head',veil,(0,.108,1.44),(.468,.436,.356))
        for i in (-1,1):
            # Swept hair, curled braid and a pair of dangling ear jewels.
            oval('Head',hair,(i*.159,-.242,1.506),(.261,.143,.122),(0,i*28,i*23))
            oval('Head',veil,(i*.39,.12,1.173),(.147,.245,.57),(0,-i*9,0))
            if city in ('beatrice','selma'):
                for j in range(7):
                    oval('Head',hair,(i*(.355+.019*(j%2)),-.105,.99-.067*j),(.065,.074,.092))
            for j,col in enumerate([gold,coat,cream]):
                oval('Head',col,(i*.415,-.128,1.062-j*.064),(.034,.032,.051))
            oval('Head',ink,(i*.221,-.335,1.248),(.062,.021,.014),(0,-i*9,i*12))
            oval('Head',rose,(i*.038,-.36,1.002),(.059,.013,.02),(0,-i*16,0))
        if city=='jin':
            oval('Head',hair,(0,.117,1.755),(.188,.18,.142))
            oval('Head',gold,(.12,0,1.739),(.4,.025,.025),(0,-10,0))
            for i in (-1,1):
                oval('Head',gold,(i*.396,-.172,1.419),(.068,.057,.072))
        else:
            for i in (-1,1):
                oval('Head',veil,(i*.245,-.132,1.621),(.303,.203,.117),(0,i*33,0))
                oval('Head',gold,(i*.227,-.302,1.612),(.238,.036,.019),(0,i*31,i*20))
        for j in range(-4,5):
            oval('Chest',gold if j else wrap,(.05*j,-.355,.525+j*j*.009),(.031 if j else .066,.036,.036 if j else .076))


def instrument(city,coat,wrap):
    # Volumetric tools sit on the desk or follow the gesturing hand.
    bone = 'HandL'
    if city=='beatrice':
        for i in (-1,0,1):
            # Squared ivory cards, inset coloured lozenge.
            for col,y,w,h in [(gold,0,.127,.191),(cream,-.011,.116,.178),(coat,-.022,.059,.081)]:
                form(bone,col,(-.32+i*.126,-.65+i*.03+y,.492-abs(i)*.027),
                     [(-h,w,.009),(h,w,.009)],(0,i*28,0),n=8)
    elif city in ('lin','zhou','bjorn'):
        oval(bone,'bc8447' if city=='bjorn' else '724731',(-.32,-.586,.529),
             (.111 if city=='bjorn' else .029,.034,.381),(0,-18,0))
        if city=='bjorn':
            for i in (-1,1):
                oval(bone,ink,(-.364,-.622,.667+.06*i),(.079,.013,.014),(0,i*41,0))
        else:
            oval(bone,cream,(-.423,-.588,.855),(.049,.045,.072),(0,-18,0))
        for i in range(3):
            oval('Table',cream,(.011,-.717+.044*i,.228),(.231,.034,.018))
    elif city=='mira':
        for i,col in enumerate([gold,ink,'cf8d39',coat]):
            r=.208-i*.021
            oval(bone,col,(-.335,-.569-.012*i,.577),(r,.029,r),n=24)
        for angle in range(0,180,45):
            oval(bone,gold,(-.335,-.645,.577),(.16,.013,.012),(0,angle,0))
        oval(bone,cream,(-.335,-.656,.577),(.036,.02,.036))
    elif city=='jin':
        for i in (-1,1):
            oval('Table',rose,(i*.092,-.747,.243),(.059,.128,.041),(0,0,-26*i))
        for i in range(5):
            oval(bone,gold,(-.318+(i-2)*.043,-.534,.513+(i%2)*.034),(.021,.021,.227),(0,7*(i-2),0))
        form(bone,wrap,(-.318,-.53,.46),[(-.112,.094,.087),(.069,.122,.118)])
    elif city=='selma':
        form(bone,cream,(-.303,-.556,.464),[(-.06,.072,.063),(.078,.138,.126)])
        oval(bone,wrap,(-.303,-.556,.511),(.137,.124,.018))
        oval(bone,'4f2a17',(-.303,-.556,.545),(.116,.11,.01))
        oval('Table',cream,(0,-.717,.226),(.178,.12,.02))
    elif city=='nadir':
        oval(bone,gold,(-.322,-.55,.436),(.164,.115,.075))
        oval(bone,gold,(-.459,-.54,.481),(.127,.039,.032),(0,22,0))
        oval(bone,'f48224',(-.56,-.539,.621),(.055,.049,.14),(0,-12,0))
        oval(bone,'fff09a',(-.56,-.577,.601),(.037,.033,.091))
    else:
        oval('Table','cd8346',(0,-.761,.254),(.24,.127,.048))
        oval('Table','f4d59c',(0,-.761,.279),(.212,.103,.027))
        for i in range(-2,3):
            oval('Table',ink,(i*.057,-.788,.306),(.015,.019,.009),n=8)
        oval(bone,gold,(-.28,-.59,.495),(.024,.026,.25),(0,31,0))


def build(city):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.render.fps = 30
    shape(city)
    arm = bpy.data.armatures.new('Carving')
    rig = bpy.data.objects.new('Player',arm)
    scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    def joint(name,pos,parent=None):
        bone = arm.edit_bones.new(name)
        bone.head = pos
        bone.tail = Vector(pos)+Vector((0,0,.12))
        if parent:
            bone.parent = arm.edit_bones[parent]
    joint('Table',(0,0,0))
    joint('Chest',(0,0,.15),'Table')
    joint('Head',(0,0,.84),'Chest')
    joint('Eyes',(0,-.35,1.21),'Head')
    for i, side in [(-1,'L'),(1,'R')]:
        joint('Brow'+side,(i*.168,-.33,1.33),'Head')
        joint('Arm'+side,(i*.417,0,.676),'Chest')
        joint('Sleeve'+side,(i*.562,-.06,.227),'Arm'+side)
        joint('Hand'+side,(i*.375,-.44,.319),'Sleeve'+side)
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh = bpy.data.meshes.new('Painted wood')
    mesh.from_pydata(vertices,[],faces)
    obj = bpy.data.objects.new(city,mesh)
    scene.collection.objects.link(obj)
    palette = sorted(set(colors))
    for color in palette:
        mat = bpy.data.materials.new(color)
        mat.diffuse_color = [((v/255+.055)/1.055)**2.4 for v in bytes.fromhex(color)]+[1]
        mat.roughness = .81
        mesh.materials.append(mat)
    for poly,color in zip(mesh.polygons,colors):
        poly.material_index = palette.index(color)
        poly.use_smooth = len(poly.vertices)==4
    for name,ids in weights.items():
        obj.vertex_groups.new(name=name).add(ids,1,'REPLACE')
    obj.parent = rig
    obj.modifiers.new('Jointed carving','ARMATURE').object = rig
    # Angles are in bone space (local Y up). Ease the gaze ahead of the wrist.
    rig.animation_data_create()
    clips = animations.copy()
    if city in mentors:
        # Point to a detail, pause for a reply, then withdraw the hand.
        clips['Explain'] = [(1,*rest),(7,10,12,4,0,3,0),(15,4,21,30,16,6,0),
                            (29,6,20,28,18,4,0),(36,10,9,13,4,0,1),(45,*rest)]
        clips['Encourage'] = [(1,*rest),(6,4,-3,6,2,2,0),(12,14,1,8,2,5,1),
                              (20,2,6,10,2,5,0),(28,8,3,6,0,0,0),(39,*rest)]
    for action, keys in clips.items():
        clip = bpy.data.actions.new(action)
        clip.use_fake_user = True
        rig.animation_data.action = clip
        for frame, tilt, look, lift, reach, brow, blink in keys:
            if city in mentors:
                if action not in ('Explain','Encourage'): look = -look
                brow *= .6
                lift *= (.58 if city in ('bjorn','mira','zhou','lin','nadir') else .8)
                reach *= .76
                tilt *= 1.18 if city in ('jin','bjorn') else .87
            for bone in rig.pose.bones:
                angles = {'Chest':(tilt*.26,look*.2,0),'Head':(tilt,look,brow*.45),
                    'ArmL':(-lift*.13,reach*.36,-lift*.21),'SleeveL':(-lift,reach,0),
                    'HandL':(lift*.52,0,lift*.75),'SleeveR':(-abs(tilt)*.6,0,0),
                    'BrowL':(0,0,brow),'BrowR':(0,0,-brow)}
                bone.rotation_mode = 'XYZ'
                bone.rotation_euler = tuple(map(radians,angles.get(bone.name,(0,0,0))))
                bone.keyframe_insert('rotation_euler',frame=frame)
                if bone.name=='Eyes':
                    bone.scale.y = 1-blink*.95
                    bone.keyframe_insert('scale',frame=frame)
                if bone.name.startswith('Brow'):
                    bone.location.y = brow*.002
                    bone.keyframe_insert('location',frame=frame)
    rig.animation_data.action = bpy.data.actions['Watch']
    scene.frame_end = 120
    scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=str(root.parent/'model-sources/tables'/f'{city}.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(root/'assets/minigames/players'/f'{city}.glb'),
        export_format='GLB',export_animation_mode='ACTIONS',export_force_sampling=True,
        export_optimize_animation_size=True,export_frame_range=False)

# frame, nod, gaze, elbow, sweep, eyebrow, eyelids
rest = (4,-9,0,0,0,0)
animations = {
    'Watch':[(1,*rest),(30,7,-13,2,0,1,0),(52,5,-6,1,0,1,0),
        (55,5,-6,1,0,1,1),(58,5,-6,1,0,1,0),(84,2,1,0,0,2,0),(121,*rest)],
    'Offer':[(1,*rest),(5,10,-14,8,4,3,0),(10,7,-20,24,-15,7,0),
        (15,9,-19,10,-24,3,0),(23,*rest)],
    'Salute':[(1,*rest),(6,-6,2,23,8,9,0),(13,16,-3,38,14,6,1),
        (19,13,-3,30,14,4,0),(30,1,-4,6,2,2,0),(37,*rest)],
    'Rue':[(1,*rest),(6,-6,5,5,0,-6,0),(11,2,-15,9,0,-8,1),
        (17,9,10,13,0,-6,0),(24,11,-18,6,0,-4,0),(36,*rest)],
    'Think':[(1,*rest),(7,10,-12,13,5,-4,0),(16,6,-4,45,16,6,0),
        (26,7,-5,42,14,5,0),(36,*rest)]
}
import sys
requested = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else cast
for player in requested:
    vertices, faces, colors, weights = [], [], [], {}
    build(player)
