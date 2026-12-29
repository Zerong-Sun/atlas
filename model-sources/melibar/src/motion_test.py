"""Low-cost, unretimed two-second camera and cloth test. Leaves the .blend untouched."""
import bpy as b
from pathlib import Path
s=b.context.scene
D=Path(b.data.filepath).parent
s.camera=s.objects['Shoulder']
s.render.engine='CYCLES'
s.cycles.samples=3
s.cycles.max_bounces=3
s.cycles.use_denoising=True
s.cycles.texture_limit_render='1024'
s.render.use_simplify=True
s.render.use_persistent_data=True
s.render.resolution_x=480
s.render.resolution_y=270
s.render.resolution_percentage=100
s.render.image_settings.color_depth='8'
s.render.image_settings.file_format='PNG'
dest=D/'frames/motion'
dest.mkdir(parents=True,exist_ok=True)
for i in range(1,56):
 s.frame_set(i)
 if i<9 or i%2==0:continue
 s.render.filepath=str(dest/f'{(i-9)//2:03d}.png')
 b.ops.render.render(write_still=True)
