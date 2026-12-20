"""CC0 source meshes in metres. Imported by port.py after the prop kit."""
import bmesh
from mathutils import Matrix
library=Path(__file__).parent/'source/cc0'
figures={}
for role,file,h in [('woman','chinese-woman-in-hanfu',1.66),('man','chinese-man-in-tang-suit',1.72),
                    ('guest','afghan-man-in-perahan-tunban',1.75),('monk','buddhist-monk-in-orange-robe',1.69)]:
    bpy.ops.import_scene.gltf(filepath=str(library/(file+'.glb')))
    obj=next(o for o in bpy.context.selected_objects if o.type=='MESH')
    obj.data.transform(obj.matrix_world)
    obj.parent=None
    obj.matrix_world=Matrix.Identity(4)
    z=min(v.co.z for v in obj.data.vertices)
    obj.data.transform(Matrix.Scale(h/(max(v.co.z for v in obj.data.vertices)-z),4) @ Matrix.Translation((0,0,-z)))
    obj.name=role
    if role=='man':
        # Keep the head and neck only. Discard modern closures, jacket and trousers.
        bm=bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z<1.463],context='VERTS')
        bm.to_mesh(obj.data)
        bm.free()
    for poly in obj.data.polygons:poly.use_smooth=True
    figures[role]=obj
    obj.hide_render=True
    obj.hide_viewport=True

def dye(o,tint):
    mat=o.data.materials[0].copy()
    o.material_slots[0].link='OBJECT'
    o.material_slots[0].material=mat
    n=mat.node_tree.nodes
    link=mat.node_tree.links.new
    bs=next(v for v in n if v.type=='BSDF_PRINCIPLED')
    base=bs.inputs['Base Color'].links[0].from_socket
    pos=n.new('ShaderNodeTexCoord')
    axes=n.new('ShaderNodeSeparateXYZ')
    link(pos.outputs['Generated'],axes.inputs[0])
    grad=n.new('ShaderNodeMapRange')
    grad.inputs[1].default_value=.805
    grad.inputs[2].default_value=.862
    grad.inputs[3].default_value=1
    grad.inputs[4].default_value=0
    link(axes.outputs['Z'],grad.inputs[0])
    mult=n.new('ShaderNodeMixRGB')
    mult.blend_type='MULTIPLY'
    link(grad.outputs[0],mult.inputs[0])
    skin=n.new('ShaderNodeMixRGB')
    skin.blend_type='MULTIPLY'
    skin.inputs[0].default_value=1
    skin.inputs[2].default_value=(.72,.58,.51,1)
    link(base,skin.inputs[1])
    link(skin.outputs[0],mult.inputs[1])
    mult.inputs[2].default_value=(*tint,1)
    link(mult.outputs[0],bs.inputs[0])
    bs.inputs['Specular IOR Level'].default_value=.24
    # Fine irregularities in woven sleeves and skin, while retaining the baked normal texture.
    noise=n.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value=370
    link(pos.outputs['Object'],noise.inputs[0])
    bump=n.new('ShaderNodeBump')
    bump.inputs['Distance'].default_value=.00065
    bump.inputs['Strength'].default_value=.36
    if bs.inputs['Normal'].is_linked:link(bs.inputs['Normal'].links[0].from_socket,bump.inputs['Normal'])
    link(noise.outputs[0],bump.inputs['Height'])
    link(bump.outputs[0],bs.inputs['Normal'])

def resident(key,x,y,z,a,k,name):
    global group
    prev=group
    group=name or key+' '+str(round(y,2))
    role={'potter':'woman','reader':'woman','player':'woman','sage':'monk','fang':'guest','ochre':'guest'}.get(key,'man')
    o=figures[role].copy()
    s.collection.objects.link(o)
    o.hide_render=False
    o.hide_viewport=False
    o.name=group
    o.location=x,y,z
    o.rotation_mode='XYZ'
    o.rotation_euler.z=a
    o.scale=(k,)*3
    if role=='woman':
        o.data=o.data.copy()
        # Fold back broad sleeves for work, bend the forearms toward the counter.
        for v in o.data.vertices:
            X,Y,Z=v.co
            w=min(1,max(0,(abs(X)-.125)/.32))*min(1,max(0,(Z-.45)/.18))
            v.co.x=X*(1-.48*w)
            v.co.y=Y-.275*w*w
            v.co.z=Z-.052*w*w+.14*w*max(0,1-Z)
        dye(o,{'potter':(.085,.216,.207),'reader':(.42,.115,.07),'player':(.14,.19,.34)}[key])
    elif role=='man':
        o.location.z+=.011*k
        dye(o,(.88,.78,.71))
        def P(X,Y,Z):return (x+k*(X*cos(a)-Y*sin(a)),y+k*(X*sin(a)+Y*cos(a)),z+k*Z)
        cloth={'letter':'445768','ming':'6f5442','indigo':'374b55','qiao':'886344'}.get(key,'584737')
        def mantle(f,g):
            t=f*tau
            h=.12+1.349*g
            r=.193+.102*(1-g)**2-.037*max(0,1-abs(h-.99)*7)-.103*max(0,(h-1.384)/.085)
            r+=.012*cos(t*15+g*2)*(.25+(1-g)**2)
            return P(r*cos(t),.79*r*sin(t),h+.01*sin(6*t)*(1-g))
        grid(cloth,80,36,mantle)
        for side in (-1,1):
            # Blend each sleeve along a bent centreline from shoulder to opposite cuff.
            def sleeve(f,g):
                t=f*tau
                X=.142+.095*sin(3.55*g)-.106*g**4
                Y=-.232*g
                Z=1.396-.342*sin(2.12*g)
                r=(.088+.03*g+.011*cos(8*t+g*3)+.005*sin(34*g+2*t))*min(1,.47+g*6)
                a=1.53*min(1,g**1.5*1.37)
                return P(side*(X+r*cos(t)*cos(a)),Y+r*sin(t),Z-r*cos(t)*sin(a)-.036*g)
            grid(cloth,48,42,sleeve)
            for j in range(48):pole('45332a',sleeve(j/48,.966),sleeve((j+1)/48,.966),.009,6)
            path=[P(side*.075,-.045,1.463),P(side*.062,-.123,1.399),P(0,-.156,1.32),P(-side*.088,-.146,1.22)]
            if side<0:path=path[:3]
            for p,q in zip(path,path[1:]):pole('45332a',p,q,.014,12)
            pole('302d29',P(side*.11,-.056,.008),P(side*.11,-.056,.137),.081,18)
        pole('b29676',P(0,0,1.426),P(0,0,1.527),.066,24)
        pole('342922',P(0,0,.941),P(0,0,1.015),.173,32)
        pole('252324',P(0,.014,1.627),P(0,.027,1.686),.105,32)
        pole('302d29',P(0,.027,1.686),P(0,.045,1.711),.086,32)
        for i in range(2):pole('242326',P(.065*i,.09,1.68),P(.105*i,.144,1.39),.018)
    group=prev
    return o
