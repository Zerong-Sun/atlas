"""Build the hand-bound portrait busts with Blender 4.2. See MINIGAME_REVIEW.md."""
import sys
from pathlib import Path
from math import radians, sin, cos, tau

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import Delaunay
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sitters import cast

ROOT = Path(__file__).resolve().parents[3]
SOURCES = ROOT.parent / "model-sources/tables"
OUTPUT = ROOT / "assets/minigames/players"


# All cuts, feature loops and pivots use the registration frame in sitters.py.
S = 2
W, H = 320*S, 384*S
Y, X = np.mgrid[:H, :W].astype('f')/S


def polygon(text):
    canvas = Image.new('1', (W, H))
    ImageDraw.Draw(canvas).polygon([int(s)*S for s in text.split()], fill=1)
    return np.asarray(canvas)


def largest(mask):
    labels, count = nd.label(mask)
    sizes = np.bincount(labels.ravel())
    return labels == (sizes[1:].argmax()+1)


def soften(mask, radius):
    return nd.gaussian_filter(mask.astype('f'), radius*S)


def read_sitter(name, notes):
    source = notes.texture+'.webp' if notes.texture else 'lessons/unified/mentor-'+name+'.png'
    path = ROOT / 'assets/art' / source
    with Image.open(path) as page:
        aspect = page.height/page.width*320/384
        proof = np.asarray(page.convert('RGBA').resize((W,H)))
    if notes.texture:
        figure = (proof[:,:,3] > 152) & (proof[:,:,2] < 185)
    else:
        # The wash on the page and the fine contours of the veils have similar hue.
        # Trace the outside ink, retain enclosed pale fabric and exclude paper.
        ink = (proof[:,:,0] < 211) | (proof[:,:,1] < 177) | (proof[:,:,2] < 138)
        # Keep open curls outside the face free of the light paper.
        if name=='jin':
            ink &= ~((X>195)&(Y>85)&(Y<130)&(proof[:,:,0]>202))
        figure = nd.binary_fill_holes(nd.binary_closing(ink, iterations=5))
        if name == 'zhou':
            figure |= polygon('72 295 235 301 235 371 70 371')
        if name == 'beatrice':
            figure |= polygon('50 158 81 59 94 88 103 156')
        if name == 'jin':
            figure &= ~polygon('194 54 193 74 196 94 192 112 185 123 187 129 227 132 227 54')
            figure &= ~polygon('103 112 130 125 127 136 119 140 102 137')
        if name == 'zhou':
            figure &= ~polygon('192 56 194 75 196 88 192 112 224 110 224 57')
    figure = largest(soften(figure, .88) > .48)
    head = figure & polygon(notes.jaw+' 320 0 0 0')
    left = figure & polygon(notes.grip_l)
    right = figure & polygon(notes.grip_r) & ~left
    head = largest(head & ~left & ~right)
    body = figure & ~head & ~left & ~right
    # The neck extends behind the head. Build cloth underneath the grips so the
    # fronts can occlude one another as the wrists turn in depth.
    neck_x, neck_y = notes.neck
    neck = ((X-neck_x)/27)**2+((Y-neck_y)/39)**2 < 1
    chest = nd.binary_fill_holes(nd.binary_closing(body, iterations=6))
    chest |= (figure & (left | right) & (Y > neck_y+33) &
              (np.abs(X-156) < (Y-neck_y)*.68+32))
    # Slip the collar beneath the jawline with room for a full downward nod.
    seam = head & nd.binary_dilation(body,iterations=12*S) & (Y>neck_y-25)
    chest = largest((chest | neck | seam) & (Y < 383))
    chest = nd.binary_fill_holes(soften(chest,2) > .44)
    if notes.texture:
        chest &= figure | neck | seam
    if name == 'sahl':
        right |= polygon('130 251 170 251 177 278 145 278')
    if name == 'jin':
        chest &= ~polygon('63 142 94 142 109 156 84 162 62 197')
    if name == 'zayton':
        chest |= polygon('89 121 134 144 127 181 73 165 62 143')
    if name == 'tauris':
        right |= polygon('160 247 187 244 214 258 213 274 186 270 167 259')
    layers = {
        'Mantle': (chest, body),
        'Head': (head, head),
        'GripL': (largest(left), left),
        'GripR': (largest(right), right),
    }
    yy,xx = np.where(figure)
    scale = min(1.82/np.ptp(xx), 2.03/(np.ptp(yy)*aspect))*S
    center = (xx.min()+xx.max())/(2*S), (yy.min()+yy.max())/(2*S)
    def world(x,y,depth):
        return ((x-center[0])*scale,-depth*scale,1+(center[1]-y)*scale*aspect)
    pigment = proof[:,:,:3].mean(axis=-1).astype('f')
    folds = (soften(pigment,1.8) - soften(pigment,6))/27
    return path, world, layers, folds


