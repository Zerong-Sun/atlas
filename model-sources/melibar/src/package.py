"""Build the portable deliverable without bundling the local Blender app or caches."""
from pathlib import Path
import zipfile,hashlib,json,os
root=Path(__file__).resolve().parents[1]
os.chdir(root)
def digest(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  for chunk in iter(lambda:f.read(1048576),b''):h.update(chunk)
 return h.hexdigest()
p=Path('Calicut_1498_Cloud.zip')
files=[]
for pattern in ['Calicut_1498.blend','Calicut_Walk_Test.mp4','cloud.sh','README.md','古里港图册.html','textures/*.jpg','textures/*.hdr','src/*.py','refs/*','frames/*.png','frames/motion/*.png']:
 found=sorted(Path('.').glob(pattern))
 assert found,pattern
 files.extend(f for f in found if f.is_file() and 'kloofendal_misty_morning' not in f.name)
assert len(json.loads(Path('refs/qa.json').read_text())['motion'])==144
with zipfile.ZipFile(p.with_suffix('.part'),'w',compression=zipfile.ZIP_STORED) as z:
 for f in files:z.write(f,compress_type=zipfile.ZIP_DEFLATED if f.suffix in ('.py','.md','.json','.html','.obj') else zipfile.ZIP_STORED)
 z.writestr('FILE_HASHES.sha256',''.join(digest(f)+'  '+str(f)+'\n' for f in files))
with zipfile.ZipFile(p.with_suffix('.part')) as z:
 assert z.testzip()==None
 assert all('textures/'+n in z.namelist() for n in json.load(open('refs/maps.json')))
p.with_suffix('.part').replace(p)
Path('SHA256SUMS').write_text(''.join(digest(f)+'  '+f.name+'\n' for f in [p,Path('Calicut_1498.blend'),Path('古里港图册.html'),Path('Calicut_Walk_Test.mp4')]))
print(len(files),'payloads',p.stat().st_size,'bytes')
