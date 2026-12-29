"""Blender 4.3.2 background job. No network requests or implicit CPU fallback."""
import bpy as b,os,sys
from pathlib import Path
s=b.context.scene
D=Path(b.data.filepath).parent
shot=os.environ.get('SHOT','Chira')
first=int(os.environ.get('FIRST',1));last=int(os.environ.get('LAST',first))
assert shot in {o.name for o in s.objects if o.type=='CAMERA'},shot
assert 1<=first<=last<=s.frame_end
s.camera=s.objects[shot]
images=[im for im in b.data.images if im.source=='FILE' and im.filepath]
exec((D/'src/asset_check.py').read_text())
check_assets(D,images)
s.render.engine='CYCLES'
s.cycles.samples=256;s.cycles.use_adaptive_sampling=False;s.cycles.use_denoising=True
s.cycles.denoiser='OPENIMAGEDENOISE';s.view_settings.view_transform='AgX'
s.render.use_simplify=False
s.render.resolution_percentage=100
s.render.image_settings.color_depth='16'
s.render.image_settings.file_format='PNG'
check=os.getenv('CHECK')=='1'
if not check:
 if os.getenv('DEVICE')=='CPU':s.cycles.device='CPU'
 else:
  prefs=b.context.preferences.addons['cycles'].preferences
  for backend in [os.environ['DEVICE']] if os.getenv('DEVICE') else ['OPTIX','CUDA','HIP','ONEAPI','METAL']:
   try:
    prefs.compute_device_type=backend;prefs.refresh_devices()
    cards=[dev for dev in prefs.devices if dev.type==backend]
    if not cards:continue
    for dev in prefs.devices:dev.use=dev.type==backend
    print(backend,[d.name for d in cards],flush=True)
    s.cycles.device='GPU';break
   except (TypeError,RuntimeError):continue
  else:raise RuntimeError('No supported GPU. Set DEVICE=CPU only on an intended CPU worker.')
dest=Path(os.environ.get('OUT',D/'output'))/shot
print(shot,first,last,s.cycles.samples,s.cycles.denoiser,s.view_settings.view_transform,flush=True)
if check:
 print('Preflight only. No frames submitted.');sys.exit(0)
dest.mkdir(exist_ok=True,parents=True)
for i in range(1,last+1):
 s.frame_set(i)
 # Step the cloth sequentially, also when the worker starts in the middle of a shot.
 if shot in {'Shoulder','Stride','Bazaar'}:
  b.context.view_layer.update()
  next(o for o in s.objects if o.name.startswith('Shoulder cloth')).evaluated_get(b.context.evaluated_depsgraph_get())
 if i<first:continue
 path=dest/f'{shot}_{i:04d}.png'
 if path.exists() and path.stat().st_size>0:continue
 temp=path.with_suffix('.partial.png')
 s.render.filepath=str(temp)
 b.ops.render.render(write_still=True)
 temp.replace(path)