def bump(x,y,cx,cy,rx,ry):
    return np.exp(-((x-cx)/rx)**2-((y-cy)/ry)**2)


def sculpt(notes, layer, x, y, distance, folds):
    """Cross-sections through the skull, ribcage, arm and grasped object.
    The near and far surfaces meet at the silhouette. Depth increases toward us.
    """
    t = np.sqrt(np.clip(distance/6,0,1))
    if layer == 'Head':
        nx, ny = notes.nose
        ex, ey = np.mean(notes.eyes, axis=0)
        cx = ex - (25 if notes.texture else (nx-ex)*1.1)
        radius = 54 if notes.texture else 48
        dome = np.sqrt(np.clip(1-((x-cx)/radius)**2-((y-ey+10)/65)**2,0,1))
        jaw = bump(x,y,ex,ny+11,34,26)
        # A profile shows the nearer cheek and a foreshortened bridge.
        relief = 9*jaw + (6 if notes.texture else 18)*bump(x,y,nx,ny,8,7)
        relief += 8*bump(x,y,(nx+ex)/2,(ey+ny)/2,6,12)
        relief += 4*bump(x,y,nx-3,ny+13,12,5)
        for px,py in notes.eyes:
            relief += (5*bump(x,y,px,py-7,13,6) - 5*bump(x,y,px,py,12,6)
                       + 3*bump(x,y,px,py,7,3) + 7*bump(x,y,px-4,py+12,14,10))
        front = 29 + t*(7 + 32*dome + relief + 1.1*folds)
        back = 29 - t*(8+57*dome)
    elif layer == 'Mantle':
        cx, cy = notes.neck
        chest = np.sqrt(np.clip(1-((x-157)/143)**2-((y-280)/196)**2,0,1))
        neck = np.sqrt(np.clip(1-((x-cx)/31)**2,0,1))
        roll = np.clip((y-cy-17)/53,0,1)
        bulk = neck*(1-roll)*24+roll*(19+34*chest)
        # Raised seams and carved folds catch a little of the side light.
        sleeves = 0
        for ex,ey,wx,wy in (notes.left, notes.right):
            sleeves += 15*bump(x,y,ex,ey,45,53)+13*bump(x,y,wx,wy,35,41)
        front = t*(bulk + sleeves + 2.2*folds)
        back = -t*(bulk+7)
    else:
        _,_,wx,wy = notes.left if layer=='GripL' else notes.right
        palm = bump(x,y,wx,wy-15,38,40)
        mid = 68+7*palm+(4 if layer=='GripL' else 0)
        bulk = 5+12*np.sqrt(np.clip(distance/20,0,1))
        front = mid + t*(bulk+9*palm+1.4*folds)
        back = mid - t*(bulk+7*palm)
    return front,back


