"""Rest geometry and a two-link arm solve for the manuscript portraits.

Coordinates in the pattern are on the same plate as sitters.py. All lengths,
joint constraints and rotations are solved in Blender space, before export.
"""
from math import cos, radians, sin, sqrt, tau

import bpy
from mathutils import Quaternion, Vector


# Signed arc of each wrist at full extension, in degrees.
WRIST_ARCS = {
    'zhou':  (0,0),
    'lin':  (-13,2),
    'jin':  (-12,6),
    'mira':  (10,-3),
    'sahl':  (-12,0),
    'nadir':  (-5,0),
    'beatrice':  (5,9),
    'bjorn':  (-15,0),
    'selma':  (-3,1),
    'venice':  (-6,12),
    'zayton':  (-5,4),
    'tauris':  (0,0),
    'ormus':  (-1,4),
}

# Hand displacements in the drawing at the peak of a demonstration.
# The joined pairs grasp the same stalks / scroll, so their offsets match.
GESTURES = {
    'zhou': ((-7,-32),(-7,-32)),
    'lin': ((5,-41),(-4,-10)),
    'jin': ((-6,-36),(5,-16)),
    'mira': ((7,-38),(-6,-10)),
    'sahl': ((-7,-32),(-2,-6)),
    'nadir': ((-4,-38),(1,-8)),
    'beatrice': ((6,-13),(-5,-28)),
    'bjorn': ((-9,-32),(-1,-5)),
    'selma': ((10,-41),(1,-13)),
    'venice': ((-5,-15),(-16,-32)),
    'zayton': ((13,-4),(-7,-31)),
    'tauris': ((-16,-24),(-16,-24)),
    'ormus': ((-9,-28),(2,-14)),
}


def landmarks(name, notes, world):
    """The elbow sits behind the wrist; place it independently of the sleeve hem."""
    out = {}
    for side, (ex,ey,wx,wy) in zip('LR',(notes.left,notes.right)):
        sx = ex*.69 + 160*.31
        sy = notes.neck[1]+66
        if name=='tauris' and side=='R':
            # The broker grips the top roller with his far hand.
            sx,sy,ex,ey = 207,176,243,253
        if name=='venice' and side=='R':
            sx,sy = 201,178
        if name=='lin' and side=='R':
            sx,sy = 206,248
        out[side] = tuple(Vector(world(*p)) for p in (
            (sx,sy,-7),(ex,ey,13),(wx,wy,62)))
    return out


def armature(notes, world, arms):
    data = bpy.data.armatures.new('Portrait')
    obj = bpy.data.objects.new('Player',data)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')

    def joint(label, start, end, parent=None):
        bone = data.edit_bones.new(label)
        bone.head, bone.tail = start, end
        if parent:
            bone.parent = data.edit_bones[parent]

    nx,ny = notes.neck
    root = Vector(world(160,338,0))
    neck = Vector(world(nx,ny+32,9))
    pivot = Vector(world(nx,ny,27))
    joint('Root',world(160,382,0),root)
    joint('Chest',root,neck,'Root')
    joint('Neck',neck,pivot,'Chest')
    joint('Skull',pivot,world(nx,ny-72,27),'Neck')
    for side,(shoulder,elbow,wrist) in arms.items():
        cuff = elbow.lerp(wrist,.78)
        joint('Arm'+side,shoulder,elbow,'Chest')
        joint('Sleeve'+side,elbow,cuff,'Arm'+side)
        joint('Cuff'+side,cuff,wrist,'Sleeve'+side)
        joint('Hand'+side,wrist,wrist+Vector((0,-.12,.07)),'Cuff'+side)
    bpy.ops.object.mode_set(mode='OBJECT')
    return obj


def bind(obj, rig, bone):
    """Bind each solid rigidly. The joint is hidden inside the next cuff."""
    obj.parent = rig
    obj.vertex_groups.new(name=bone).add(list(range(len(obj.data.vertices))),1,'REPLACE')
    obj.modifiers.new('Joint','ARMATURE').object = rig


