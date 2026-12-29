from port_common import *
import struct
for file in D.glob('*_*_0.bin'):
 blob=file.read_bytes()
 if len(blob)<90000:continue
 raw=bytearray(zlib.decompress(blob[4:]));n=len(raw)//40
 ids=np.frombuffer(raw,'f',2*n,32*n).reshape(-1,2)[:,0]
 select=np.where((ids>=42)&(ids<=45))[0]
 if not select.size:continue
 p=np.frombuffer(raw,'f',3*n).reshape(-1,3)[select]
 normals=np.frombuffer(raw,'f',3*n,12*n).reshape(-1,3)
 _,ind=np.unique(np.round(p,4),axis=0,return_inverse=True)
 avg=np.zeros_like(p);np.add.at(avg,ind,normals[select])
 a=avg[ind];a/=np.maximum(1e-6,np.linalg.norm(a,axis=1)[:,None])
 valid=(a*normals[select]).sum(1)>.6
 normals[select[valid]]=a[valid]
 file.write_bytes(blob[:4]+zlib.compress(raw,1))
