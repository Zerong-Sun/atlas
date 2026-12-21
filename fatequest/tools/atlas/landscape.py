"""Bake offline map sheets, scenery anchors and indicative paths. Run from fatequest/.
python3 tools/atlas/landscape.py /path/to/cache (numpy scipy Pillow pyshp)
"""
from pathlib import Path
from math import radians, degrees, asinh, atan, sinh, tan
import glob, io, json, random, sys, urllib.request, zipfile
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
import shapefile

cache = Path(sys.argv[1])
cache.mkdir(parents=True, exist_ok=True)
out = Path("assets/atlas")
out.mkdir(exist_ok=True)
for name, url in [('coast','50m_physical/ne_50m_land'), ('SR','50m_raster/SR_50M')]:
    if not (cache / (name + '.zip')).exists():
        urllib.request.urlretrieve('https://naturalearth.s3.amazonaws.com/' + url + '.zip',
                                   cache / (name + '.zip'))
# Mercator degrees. Extra room for the page beneath the docks and beyond the chart.
W,H = 5376,4032
P = 28
west, top = -46, 104

def project(lon, lat, *_):
    return round((lon-west)*P), round((top-degrees(asinh(tan(radians(lat)))))*P)

def geo(x,y):
    return [round(west+x/P,3),round(degrees(atan(sinh(radians(top-y/P)))),3)]

def read(path):
    return json.loads(Path(path).read_text())

def polygons():
    image = Image.new('L',(W,H))
    pen = ImageDraw.Draw(image)
    for shape in shapefile.Reader(str(cache/'coast.zip')).shapes():
        if shape.bbox[3] < -40: continue
        edges = list(shape.parts)+[len(shape.points)]
        for a,b in zip(edges, edges[1:]):
            pen.polygon([project(*p) for p in shape.points[a:b]],fill=1)
    for f in read('worldmap/data/lakes.geojson')['features']:
        if f['properties']['featurecla'] == 'Reservoir': continue
        g = f['geometry']
        for poly in ([g['coordinates']] if g['type']=='Polygon' else g['coordinates']):
            pen.polygon([project(*p) for p in poly[0]],fill=0)
    return np.asarray(image)

land = polygons()
relief = Image.open(io.BytesIO(zipfile.ZipFile(cache/'SR.zip').read('SR_50M.tif')))
# Reproject by scanline. Altitude is not inferred from illumination.
shades = np.asarray(relief)[[int((90-geo(0,y)[1])*30) for y in range(H)], (180+west)*30:326*30]
rock = np.asarray(Image.fromarray(shades).resize((W,H)),np.float32)-206
rough = nd.uniform_filter(abs(rock),35)
# Small hand-placed pigment washes blend with the terrain underlayer.
washes = [
    (15,51,38,19,'b9c19a'),(-6,55,16,14,'94b3ac'),(37,59,40,14,'94aea0'),
    (4,38,20,8,'dbb080'),(50,37,15,10,'cc9c79'),(14,21,36,15,'efbd77'),
    (47,23,14,13,'e6a56b'),(20,10,21,8,'c5ab73'),(26,-3,20,15,'84a786'),
    (49,-17,18,17,'9ab59b'),(70,49,34,10,'cfc58f'),(101,46,23,10,'dab57e'),
    (83,40,10,5,'efbc71'),(84,32,17,6,'ac988a'),(89,28,17,3,'d9d4b9'),
    (78,17,11,14,'d5aa72'),(74,13,3,11,'7fa681'),(91,23,8,7,'92b580'),
    (112,31,20,14,'b7bd8c'),(112,24,16,6,'83aa8c'),(121,43,17,9,'95ae92'),
    (105,9,25,14,'75a47e'),(110,-5,26,9,'94bd94'),(140,37,12,15,'749b93')]
