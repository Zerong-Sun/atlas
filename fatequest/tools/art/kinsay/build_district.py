"""Turn the game capture into an editable Blender 4.2 scene with a Cycles rig.
Usage after capture_district.gd: blender -b -P tools/art/kinsay/build_district.py
Add -- render to write a still. No third-party Python dependencies beyond Blender.
"""
import json
import math
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Vector

DEST = Path(__file__).resolve().parents[3] / 'build/kinsay'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "Kinsay | 暮春 · 行在"
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 5
scene.cycles.diffuse_bounces = 2
scene.cycles.sample_clamp_indirect = 3
scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = "//Canal.png"
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.view_settings.exposure = .18
bpy.context.preferences.filepaths.save_version = 0

def collection(name):
    if name not in bpy.data.collections:
        scene.collection.children.link(bpy.data.collections.new(name))
    return bpy.data.collections[name]

def put(group, name, data):
    obj = bpy.data.objects.new(name, data)
    collection(group).objects.link(obj)
    return obj

def surface(name, rough, glow=0, waves=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = rough
    dye = nt.nodes.new('ShaderNodeVertexColor')
    dye.layer_name = "Pigment"
    dye.location = (-540, 360)
    nt.links.new(dye.outputs[0], bsdf.inputs['Base Color'])
    if glow:
        nt.links.new(dye.outputs[0], bsdf.inputs['Emission Color'])
        bsdf.inputs['Emission Strength'].default_value = glow
    if waves or name == 'Plaster, paving and timber':
        pos = nt.nodes.new('ShaderNodeNewGeometry')
        pos.location = (-1120, -10)
        scale = nt.nodes.new('ShaderNodeVectorMath')
        scale.operation = 'MULTIPLY'
        scale.inputs[1].default_value = (1.,4.5,1.) if waves else (1.,1.,1.)
        scale.location = (-920, -10)
        noise = nt.nodes.new('ShaderNodeTexNoise')
        noise.location = (-700, -10)
        noise.inputs['Scale'].default_value = 2.6 if waves else 9.
        noise.inputs['Detail'].default_value = 3.
        bump = nt.nodes.new('ShaderNodeBump')
        bump.location = (-430, -10)
        bump.inputs['Distance'].default_value = .066 if waves else .025
        bump.inputs['Strength'].default_value = .35 if waves else .22
        nt.links.new(pos.outputs['Position'], scale.inputs[0])
        nt.links.new(scale.outputs[0], noise.inputs[0])
        nt.links.new(noise.outputs['Fac'], bump.inputs['Height'])
        nt.links.new(bump.outputs[0], bsdf.inputs['Normal'])
    if waves:
        bsdf.inputs['Metallic'].default_value = .37
        bsdf.inputs['Coat Weight'].default_value = .48
        bsdf.inputs['Coat Roughness'].default_value = .1
    return mat

clay = surface('Plaster, paving and timber', .8)
porcelain = surface('Dyed cloth and painted wood', .68)
paper = surface('Cinnabar silk lanterns', .52, 1.62)
float_light = surface('Lake votives', .56, 4.)
lake = surface('Jade canal', .145, waves=True)
hills = surface('Mountain haze', .95, .7)

# Triplanar material coordinates in scene metres keep the grain stable on
# separately batched wall panels, eaves, stair stones and posts.
def scanned(key, period, strength, gain):
    mat = surface(key,.78)
    nt = mat.node_tree
    dye = next(n for n in nt.nodes if n.type == 'VERTEX_COLOR')
    dye.location=(-680,520)
    shader = nt.nodes.get("Principled BSDF")
    root = Path(__file__).resolve().parents[3]/'assets/kinsay/scans'
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    geo.location=(-1500,0)
    size = nt.nodes.new("ShaderNodeVectorMath")
    size.operation='SCALE'
    size.inputs['Scale'].default_value=1/period
    size.location=(-1290,0)
    nt.links.new(geo.outputs["Position"],size.inputs[0])
    maps=[]
    for i,suffix in enumerate(['diff','nor_gl']):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(next(root.glob(key+'_'+suffix+'_*.jpg'))))
        if i:
            tex.image.colorspace_settings.name='Non-Color'
        tex.image.pack()
        tex.projection='BOX'
        tex.projection_blend=.15
        tex.location=(-1050,320-i*380)
        nt.links.new(size.outputs[0],tex.inputs[0])
        maps.append(tex)
    tone = nt.nodes.new("ShaderNodeVectorMath")
    tone.operation='SCALE'
    tone.inputs['Scale'].default_value=gain
    tone.location=(-710,240)
    nt.links.new(maps[0].outputs[0],tone.inputs[0])
    mix = nt.nodes.new("ShaderNodeMixRGB")
    mix.blend_type='MULTIPLY'
    mix.inputs[0].default_value=strength
    mix.location=(-380,320)
    nt.links.new(dye.outputs[0],mix.inputs[1])
    nt.links.new(tone.outputs[0],mix.inputs[2])
    nt.links.new(mix.outputs[0],shader.inputs['Base Color'])
    # Convert tangent perturbations to the two axes of each projected face.
    delta = nt.nodes.new('ShaderNodeVectorMath')
    delta.operation='SUBTRACT'
    delta.inputs[1].default_value=(.5,.5,1)
    delta.location=(-655,-150)
    nt.links.new(maps[1].outputs[0],delta.inputs[0])
    tangent = nt.nodes.new('ShaderNodeVectorRotate')
    tangent.rotation_type='EULER_XYZ'
    tangent.location=(-430,-145)
    nt.links.new(delta.outputs[0],tangent.inputs[0])
    # Rotate XY onto YZ for vertical faces using their world normals.
    cross = nt.nodes.new('ShaderNodeVectorMath')
    cross.operation='CROSS_PRODUCT'
    cross.inputs[0].default_value=(0,0,1.57)
    cross.location=(-660,-390)
    nt.links.new(geo.outputs['Normal'],cross.inputs[1])
    nt.links.new(cross.outputs[0],tangent.inputs['Rotation'])
    add = nt.nodes.new('ShaderNodeVectorMath')
    add.operation='ADD'
    add.location=(-208,-165)
    nt.links.new(geo.outputs['Normal'],add.inputs[0])
    nt.links.new(tangent.outputs[0],add.inputs[1])
    nt.links.new(add.outputs[0],shader.inputs['Normal'])
    return mat

