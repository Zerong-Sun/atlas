import bpy as b,json,os
from pathlib import Path
s=b.context.scene
D=Path(b.data.filepath).parent
images=[im for im in b.data.images if im.source=='FILE' and im.filepath]
exec((D/'src/asset_check.py').read_text())
check_assets(D,images)
for im in images:
 assert im.filepath.startswith('//textures/') and Path(b.path.abspath(im.filepath)).exists(),im.filepath
assert s.cycles.samples==256 and s.cycles.denoiser=='OPENIMAGEDENOISE' and s.cycles.use_denoising and s.view_settings.view_transform=='AgX'
rig=s.objects['Merchant • 2 bone leg IK']
report=dict(maps=len(images)-1,sky=next(im.name for im in images if im.name.endswith('.hdr')),objects=len(s.objects),cameras=[o.name for o in s.objects if o.type=='CAMERA'],samples=s.cycles.samples,denoiser=s.cycles.denoiser,view=s.view_settings.view_transform,bones=len(rig.pose.bones),steps=[])
body=next(o for o in rig.children if o.name.startswith('Traveller'))
from mathutils import Vector as V
cam=s.objects['Shoulder']
assert cam.data.lens==35 and cam.animation_data and cam.animation_data.action
assert all(rig.pose.bones['lowerleg01.'+side].constraints[0].type=='IK' for side in ['L','R'])
assert s.render.engine=='CYCLES' and not s.cycles.use_adaptive_sampling and not s.render.use_simplify
assert s.render.resolution_x==2560 and s.render.resolution_y==1440
cloth=next(o for o in rig.children if any(m.type=='CLOTH' for m in o.modifiers))
leaves=next(o for o in s.objects if o.type=='MESH' and o.name.startswith('Wind •') and o.data.shape_keys)
rain=next(o for o in s.objects if o.name.startswith('Rain •'))
ripple=next(o for o in s.objects if o.name.startswith('Impact'))
mist=s.objects['Humid lower atmosphere'].data.materials[0]
assert any(n.type=='VOLUME_SCATTER' and n.inputs['Density'].default_value>0 for n in mist.node_tree.nodes)
assert len([o for o in s.objects if o.name.startswith('Mishkal • tier')])==5
assert not any(c for c in b.data.collections if c.hide_render)
assert any(m.type=='NODES' and m.node_group for m in cloth.modifiers)
assert any(m.type=='COLLISION' for m in s.objects['Tunic'].modifiers)
assert all(o.name in s.objects for o in [cloth,cam,leaves,mist] if isinstance(o,b.types.Object))
report['motion']=[]
for i in range(1,s.frame_end+1):
 s.frame_set(i)
 dg=b.context.evaluated_depsgraph_get()
 ev=rig.evaluated_get(dg)
 surf=body.evaluated_get(dg)
 checks=cloth.evaluated_get(dg)
 tip=checks.data.vertices[315].co
 report['motion'].append(dict(frame=i,actorX=round(ev.matrix_world.translation.x,5),camera=[round(x,5) for x in cam.location],
                 clothLocal=[round(x,6) for x in tip],rain=round(rain.location.z,4),ripple=round(ripple.scale.x,5),
                 flex=round(leaves.data.shape_keys.key_blocks[1].value,4)))
 row={'frame':i}
 for side,sign in [('L',1),('R',-1)]:
  ankle=ev.matrix_world@ev.pose.bones['foot.'+side].head
  pk=ev.matrix_world@ev.pose.bones['lowerleg01.'+side].head
  row[side]=[round(x,4) for x in ankle]
  row[side+'knee']=[round(x,4) for x in pk]
  row[side+'sole']=round(min(v.co.z for v in surf.data.vertices if v.co.z<.27 and sign*v.co.x>0)+surf.matrix_world.translation.z,4)
 report['steps'].append(row)
 if i%24==0:print('Frame',i,row,flush=True)
contact=[min(r['Lsole'],r['Rsole']) for r in report['steps']]
assert min(contact)>-.004 and max(contact)<.005,(min(contact),max(contact))
for name in ('camera','clothLocal','rain','ripple','flex'):
 assert len(set(str(r[name]) for r in report['motion']))>10,name
report['minAndMaxSupportingSoleM']=[min(contact),max(contact)]
report['travelM']=round((V(report['motion'][0]['camera'])-V(report['motion'][-1]['camera'])).length,3)
assert report['travelM']>5.25
assert len(report['motion'])==144 and s.render.fps==24
assert not any(not d.driver.is_valid for ob in [leaves.data.shape_keys,rain,ripple] for d in ob.animation_data.drivers)
report['cameraRigOffsetM']=[round(f['camera'][0]-f['actorX'],4) for f in report['motion']]
assert max(report['cameraRigOffsetM'])-min(report['cameraRigOffsetM'])>.01
assert s.use_nodes and any(n.type=='COLORBALANCE' for n in s.node_tree.nodes)
report['render']={'engine':s.render.engine,'size':[s.render.resolution_x,s.render.resolution_y],'look':s.view_settings.look,'lens':cam.data.lens}

print('144 frames verified',report['travelM'],min(contact),max(contact),flush=True)
(D/'refs').mkdir(exist_ok=True)
(D/'refs/qa.json').write_text(json.dumps(report,indent=2))