def skin(notes, layer, x, y, near):
    if layer == 'Head':
        # Separate the lids and the brows from the bridge of the nose.
        w = {}
        for side,(px,py) in zip('LR',notes.eyes):
            lid = near*bump(x,y,px,py,8.7,4.4)
            w['Eyes'] = w.get('Eyes',0)+np.minimum(1,lid*1.48)
            w['Brow'+side] = near*bump(x,y,px,py-8,10,4)
        w['Head'] = np.maximum(0,1-sum(w.values()))
        return w
    if layer != 'Mantle':
        return {'Hand'+layer[-1]:np.ones_like(x)}
    w = {}
    for side,(ex,ey,wx,wy) in zip('LR',(notes.left,notes.right)):
        # Soft falloff from the shoulder to the bent elbow and into the cuff.
        w['Arm'+side] = .86*bump(x,y,ex,ey-40,50,68)
        w['Sleeve'+side] = .75*bump(x,y,(ex+wx)/2,(ey+wy)/2,48,32)
        w['Hand'+side] = .74*bump(x,y,wx,wy,30,26)
    w['Chest'] = np.maximum(.05,1-sum(w.values()))
    return w


def trim_boundary(triangles):
    """Keep a single fan at each rim point before joining the front and back.

    Clipping a Delaunay mesh against a narrow ink line may leave triangles
    connected only at a vertex. An extrusion there would weld two side walls
    to the same edge. Trim the smaller fan and recheck its neighbours.
    """
    while True:
        edges = np.vstack([triangles[:, [i, (i+1)%3]] for i in range(3)])
        pairs, count = np.unique(np.sort(edges, axis=1), axis=0, return_counts=True)
        rim_degree = np.bincount(pairs[count == 1].ravel())
        pinches = np.flatnonzero(rim_degree > 2)
        if not len(pinches):
            return triangles
        drop = set()
        for point in pinches:
            incident = np.flatnonzero((triangles == point).any(axis=1))
            fans = []
            for index in incident:
                neighbours = set(triangles[index]) - {point}
                group = {index}
                for other, faces in fans[:]:
                    if neighbours & other:
                        fans.remove((other, faces))
                        neighbours.update(other)
                        group.update(faces)
                fans.append((neighbours, group))
            largest_fan = max(fans, key=lambda fan: len(fan[1]))[1]
            drop.update(set(incident) - largest_fan)
        if not drop:
            raise ValueError('Unresolved boundary in portrait')
        triangles = np.delete(triangles, sorted(drop), axis=0)


def close_shell(front, offset):
    """Add the matching reverse surface and one quad per exposed edge."""
    boundary = set()
    for face in front:
        for a,b in zip(face, face[1:]+face[:1]):
            if (b,a) in boundary:
                boundary.remove((b,a))
            else:
                boundary.add((a,b))
    back = [[i+offset for i in reversed(face)] for face in front]
    return front + back + [[b,a,a+offset,b+offset] for a,b in sorted(boundary)]


def contours(mask, head, notes):
    """Dense topology at eyelids and contours, coarser topology in the robe."""
    dy,dx = np.indices(mask.shape)
    edge = mask & ~nd.binary_erosion(mask)
    stride = 4 if head else 8
    take = mask & (dy%stride==0) & (dx%stride==0)
    take |= edge & ((dx%3==0)|(dy%3==0))
    if head:
        for px,py in notes.eyes:
            take |= mask & (abs(dx/S-px)<15) & (abs(dy/S-py)<13) & (dy%2==0) & (dx%2==0)
    y,x = np.where(take)
    tri = Delaunay(np.c_[x,y]).simplices
    keep = mask[np.rint(y[tri].mean(axis=1)).astype(int),np.rint(x[tri].mean(axis=1)).astype(int)]
    keep &= (np.ptp(x[tri],axis=1)<=stride*2) & (np.ptp(y[tri],axis=1)<=stride*2)
    indices, remap = np.unique(trim_boundary(tri[keep]).ravel(),return_inverse=True)
    return x[indices],y[indices],remap.reshape(-1,3)


