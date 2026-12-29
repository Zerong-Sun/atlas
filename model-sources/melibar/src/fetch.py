"""Fetch pinned Poly Haven maps for the reconstruction."""
import json, subprocess,hashlib,concurrent.futures as cf,pathlib,sys
root=pathlib.Path(__file__).resolve().parents[1]
out=root/'textures'
out.mkdir(exist_ok=True)
manifest=root/'refs'/'maps.json'
assets=['kloppenheim_01_puresky','brown_mud_02','rough_wood','worn_mossy_plasterwall','thatch_roof_angled','clay_roof_tiles_02','mossy_stone_wall','damp_beach_sand','palm_bark']
def curl(url,path):
 subprocess.run(['curl','--retry','3','--connect-timeout','20','-fsSL',url,'-o',str(path)],check=True)
def record(asset):
 p=root/'refs'/(asset+'.json')
 if not p.exists():curl('https://api.polyhaven.com/files/'+asset,p)
 a=json.loads(p.read_text())
 if 'hdri' in a:return {asset+'_4k.hdr':a['hdri']['4k']['hdr']}
 print(asset,list(a))
 return {asset+'_'+key+'.jpg':a[key]['4k']['jpg'] for key in ['Diffuse','Rough','nor_gl'] if key in a and 'jpg' in a[key].get('4k',{})}
def get(item):
 name,meta=item
 p=out/name
 def valid(f):return f.exists() and f.stat().st_size==meta['size'] and hashlib.md5(f.read_bytes()).hexdigest()==meta['md5']
 if valid(p):return
 temp=p.with_suffix('.part')
 curl(meta['url'],temp)
 if not valid(temp):raise ValueError(name)
 temp.replace(p)
 print(name,flush=True)
if __name__=='__main__':
 with cf.ThreadPoolExecutor(4) as pool:
  if '--index' in sys.argv:
   m={k:v for d in pool.map(record,assets) for k,v in d.items()}
   manifest.write_text(json.dumps(m,indent=2))
   print(len(m),sum(a['size'] for a in m.values())/1e6)
  else:list(pool.map(get,json.loads(manifest.read_text()).items()))