def sleeve(side, joints, unit, mat, rig, lining):
    """Loft capped rings about the limb axis; shoulders nest inside the coat."""
    shoulder, elbow, wrist = joints
    cuff = elbow.lerp(wrist,.78)
    # A smooth bell at each joint masks the seam through the bend.
    sections = (
        ('Arm',shoulder,elbow,23,23),
        ('Sleeve',elbow,cuff,22,18),
        ('Cuff',cuff,wrist,18,14),
    )
    for label,start,end,base,tip in sections:
        axis = (end-start).normalized()
        u = axis.cross(Vector((0,-1,0))).normalized()
        v = axis.cross(u)
        rings = [(-.12,.32),(-.08,.69),(0,.95),(.16,1),(.36,.98),(.54,1.03),
                 (.72,1),(.87,1.06),(.97,1),(1.04,.76),(1.1,.33)]
        count = 20
        verts,faces = [],[]
        for j,(along,scale) in enumerate(rings):
            center = start.lerp(end,along)
            radius = (base+(tip-base)*along)*unit*scale
            for k in range(count):
                angle = tau*k/count
                crease = 1+.043*sin(5*angle+along)+.035*cos(8*angle-along*3)
                verts.append(center+(u*cos(angle)+v*sin(angle))*radius*crease)
                if j:
                    a,b = j*count+k,j*count+(k+1)%count
                    faces.append((a-count,b-count,b,a))
        faces += [tuple(reversed(range(count))),tuple(range(len(verts)-count,len(verts)))]
        mesh = bpy.data.meshes.new(label+'Form'+side)
        mesh.from_pydata(verts,[],faces)
        mesh.update()
        mesh.uv_layers.new(name='Fabric')
        lining.paint(mesh,False)
        for f in mesh.polygons:
            f.use_smooth = len(f.vertices)==4
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(mesh.name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        bind(obj,rig,label+side)


def solve(joints, target):
    """Preserve the length of both arm segments, including at maximum reach."""
    a,b,c = joints
    upper,lower = (b-a).length,(c-b).length
    aim = (target-a).normalized()
    dist = min(upper+lower-.0001,max(abs(upper-lower)+.0001,(target-a).length))
    projection = (upper**2-lower**2+dist**2)/(2*dist)
    perp = b-a  # Start from the rest elbow pole.
    perp = (perp-aim*perp.dot(aim)).normalized()
    elbow = a+aim*projection+perp*sqrt(max(0,upper**2-projection**2))
    arm = (b-a).rotation_difference(elbow-a)
    fore = (c-b).rotation_difference(a+aim*dist-elbow)
    return arm,fore


def rotation(roll=0,nod=0,turn=0):
    return (Quaternion((0,-1,0),radians(roll)) @ Quaternion((1,0,0),radians(nod))
            @ Quaternion((0,0,1),radians(turn)))


# Time, weight transfer, head inclination, nod, attention, arm extension, wrist.
# A short counter-movement precedes the accent. The hands settle after the head.
REST = (0,0,0,0,0,0)
CLIPS = {
    'Watch':[(1,*REST),(35,.34,1.1,1.4,-1,.045,.04),(76,-.35,-1,0,2,.015,0),(121,*REST)],
    'Offer':[(1,*REST),(5,-1,-3,2,2,-.06,-.1),(11,2.2,4,5,-3,.90,.72),
             (16,1.65,2,3,-2,.76,.94),(24,*REST)],
    'Think':[(1,*REST),(8,-1,-3,1,1,.12,.04),(18,-2.5,-8,5,2,.68,.85),
             (28,-2.2,-6,4,1,.73,.72),(40,*REST)],
    'Salute':[(1,*REST),(6,-.8,-3,-2,2,.24,.25),(14,2.4,6,7,-3,1,1),
              (22,1.3,3,2,-1,.91,.81),(33,*REST)],
    'Rue':[(1,*REST),(7,-2,-5,-1,4,.36,.47),(14,1,5,4,-4,.24,-.24),
           (21,-1.6,-4,6,3,.11,.15),(28,-.8,-2,4,0,0,0),(39,*REST)],
    'Explain':[(1,*REST),(7,-1,-3,1,2,-.04,-.09),(17,2.1,6,4,-3,1,.91),
               (29,1.9,3,2,-2,.92,1),(36,1,2,4,-1,.35,.4),(46,*REST)],
    'Encourage':[(1,*REST),(6,-1,-1,-1,1,.17,.2),(13,1.7,4,6,-3,.64,.55),
                 (20,.2,1,-1,0,.46,.32),(28,1.1,3,4,-2,.5,.52),(39,*REST)],
}


def animate(name, notes, rig, scene, arms, world):
    rig.animation_data_create()
    origin = Vector(world(0,0,0))
    # Convert parent-relative world rotations into each angled bone's own axes.
    basis = {b.name:b.matrix_local.to_quaternion() for b in rig.data.bones}
    for action, keys in CLIPS.items():
        if notes.texture and action in ('Explain','Encourage'):
            continue
        clip = bpy.data.actions.new(action)
        clip.use_fake_user = True
        rig.animation_data.action = clip
        for frame,lean,tilt,nod,turn,lift,arc in keys:
            if name in ('venice','zayton','lin','jin','beatrice'):
                lean *= .48
            if name in ('zayton','lin','tauris','jin','beatrice'):
                tilt *= .72
            # Almost all motion of the face is in the silhouette. Do not squash
            # painted eyes, or turn the unseen side of a single reference forward.
            pose = {'Root':Quaternion(), 'Chest':rotation(lean,nod*.16,turn*.2),
                    'Neck':rotation(tilt*.24,nod*.25), 'Skull':rotation(tilt*.76,nod*.75,turn*.65)}
            for side,delta,twist in zip('LR',GESTURES[name],WRIST_ARCS[name]):
                offset = Vector(world(delta[0]*lift,delta[1]*lift,6*lift))-origin
                joints = arms[side]
                arm,fore = solve(joints,joints[2]+offset)
                pose['Arm'+side] = arm
                pose['Sleeve'+side] = arm.inverted() @ fore
                pose['Cuff'+side] = Quaternion()
                pose['Hand'+side] = fore.inverted() @ rotation(arc*twist)
            for bone in rig.pose.bones:
                axes = basis[bone.name]
                bone.rotation_mode = 'QUATERNION'
                bone.rotation_quaternion = axes.inverted() @ pose[bone.name] @ axes
                bone.keyframe_insert('rotation_quaternion',frame=frame)
    rig.animation_data.action = bpy.data.actions['Watch']
    scene.frame_end = 121
    scene.frame_set(1)