def volume(layer, mask, paint, sitter, world, relief, paint_mat, rig):
    mask = soften(mask,1)>.48
    xx,yy,tri = contours(mask,layer=='Head',sitter)
    depth = soften(nd.distance_transform_edt(mask)/S,2.6)[yy,xx]
    x,y = xx/S,yy/S
    front,back = sculpt(sitter,layer,x,y,depth,relief[yy,xx])
    n = len(x)
    # Keep UVs strictly on the pigment. Hidden surfaces borrow the adjoining
    # collar or cuff, never a second instance of a lifted hand.
    clean = nd.binary_erosion(paint,iterations=3)
    iy,ix = nd.distance_transform_edt(~clean,return_distances=False,return_indices=True)
    uv = np.c_[(ix[yy,xx]+.5)/W,1-(iy[yy,xx]+.5)/H]
    # No second face on the reverse. Sample hair and headdress from the temple.
    if layer=='Head':
        cx,cy = sitter.neck
        ux = int((cx-25)*S)
        uy = int((cy-70)*S)
        uv_b = np.c_[np.full(n,ix[uy,ux]/W)+.00032*(x-cx),
                      np.full(n,1-iy[uy,ux]/H)-.0004*(y-cy)]
    else:
        uv_b = uv
    vertices = np.array(world(np.tile(x,2),np.tile(y,2),np.r_[front,back])).T
    faces = close_shell(tri[:,::-1].tolist(), n)
    mesh = bpy.data.meshes.new(layer)
    mesh.from_pydata(vertices.tolist(),[],faces)
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    uv_map = mesh.uv_layers.new(name='Pigment')
    indices = np.empty(len(mesh.loops),np.int32)
    mesh.loops.foreach_get('vertex_index',indices)
    uv_map.data.foreach_set('uv',np.vstack((uv,uv_b))[indices].astype('f').ravel())
    mesh.materials.append(paint_mat)
    obj = bpy.data.objects.new(layer,mesh)
    bpy.context.scene.collection.objects.link(obj)
    weights = skin(sitter,layer,np.tile(x,2),np.tile(y,2),np.r_[np.ones(n),np.zeros(n)])
    by_name = {}
    for k,v in weights.items():
        if not np.any(v>.01): continue
        by_name[k] = v
    # Keep Blender and the four-influence glTF runtime in agreement.
    if len(by_name)>4:
        threshold = np.partition(np.stack(list(by_name.values())), -4, axis=0)[-4]
        for key,v in by_name.items():
            by_name[key] = np.where(v >= threshold,v,0)
    total = sum(by_name.values())
    for k,v in by_name.items():
        group = obj.vertex_groups.new(name=k)
        levels = np.rint(v/total*100).astype(int)
        for level in np.unique(levels):
            if level: group.add(np.where(levels==level)[0].tolist(),level/100,'REPLACE')
    obj.parent = rig
    obj.modifiers.new('Pose','ARMATURE').object = rig


def armature(sitter, world):
    data = bpy.data.armatures.new('Portrait')
    obj = bpy.data.objects.new('Player', data)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    def joint(label, xyz, parent=None):
        bone = data.edit_bones.new(label)
        bone.head = world(*xyz)
        bone.tail = Vector(bone.head)+Vector((0,0,.10))
        if parent: bone.parent = data.edit_bones[parent]
    joint('Root',(160,375,0))
    joint('Chest',(160,334,0),'Root')
    joint('Head',(*sitter.neck,14),'Chest')
    joint('Eyes',(*np.mean(sitter.eyes,axis=0),61),'Head')
    for i,(side,(ex,ey,wx,wy)) in enumerate(zip('LR',(sitter.left,sitter.right))):
        px,py = sitter.eyes[min(i,len(sitter.eyes)-1)]
        joint('Brow'+side,(px,py-8,63),'Head')
        joint('Arm'+side,(ex*.77+160*.23,sitter.neck[1]+55,8),'Chest')
        joint('Sleeve'+side,(ex,ey,41),'Arm'+side)
        joint('Hand'+side,(wx,wy,78),'Sleeve'+side)
    bpy.ops.object.mode_set(mode='OBJECT')
    return obj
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


