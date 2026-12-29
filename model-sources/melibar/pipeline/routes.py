from port_common import *
from scipy.ndimage import distance_transform_edt,gaussian_filter
import heapq,math
from PIL import ImageDraw
blocks=json.load(open(D/'city.json'))[1]
grid=np.ones((2048,2048),bool)
def xy(p):return (round((p[0]+224)*2),round((p[1]+352)*2))
def world(p):return [p[0]/2-224,p[1]/2-352]
grid[:56]=False;grid[:,:44]=False;grid[2004:]=False;grid[:,2008:]=False
for a,b,w,h,*r in blocks:
 x,y=xy((a,b));l=math.ceil(2*(w+h+2))
 if x+l<0 or x-l>=2048 or y+l<0 or y-l>=2048:continue
 sub=np.s_[max(0,y-l):min(2048,y+l),max(0,x-l):min(2048,x+l)]
 v,u=np.mgrid[sub];v=v/2-352-b;u=u/2-224-a
 c=math.cos(sum(r));s=math.sin(sum(r))
 grid[sub]&=(np.abs(u*c+v*s)>w+.59)|(np.abs(v*c-u*s)>h+.59)
dist=distance_transform_edt(grid)*.5
def line(a,b):
 x,y=a;u,v=b
 k=max(abs(u-x),abs(v-y),1)
 return [(round(x+(u-x)*i/k),round(y+(v-y)*i/k)) for i in range(k+1)]
def walk(a,b):
 X,Y=b
 q=[(0,0,a)];par={a:None};best={a:0}
 while q:
  _,g,p=heapq.heappop(q)
  if g>best[p]:continue
  if p==b:break
  x,y=p
  for i,j in [(1,0),(0,1),(-1,0),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]:
   u=x+i;v=y+j;d=dist[v,u]
   if not d:continue
   ng=g+(1.4142 if i*j else 1)*(1+.55*max(0,2.7-d)**2)
   if ng<best.get((u,v),1e10):
    best[u,v]=ng;par[u,v]=p
    heapq.heappush(q,(ng+1.09*math.hypot(u-X,v-Y),ng,(u,v)))
 assert b in par,(world(a),world(b))
 path=[]
 while p is not None:path.append(p);p=par[p]
 path.reverse();out=[a];i=0
 while i<len(path)-1:
  j=min(len(path)-1,i+50)
  while j>i+1 and min(dist[v,u] for u,v in line(path[i],path[j]))<1.7:j-=1
  out.append(path[j]);i=j
 return out
pts=[(-58,163.62),(-194,126),(27,-29),(36,-9),(30,-71),(516,103),(350,203),(317,356),(-189,-321),(365,83),(57,164),(137,164),(130,320),(326,164),(485,164),(130,-110),(-190,-110),(-190,320),(135,600),(135,-284),(705,164),(695,320),(675,-112),(65,64)]
for i,p in enumerate(pts):
 x,y=xy(p)
 if not grid[y,x]:
  a,b=np.nonzero(grid[y-30:y+31,x-30:x+31]);j=((a-30)**2+(b-30)**2).argmin()
  pts[i]=world((x+b[j]-30,y+a[j]-30));print('adjust',i,p,pts[i],flush=True)
edges=[(1,0),(0,10),(10,11),(11,13),(13,14),(14,5),(13,6),(6,7),(7,12),(12,11),(10,23),(23,3),(3,2),(2,4),(4,15),(15,11),(15,16),(16,8),(16,1),(1,17),(17,12),(12,18),(15,19),(14,20),(20,21),(21,7),(20,22),(22,15),(13,9)]
roads=[];mask=Image.new('L',(2048,2048));draw=ImageDraw.Draw(mask)
for i,j in edges:
 path=walk(xy(pts[i]),xy(pts[j]));roads.append([world(p) for p in path]);print(i,j,len(path),flush=True)
 for a,b in zip(path,path[1:]):
  for u,v in line(a,b):
   w=min(5,dist[v,u]*2+.5);draw.ellipse((u-w,v-w,u+w,v+w),fill=255)
(D/'roads.json').write_text(json.dumps(roads))
(D/'road.bin').write_bytes(gaussian_filter(np.array(mask,dtype='f'),1.1).astype('B').tobytes())