scans = {
    'paving':scanned('monastery_stone_floor',3.2,1.,.87),
    'masonry':scanned('japanese_stone_wall',2.6,.95,.88),
    'plaster':scanned('white_plaster_rough_01',2.45,.85,1.64),
    'tile':scanned('grey_roof_tiles',3.7,.91,1.99),
    'beam':scanned('rough_wood',1.1,.83,2.1),
    'cloth':scanned('rough_linen',.42,.84,1.47),
}

def mesh_group(f, header):
    group, name, n, ni, nc, nt, linear = json.loads(header)
    def read(count, dtype='<f4'):
        return np.frombuffer(f.read(count * 4), dtype=dtype)
    points = read(3*n).reshape(-1, 3)
    indices = read(ni, '<i4') if ni else np.arange(n,dtype=np.int32)
    rgba = read(4*nc).reshape(-1,4)[:,:3] if nc else np.ones((n,3),dtype=np.float32)
    poses = read(nt).reshape(-1,5,3)
    # Godot is Y-up with clockwise triangles. Blender is Z-up, counterclockwise.
    xyz = (points @ poses[:,:3] + poses[:,3:4]).reshape(-1,3)[:,[0,2,1]]
    xyz[:,1] *= -1
    tri = (indices.reshape(1,-1,3)[:,:,::-1] + np.arange(len(poses),dtype=np.int32)[:,None,None]*n).reshape(-1,3)
    colors = (poses[:,4:5] * rgba).reshape(-1,3)
    if not linear:
        colors = np.maximum(colors, 0.) ** 2.2
    mat = porcelain if linear else clay
    if name in scans:
        mat=scans[name]
    elif name=='Eaves':
        mat=scans['masonry' if group=='Crossings' else 'tile']
    elif name in ('block','post','Hull','Woven') or name.endswith('Wood'):
        mat=scans['beam']
    elif group=='Cast' and not name.endswith('_Head'):
        mat=scans['cloth']
    if group == 'BeyondTheWalls':
        mat = hills
        colors = colors*.49 + np.array([.116,.14,.16], dtype=np.float32)
    if name == 'Water':
        group = 'Canal'
        colors[:] = [.033,.165,.177]
        mat = lake
    if name in ('Silk','lit'):
        mat = paper if name == 'Silk' else float_light
    mesh = bpy.data.meshes.new(name)
    obj = put(group, name, mesh)
    center = (xyz.min(axis=0)+xyz.max(axis=0))*.5
    obj.location = center
    mesh.vertices.add(len(xyz))
    mesh.vertices.foreach_set('co', np.ascontiguousarray(xyz-center).ravel())
    mesh.loops.add(tri.size)
    mesh.loops.foreach_set('vertex_index', np.ascontiguousarray(tri).ravel())
    mesh.polygons.add(len(tri))
    mesh.polygons.foreach_set('loop_start', np.arange(0,tri.size,3,dtype=np.int32))
    mesh.update(calc_edges=True)
    if group=='Cast':
        mesh.polygons.foreach_set('use_smooth',np.ones(len(tri),dtype=np.bool_))
    attr = mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    rgb = np.ones((len(colors),4), dtype=np.float32)
    rgb[:,:3] = colors
    attr.data.foreach_set('color', rgb.ravel())
    mesh.materials.append(mat)
    if group == 'BeyondTheWalls':
        obj.visible_shadow = False

