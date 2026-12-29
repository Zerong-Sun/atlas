from port_common import *
from PIL import ImageDraw,ImageFilter
a=zlib.decompress((D/'base_0.bin').read_bytes()[4:]);b=np.frombuffer(a,'f');n=len(a)//40
p=b[:n*3].reshape(-1,3);ids=b[n*8::2]
mask=Image.new('L',(8192,768))
draw=ImageDraw.Draw(mask)
for poly in p[ids==39].reshape(-1,3,3):
 draw.polygon([((x+160)*8192/192,(-z-155)*768/18) for x,y,z in poly],255)
(D/'pools.bin').write_bytes(mask.filter(ImageFilter.GaussianBlur(2)).tobytes())
