"""Wet lower walls, storm water and flexible coconut fronds."""
def rainline(m,z):
 p=m.node_tree.nodes.get('Principled BSDF')
 # Break up moisture wicking height with a small fractal along world surfaces.
 geo=node(m,'NewGeometry',-1500,-600);sep=node(m,'SeparateXYZ',-1280,-640)
 link(m,geo,'Position',sep,0)
 patch=node(m,'TexNoise',-1260,-930);patch.inputs['Scale'].default_value=2.45
 patch.inputs['Detail'].default_value=6;link(m,geo,'Position',patch,'Vector')
 plus=node(m,'Math',-950,-610);plus.operation='ADD'
 link(m,sep,'Z',plus,0);link(m,patch,0,plus,1)
 curve=node(m,'MapRange',-740,-580);curve.inputs[1].default_value=z+.45;curve.inputs[2].default_value=z+1.15
 curve.inputs[3].default_value=.79;curve.inputs[4].default_value=0
 link(m,plus,0,curve,0)
 multiply=node(m,'MixRGB',175,584);multiply.blend_type='MULTIPLY'
 multiply.inputs[2].default_value=(.31,.368,.157,1)
 link(m,curve,0,multiply,0)
 m.node_tree.links.new(p.inputs['Base Color'].links[0].from_socket,multiply.inputs[1])
 link(m,multiply,0,p,'Base Color')
 factor=node(m,'Math',-302,-494);factor.operation='MULTIPLY_ADD';factor.inputs[1].default_value=-.4;factor.inputs[2].default_value=1.
 link(m,curve,0,factor,0)
 wetmix=node(m,'Math',104,-459);wetmix.operation='MULTIPLY'
 m.node_tree.links.new(p.inputs['Roughness'].links[0].from_socket,wetmix.inputs[0])
 link(m,factor,0,wetmix,1);link(m,wetmix,0,p,'Roughness')
for glaze,base in [(chunam,.94),(stone,.04),(wood,.16),(lime,.45),(rock,.23)]:rainline(glaze,base)

# A shared mesh per crown type. Displacement increases from stem towards tips.
for index,(_trunk,frond,_tip) in enumerate(palms[5:]):
 proxy=obj('Frond rig',frond)
 proxy.shape_key_add(name='Rest')
 for mode in range(2):
  key=proxy.shape_key_add(name='Breathing wind' if mode==0 else 'Tip twist')
  key.slider_min=-1
  import numpy as np
  values=np.empty(len(key.data)*3,dtype=np.float32)
  key.data.foreach_get('co',values)
  x,y,z=values.reshape(-1,3).T
  radius=np.minimum(1,(x*x+y*y)/17)
  if mode==0:
   z-=.281*radius*np.cos(np.arctan2(y,x)+index);x+=.25*radius
  else:
   y+=.155*radius*np.sin(.5*x+z);z+=.108*radius*np.sin(1.4*x-.8*y)
  key.data.foreach_set('co',values)
  anim(key,'value',f'.68*sin(frame*{.079+.061*mode}+{index*1.2+mode})+.24*sin(frame*.19+{index})')
 b.data.objects.remove(proxy,do_unlink=True)
# Pooled water includes decaying, staggered annular waves also on the pond.
for ob in list(group.objects):
 if ob.name.startswith('Impact'):
  # The original flat rings remained visible after they had decayed.
  f=next(f for f in ob.animation_data.drivers if f.array_index==2)
  f.driver.expression=f.driver.expression.replace('.18*max','.43*max')
  ob.visible_shadow=False
  ob.visible_diffuse=False
# Rain on the open water is a fine travelling field superimposed on swell.
for material,frequency,height in [(sea,7.7,.024),(pond,16,.011),(wet,19,.0035)]:
 shader=material.node_tree.nodes.get('Principled BSDF')
 tex=node(material,'TexCoord',-1140,-460)
 rainnoise=node(material,'TexNoise',-880,-490)
 rainnoise.noise_dimensions='4D';rainnoise.inputs['Scale'].default_value=frequency
 rainnoise.inputs['Detail'].default_value=3
 anim(rainnoise.inputs['W'],'default_value','frame*.15')
 link(material,tex,'Object',rainnoise,'Vector')
 wave=node(material,'Bump',-168,-481);wave.inputs['Distance'].default_value=height;wave.inputs['Strength'].default_value=.4
 link(material,rainnoise,0,wave,'Height')
 material.node_tree.links.new(shader.inputs['Normal'].links[0].from_socket,wave.inputs['Normal'])
 link(material,wave,0,shader,'Normal')
# Narrow nearshore foam lines on the sand shelf, animated offshore.
foam,fbs=mat('Sea spray',(.61,.71,.69),.38)
fbs.inputs['Alpha'].default_value=.59
rh=random.Random(310)
for i in range(4):
 start()
 for j in range(280):
  y=rh.uniform(45,268)
  def foampt(t,w):
   u=y+t
   x=-216+6*sin(.024*u)+2*sin(.12*u)
   return (x+( -177-x)*.166-2.33*i-.78*sin(.21*u+2*i)-w,u,-1.128+.006*sin(1.01*u))
  span=rh.uniform(.41,4.6)
  for k in range(4):
   a=span*k/4;t=span*(k+1)/4
   face(foam,[foampt(a,0),foampt(a,rh.uniform(.04,.367)),foampt(t,rh.uniform(.07,.314)),foampt(t,0)])
 crest=end('Swash • broken crest')
 anim(crest,'location',f'1.21*sin(frame*.08+{i*.92})',0)
 anim(crest,'location',f'.023*sin(frame*.084+{i*.93})',2)