random.seed(1288)
rng = np.random.default_rng(1288)
def noise(scale):
    return np.asarray(Image.fromarray(rng.standard_normal((H//scale,W//scale)).astype('f')).resize((W,H),Image.Resampling.BICUBIC))

def rgb(code):
    return np.array(list(bytes.fromhex(code)),dtype='f')
def mix(a,b,k):
    a += (b-a)*k[...,None]
def bake():
    paper = noise(150)*3.8+noise(37)*2.7+noise(9)*1.7+noise(3)*0.9
    ink = np.full((H,W,3),rgb('ead5a5'),dtype='f')
    for lon,lat,w,h,code in washes:
        cx,cy = project(lon,lat)
        w,h = round(w*P),round(h*P*1.24)
        y,x = np.ogrid[max(0,cy-h):min(cy+h,H),max(0,cx-w):min(cx+w,W)]
        area = np.s_[y[0,0]:y[-1,0]+1,x[0,0]:x[0,-1]+1]
        t = np.clip(1-((x-cx)/w)**2-((y-cy)/h)**2,0,1).astype('f')
        mix(ink[area],rgb(code),t*t*(3-2*t))
    mix(ink,rgb('796c63'),np.minimum(.44,rough*.012))
    ink += (np.clip(rock*.60+nd.gaussian_filter(rock,2.2)*.66,-65,56)+paper)[...,None]
    mix(ink,rgb('fff1d7'),np.full((H,W),.23,dtype='f'))
    dist = nd.distance_transform_edt(1-land).astype('f')
    for start in range(0,H,256):
        sl = slice(start,start+256)
        d = dist[sl]
        sea = np.full((*d.shape,3),rgb('81a4ac'),dtype='f')
        mix(sea,rgb('b1c9bc'),np.exp(-d/135))
        mix(sea,rgb('f5e9cb'),np.exp(-d/7)*.89)
        sea += (paper[sl]*.8)[...,None]
        for mark in (5,10,18):
            mix(sea,rgb('45757b'),np.maximum(0,1-abs(d-mark+paper[sl]*.07))*.40)
        mix(sea,rgb('4e6460'),np.maximum(0,2.3-d)*.72)
        mix(ink[sl],sea,(d>0).astype('f'))
    plate = Image.fromarray(ink.clip(0,255).astype('uint8'))
    pen = ImageDraw.Draw(plate,'RGBA')
    for feature in read('worldmap/data/rivers_ne.geojson')['features']:
        r = feature['properties']
        if r['featurecla']=='Lake Centerline': continue
        coords = feature['geometry']['coordinates']
        for segment in ([coords] if feature['geometry']['type']=='LineString' else coords):
            line = [project(*p) for p in segment]
            pen.line(line,fill=(255,239,201,145),width=4)
            pen.line(line,fill=(61,112,124,200),width=2 if r['scalerank']<5 else 1)
    for _ in range(12500):
        x,y = random.randrange(W),random.randrange(H)
        if dist[y,x]<23: continue
        w = random.randint(4,13)
        pen.line([(x-w,y-1),(x-w//2,y+1),(x,y-1),(x+w//2,y+1),(x+w,y-1)],(255,244,213,105),1)
        pen.line([(x-w//2,y+3),(x,y+1),(x+w//2,y+3)],(36,86,96,62),1)
    for j in range(2):
        for i in range(2):
            x,y=i*W//2,j*H//2
            plate.crop((x,y,x+W//2,y+H//2)).save(out / f'chart-{i}-{j}.webp',quality=93,method=5)

def scenery():
    marks = []
    # Anchor each group to a local maximum of relief, leaving actual valleys open.
    peaks = (nd.maximum_filter(rough,58)==rough) & (rough>10) & (land>0)
    for y,x in zip(*np.where(peaks)):
        lon,lat=geo(x,y)
        if not -22<lon<144 or not -29<lat<68: continue
        strength = min(1,round(float(rough[y,x])/33,2))
        kind = 'rock'
        if (68<lon<101 and 26<lat<46 and strength>.56) or (lat>44 and strength>.69):
            kind='snow'
        elif 100<lon<122 and 17<lat<32: kind='karst'
        elif strength<.45: kind='foothill'
        marks.append([lon,lat,kind,strength])
    for i in range(4200):
        x,y=random.randrange(W),random.randrange(H)
        lon,lat=geo(x,y)
        if not -22<lon<143 or not -26<lat<68 or not land[y,x] or rough[y,x]>11: continue
        if (11<lat<31 and lon<61) or (38<lat<45 and 79<lon<109):
            kind='dune'
        elif lat>46 or lon>97 or (lon<36 and lat>36) or (lat<14 and lon>0) or (68<lon<95 and lat<24):
            kind='forest'
        else: continue
        marks.append([lon,lat,kind,round(random.random(),2)])
    return sorted(marks,key=lambda a:-a[1])

if __name__=='__main__':
    bake()
    (out/'scenery.json').write_text(json.dumps(scenery(),separators=(',',':'))+'\n')
