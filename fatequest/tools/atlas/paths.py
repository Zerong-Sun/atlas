"""Fill gaps in the painted network. Never writes to the simulation tables."""
import heapq, math
from landscape import land, rough, nd, np, json, glob, out, read, project, geo

cities = {r['id']: r for f in glob.glob('content/tables/cities/*.json') for r in read(f)['records']}
routes = sum((read('content/tables/'+k+'routes.json')['records'] for k in ('','port_')),[])
# Known passages, ports and passes constrain the terrain search.
anchors = {
    'chamba-zayton': [[111,16],[114.6,20],[117.3,22.6]],
    'chamba-fuju': [[112,17],[116,21],[119.8,24]],
    'kinsay-zayton': [[120.66,28.02],[119.3,26.1]],
    'zayton-tanpiju': [[118.19,26.64],[118.5,28.4]],
    'cambaluc-kinsay': [[116.8,38.3],[116.6,35.4],[119.42,32.35],[120.6,31.3]],
    'samarcanda-cascar': [[69.18,40.28],[72.8,40.53],[73.97,39.71]],
    'delli-cotan': [[74.84,34.08],[77.58,34.15],[77.82,35.52]],
    'sindafu-kenjanfu': [[105.84,32.44],[107.03,33.07]],
    'cotan-lop': [[82.7,37.05],[85.6,38.14]],
    'marseille-tunis': [[6.3,41.7],[8,38.4]],
    'tana-azov-trapezus': [[36.54,45.26]],
    'caffa-tana-azov': [[36.55,45.29]],
    'melibar-maabar': [[77.52,7.76]],
    'cail-samara': [[80.15,9.93],[84.36,9.72]],
    'chamba-pentam': [[107.28,7.5]],
    'samara-chamba': [[101.1,2.8],[103.65,1.1],[105,1.55],[106.9,7]],
}
step=4
dry=land[::step,::step]>0
coast=nd.distance_transform_edt(~dry)
terrain=nd.gaussian_filter(rough[::step,::step],1.3)
costs=[np.where(dry,1+np.minimum(3,terrain**2*.00165),11).tolist(),
       np.where(dry,16,1+np.exp(-coast/3)*.38).tolist()]
moves=[(x,y,math.hypot(x,y)) for x in (-1,0,1) for y in (-1,0,1) if x or y]

def search(a,b,sea):
    x0,y0=a
    x1,y1=b
    cost=costs[int(sea)]
    best={a:0}
    via={}
    heap=[(0,0,a)]
    while heap:
        _,d,u=heapq.heappop(heap)
        if u==b:
            path=[b]
            while path[-1]!=a: path.append(via[path[-1]])
            return path[::-1]
        if best[u]<d: continue
        x,y=u
        for dx,dy,s in moves:
            i,j=x+dx,y+dy
            if not (0<=j<len(cost) and 0<=i<len(cost[0])): continue
            new=d+s*cost[j][i]
            if new>=best.get((i,j),1e8): continue
            best[i,j]=new
            via[i,j]=u
            heapq.heappush(heap,(new+math.hypot(x1-i,y1-j),new,(i,j)))
    raise RuntimeError((a,b))

def draw(r):
    ends = [cities[r[k]]['coord'] for k in ('from','to')]
    mid=anchors.get(r['from']+'-'+r['to'],[])
    grid=[tuple(round(x/step) for x in project(*v)) for v in [ends[0],*mid,ends[1]]]
    path=[grid[0]]
    for a,b in zip(grid,grid[1:]):
        path+=search(a,b,r['kind']!='land')[1:]
    if len(path)<4: return []
    smooth=nd.gaussian_filter1d(np.array(path,dtype=float),1.6,axis=0,mode='nearest')
    return [geo(x*step,y*step) for x,y in smooth[2:-2:3]]

traces={r['id']:draw(r) for r in routes if not r.get('via')}
(out/'paths.json').write_text(json.dumps(traces,separators=(',',':'))+'\n')
