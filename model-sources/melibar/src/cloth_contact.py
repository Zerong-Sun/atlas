"""Constrain only penetrations of the hanging cloth. Use the animated tunic as a one-sided contact surface."""
def cloth_contact(scarf,tunic):
 group=b.data.node_groups.new('Back of tunic | one-sided cloth contact','GeometryNodeTree')
 group.interface.new_socket(name='Geometry',in_out='INPUT',socket_type='NodeSocketGeometry')
 group.interface.new_socket(name='Geometry',in_out='OUTPUT',socket_type='NodeSocketGeometry')
 def make(kind,x,y):
  no=group.nodes.new(kind);no.location=(x,y);return no
 def wire(u,i,v,j):group.links.new(u.outputs[i],v.inputs[j])
 src=make('NodeGroupInput',-850,400);dst=make('NodeGroupOutput',930,320)
 pos=make('GeometryNodeInputPosition',-1160,0);split=make('ShaderNodeSeparateXYZ',-970,0);wire(pos,'Position',split,0)
 launch=make('ShaderNodeCombineXYZ',-790,-200);wire(split,'X',launch,'X');wire(split,'Z',launch,'Z')
 launch.inputs['Y'].default_value=.65
 target=make('GeometryNodeObjectInfo',-800,-450);target.transform_space='RELATIVE';target.inputs['Object'].default_value=tunic
 ray=make('GeometryNodeRaycast',-510,-260);ray.data_type='FLOAT'
 wire(target,'Geometry',ray,'Target Geometry');wire(launch,0,ray,'Source Position')
 ray.inputs['Ray Direction'].default_value=(0,-1,0);ray.inputs['Ray Length'].default_value=.91
 hit=make('ShaderNodeSeparateXYZ',-290,-230);wire(ray,'Hit Position',hit,0)
 buffered=make('ShaderNodeMath',-100,-195);buffered.operation='ADD'
 wire(hit,'Y',buffered,0);buffered.inputs[1].default_value=.012
 limit=make('ShaderNodeMath',90,-36);limit.operation='SMOOTH_MAX'
 wire(buffered,0,limit,0);wire(split,'Y',limit,1);limit.inputs[2].default_value=.017
 constrained=make('ShaderNodeCombineXYZ',300,146);wire(split,'X',constrained,'X');wire(limit,0,constrained,'Y');wire(split,'Z',constrained,'Z')
 adjust=make('GeometryNodeSetPosition',615,320);wire(src,0,adjust,'Geometry');wire(ray,'Is Hit',adjust,'Selection')
 wire(constrained,0,adjust,'Position');wire(adjust,'Geometry',dst,0)
 mod=scarf.modifiers.new('Tunic • post-solve contact','NODES');mod.node_group=group
cloth_contact(scarf,tunic)