def animate(name, sitter, rig, scene):
    clips = animations.copy()
    if not sitter.texture:
        clips['Explain'] = [(1,*rest),(7,9,-15,5,0,3,0),(16,3,-19,29,10,6,0),
                            (29,5,-17,27,11,4,0),(35,9,-12,11,4,0,1),(46,*rest)]
        clips['Encourage'] = [(1,*rest),(6,4,-3,6,2,2,0),(12,14,1,8,2,5,1),
                              (20,2,6,10,2,5,0),(28,8,3,6,0,0,0),(39,*rest)]
    rig.animation_data_create()
    for action,keys in clips.items():
        clip = bpy.data.actions.new(action)
        clip.use_fake_user = True
        rig.animation_data.action = clip
        for frame,tilt,look,lift,reach,brow,blink in keys:
            nod = (tilt-4)*(.67 if name in ('lin','zhou','jin') else .84)
            turn = (look+9)*(.52 if sitter.texture else .67)
            # The head leads. The shoulder rolls forward before the hand lifts.
            angles = {'Chest': (nod*.17,turn*.15,0), 'Head':(nod,turn,brow*.36)}
            for side,sign,amount in zip('LR',(-1,1),sitter.gesture):
                bend = lift*amount
                # Let the forearm roll under a heavy object, with a counterturn
                # at the wrist so the prop stays in contact with its other support.
                roll = 0.
                if action == 'Offer' and side=='L' and sitter.texture:
                    roll = lift*.32
                angles['Arm'+side] = (-bend*.045,sign*reach*.06*amount,sign*bend*.036)
                angles['Sleeve'+side] = (-bend*.42,-sign*reach*.19*amount+roll,-sign*bend*.095)
                angles['Hand'+side] = (bend*.18,sign*reach*.15*amount-roll,sign*bend*.12)
                angles['Brow'+side] = (0,0,sign*brow*.33)
            for bone in rig.pose.bones:
                bone.rotation_mode = 'XYZ'
                bone.rotation_euler = tuple(map(radians, angles.get(bone.name,(0,0,0))))
                bone.keyframe_insert('rotation_euler',frame=frame)
                if bone.name=='Eyes':
                    bone.scale.y = 1-blink*(.75 if len(sitter.eyes)==1 else .44)
                    bone.keyframe_insert('scale',frame=frame)
                if bone.name.startswith('Brow'):
                    bone.location.y = brow*.00155
                    bone.keyframe_insert('location',frame=frame)
    rig.animation_data.action = bpy.data.actions['Watch']
    scene.frame_end = 121
    scene.frame_set(1)


def pigment(source):
    mat = bpy.data.materials.new('Manuscript')
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    paper = nodes.new('ShaderNodeTexImage')
    paper.image = bpy.data.images.load(str(source))
    paper.image.pack()
    paper.location = (-610,290)
    paint = nodes.get('Principled BSDF')
    paint.inputs['Roughness'].default_value = 1
    mat.node_tree.links.new(paper.outputs['Color'],paint.inputs['Base Color'])
    mat.use_backface_culling = True
    return mat


