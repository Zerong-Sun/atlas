from port_common import *
for p in D.glob('*_Rough*.bin'):
 normal=Path(str(p).replace('_Rough','_nor_gl'))
 a=Image.open(normal).convert('RGB').split()
 Image.merge('RGB',(a[0],a[1],Image.open(p).convert('L'))).save(str(p).replace('_Rough','_PBR'),'JPEG',quality=95,subsampling=0)
