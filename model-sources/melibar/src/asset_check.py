"""Validate the render dependencies by file name and checksum, independent of the host."""
import hashlib,json
def check_assets(D,images):
 manifest=json.loads((D/'refs/maps.json').read_text())
 assert len(manifest)==25
 assert set(im.filepath for im in images)=={'//textures/'+name for name in manifest}
 for name,item in manifest.items():
  p=D/'textures'/name
  assert p.is_file() and p.stat().st_size==item['size'],str(p)
  assert hashlib.md5(p.read_bytes()).hexdigest()==item['md5'],name