def trade_prop(name, world, rig):
    """A folded textile sample on the broker's roll and a graduating pearl strand."""
    if name not in ('tauris','ormus'):
        return
    vertices, faces, uvs = [], [], []
    if name == 'tauris':
        label, hand = 'Brocade', 'HandR'
        mat = pigment(ROOT/'assets/minigames/1942.1078.jpg')
        for j in range(19):
            v = j/18
            for i in range(25):
                u = i/24
                x = 214 + 76*u - (28+3*u)*v
                y = 165 + 15*u + (75+8*u)*v
                d = 97 + 2*cos(u*tau*3) + 4*sin(v*tau*.5)
                vertices.append(world(x,y,d))
                uvs.append((.09+.80*u,.92-.82*v))
                if i and j:
                    k = len(vertices)-1
                    faces.append((k-26,k-1,k,k-25))
        faces = close_shell(faces, len(vertices))
        vertices += [(x,y+.004,z) for x,y,z in vertices]
        uvs *= 2
    else:
        label, hand = 'Pearls', 'HandL'
        mat = bpy.data.materials.new('Nacre')
        mat.diffuse_color = (.91,.78,.59,1)
        for i in range(13):
            a = (i-6)*.21
            radius = 3.9-.21*abs(i-6)
            cx,cy,cd = 188+34*sin(a),224+30*cos(a),76+25*cos(a)
            start = len(vertices)
            for j in range(9):
                lat = (j/8-.5)*3.12
                for k in range(12):
                    lon = k/12*tau
                    vertices.append(world(cx+radius*cos(lat)*cos(lon),cy-radius*sin(lat)*.84,
                                          cd+radius*cos(lat)*sin(lon)))
                    if j:
                        p,q = start+j*12+k,start+j*12+(k+1)%12
                        faces.append((p-12,p,q,q-12))
            faces.extend([tuple(range(start,start+12)),tuple(reversed(range(start+96,start+108)))])
    mesh = bpy.data.meshes.new(label)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    if uvs:
        uv = mesh.uv_layers.new(name='Weave')
        for loop in mesh.loops:
            uv.data[loop.index].uv = uvs[loop.vertex_index]
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(label,mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = rig
    obj.vertex_groups.new(name=hand).add(list(range(len(vertices))),1,'REPLACE')
    obj.modifiers.new('Held','ARMATURE').object = rig


def studio(scene):
    # Store a working camera with the editable file. Godot supplies its own.
    scene.view_settings.view_transform = 'Standard'
    scene.world = bpy.data.worlds.new('Vellum')
    scene.world.color = (.76,.72,.69)
    camera = bpy.data.cameras.new('Plate')
    camera.type = 'ORTHO'
    camera.ortho_scale = 2.15
    scene.camera = bpy.data.objects.new('Plate',camera)
    scene.collection.objects.link(scene.camera)
    scene.camera.location = (0,-5,1)
    scene.camera.rotation_euler.x = radians(90)
    scene.render.resolution_x = 864
    scene.render.resolution_y = 984
    scene.render.film_transparent = True
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.region_3d.view_perspective = 'CAMERA'
            space.shading.color_type = 'TEXTURE'
            space.shading.light = 'FLAT'
            space.overlay.show_overlays = False


def build(name):
    print('Sculpting',name,flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.render.fps = 30
    sitter = cast[name]
    source,world,layers,relief = read_sitter(name,sitter)
    paint_mat = pigment(source)
    rig = armature(sitter, world)
    for part,masks in layers.items():
        volume(part, *masks, sitter, world, relief, paint_mat, rig)
    trade_prop(name, world, rig)
    animate(name, sitter, rig, scene)
    studio(scene)
    saved = bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES/f'{name}.blend'), compress=True)
    # Keep the packed original in Blender, reference the game's existing pigment
    # in Godot to avoid duplicating all thirteen images in the export.
    exported = bpy.ops.export_scene.gltf(filepath=str(OUTPUT/f'{name}.glb'),export_format='GLB',
        export_materials='NONE',export_texcoords=True,export_tangents=False,
        export_animation_mode='ACTIONS',export_force_sampling=True,
        export_optimize_animation_size=True,export_frame_range=False)

    if 'FINISHED' not in saved or 'FINISHED' not in exported:
        raise RuntimeError('Incomplete build for '+name)

if __name__ == '__main__':
    requested = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(cast)
    if not requested or set(requested) - cast.keys():
        raise ValueError('Expected one or more known portrait IDs')
    SOURCES.mkdir(parents=True, exist_ok=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for key in requested:
        build(key)

# Blender 4.2's standalone macOS wheel can call bpy_class_free after Python
# finalizes the GIL. Only exit the dedicated build process after both writes.
if (__name__ == '__main__' and sys.platform == 'darwin' and not bpy.app.binary_path and
        Path(sys.argv[0]).resolve() == Path(__file__).resolve()):
    import os
    sys.stdout.flush()
    sys.stderr.flush()
    os._exit(0)
