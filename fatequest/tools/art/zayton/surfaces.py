"""Box-projected CC0 albedo, roughness and relief, scaled in world metres."""
def surface(mat,m,name):
    stone=m in ['928475','81796e','968e80','746d65','a19887']
    cloth=m in ['445768','6f5442','374b55','886344','584737','536867','996142','b58a57','8d2720']
    timber=m in [wood,dark,red,'673d25','71482d','835336','614025']
    if not (stone or cloth or timber or m in [wall,tile,'485052']):return
    kind='rough_wood' if timber else ('quatrefoil_jacquard_fabric' if m=='8d2720' else 'rough_linen') if cloth else 'rock_04' if stone else 'rock_surface'
    n=mat.node_tree.nodes
    link=mat.node_tree.links.new
    bs=n.get('Principled BSDF')
    coord=n.new('ShaderNodeTexCoord')
    vec=n.new('ShaderNodeVectorMath')
    vec.operation='MULTIPLY'
    vec.inputs[1].default_value=(.68,.48,.47) if timber else (1.4,)*3 if cloth else (.55,)*3
    link(coord.outputs['Object'],vec.inputs[0])
    def tex(key):
        t=n.new('ShaderNodeTexImage')
        t.image=bpy.data.images.load(str(library/(kind+'_'+key+'_1k.jpg')),check_existing=True)
        if key!='diff':t.image.colorspace_settings.name='Non-Color'
        t.projection='BOX'
        t.projection_blend=.14
        link(vec.outputs[0],t.inputs[0])
        return t.outputs[0]
    hue=n.new('ShaderNodeHueSaturation')
    hue.inputs['Saturation'].default_value=.36
    link(tex('diff'),hue.inputs['Color'])
    mix=n.new('ShaderNodeMixRGB')
    mix.blend_type='MULTIPLY'
    mix.inputs[0].default_value=1
    link(hue.outputs[0],mix.inputs[1])
    gain=5.7 if timber else 2.8 if cloth else 2.75 if stone else 4.8
    mix.inputs[2].default_value=(*[gain*(int(m[i:i+2],16)/255)**1.65 for i in [0,2,4]],1)
    link(mix.outputs[0],bs.inputs[0])
    link(tex('rough'),bs.inputs['Roughness'])
    normal=n.new('ShaderNodeNormalMap')
    normal.space='OBJECT'
    normal.inputs[0].default_value=.62
    link(tex('nor_gl'),normal.inputs[1])
    bump=n.new('ShaderNodeBump')
    bump.inputs['Distance'].default_value=.004 if cloth else .022
    bump.inputs['Strength'].default_value=.48
    link(hue.outputs[0],bump.inputs['Height'])
    # Object normals only agree with the projection on horizontal paving.
    if stone:link(normal.outputs[0],bump.inputs['Normal'])
    link(bump.outputs[0],bs.inputs['Normal'])
