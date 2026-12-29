import bpy,numpy as np,glob
im=bpy.data.images.load(glob.glob('textures/*.hdr')[0])
im.scale(2048,1024)
a=np.empty(2048*1024*4,'f');im.pixels.foreach_get(a)
a=a.reshape(1024,2048,4)[::-1]
print(a.mean((0,1)),a.max())
a.astype('f2').tofile('godot/data/sky16.bin')