with open(DEST/'District.meshdata', 'rb') as capture:
    while header := capture.readline():
        mesh_group(capture, header)

# Convert the four signboards to geometry, so no font file needs to travel
# with the scene. The game draws its own labels in the player's system font.
font_path = next((p for p in (Path('/System/Library/Fonts/Supplemental/Songti.ttc'),
    Path('/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc'),
    Path('C:/Windows/Fonts/simsun.ttc')) if p.exists()), None)
if font_path:
    font = bpy.data.fonts.load(str(font_path))
    gold = bpy.data.materials.new("Gilded characters")
    gold.diffuse_color = (1.,.68,.24,1.)
    for caption,x,y,z,height,flip in [('行 在',1,11.76,3.85,.55,False),
            ('胡 椒',7,9.53,2.41,.42,False),('茶',14,8.53,2.41,.42,False),
            ('方 記',-11,-10.53,2.41,.42,True)]:
        letters = bpy.data.curves.new(caption,'FONT')
        letters.body, letters.font, letters.size = caption, font, height
        letters.align_x, letters.align_y = 'CENTER','CENTER'
        letters.extrude = .009
        obj = put('Shop signs',caption,letters)
        obj.location = (x,y,z)
        obj.rotation_euler = (math.pi/2,0,math.pi if flip else 0)
        bpy.context.view_layer.update()
        obj.data.materials.append(gold)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.convert(target='MESH')
        obj.select_set(False)
    bpy.data.fonts.remove(font)

def camera(name, point, target, lens):
    obj = put("Cameras", name, bpy.data.cameras.new(name))
    obj.location = point
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    obj.data.lens = lens
    obj.data.clip_end = 350
    return obj

scene.camera = camera('01 | 南埠望北市', (19.1,-1.9,5.68), (1.3,1.25,1.7), 24)
camera('02 | 西桥与湖亭', (-10,2.5,4.7), (-24,-6,1.6), 35)
camera('03 | 两岸全景', (38,-49,41), (0,0,1.6), 43)
camera('04 | 行路人', (9.5,-13.2,2.4), (3,-5.7,1.35), 36)
scene.world = bpy.data.worlds.new("Spring over West Lake")
scene.world.use_nodes = True
world = scene.world.node_tree
sky = world.nodes.new("ShaderNodeTexSky")
sky.location = (-490,120)
sky.sky_type = 'NISHITA'
sky.sun_elevation = math.radians(13)
sky.sun_rotation = math.radians(117)
sky.sun_disc = False
sky.air_density = 1.3
sky.dust_density = 2.7
bg = world.nodes.get("Background")
bg.inputs['Strength'].default_value = .255
world.links.new(sky.outputs[0], bg.inputs[0])
key = put("Lighting","Golden hour",bpy.data.lights.new('Afternoon','SUN'))
key.data.color = (1.,.674,.414)
key.data.energy = 4.6
key.data.angle = .095
key.location = (-14,-7,11)
key.rotation_euler = (-key.location).to_track_quat('-Z','Y').to_euler()
for x,y in [(1,-6),(1,6),(7,10),(-11,-11),(-23,8),(-23,-11)]:
    lamp = put("Lighting","Lantern pool",bpy.data.lights.new('Lamplight','POINT'))
    lamp.location = (x,y,2.7)
    lamp.data.color = (1,.268,.049)
    lamp.data.energy = 69
    lamp.data.shadow_soft_size = .83

for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        space = area.spaces.active
        space.region_3d.view_perspective = 'CAMERA'
        space.region_3d.view_camera_zoom = 9
        space.shading.color_type = 'VERTEX'
        space.overlay.show_overlays = False
        space.clip_end = 350
bpy.ops.wm.save_as_mainfile(filepath=str(DEST/'Kinsay-District.blend'),compress=True)
if 'render' in sys.argv:
    scene.render.filepath = str(DEST/"Canal.png")
    bpy.ops.render.render(write_still=True)
