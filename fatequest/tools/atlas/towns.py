"""Draw original miniature towns into one RGBA sheet. Run from fatequest/ with Pillow."""
import json, glob, random, math
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
ink,light,shade,gold,red,blue = '#503629','#fff1cb','#aa7250','#e7a83f','#bc4330','#336477'

def pts(p):
    return [(round(x*S),round(y*S)) for x,y in p]
def line(p,c=ink,w=1.5):
    pen.line(pts(p),c,round(w*S),joint='curve')
def poly(p,c,outline=True):
    pen.polygon(pts(p),c)
    if outline: line(p+[p[0]],w=1.25)
def oval(x,y,w,h,c,border=ink):
    pen.ellipse(pts([(x-w,y-h),(x+w,y+h)]),c,border,S)
def block(x,y,w,h):
    l,r,t=x-w/2,x+w/2,y-h
    poly([(l,y-2),(l,t),(x+w*.15,t+1),(x+w*.15,y)],stone)
    poly([(x+w*.15,t+1),(r,t-1),(r,y-2),(x+w*.15,y)],shade)
    line([(l+1,t+1),(l+1,y-3)],light,1)
    for u in range(int(w//7)):
        a=l+2+u*4
        line([(a,t+4),(a,t+min(9,h*.55))],ink,2)
    if h>22:
        line([(l,t+12),(x+w*.15,t+13),(r,t+11)])
        line([(x-2,t+15),(x-2,t+19)],ink,2)
def roof(x,y,w,h,c):
    l,r=x-w/2,x+w/2
    poly([(l,y),(x,y-h),(r,y-1),(x+2,y+3)],c)
    poly([(x,y-h),(r,y-1),(x+2,y+2)],'#452c2990',False)
    line([(l+2,y),(x,y-h)],gold,1.2)
    line([(l,y+1),(x+2,y+4),(r,y)],ink,1.7)
def dome(x,y,w,c,onion=False):
    h=w*(.92 if onion else .64)
    p=[(x+i*w,y+j*h) for i,j in [(-.42,0),(-.5,-.26),(-.43,-.62),(-.28,-.78),(0,-1),(.32,-.76),(.47,-.55),(.5,-.25),(.42,0),(0,.04)]]
    poly(p,c)
    poly([p[4],*p[5:9],(x+.06*w,y),(x+.18*w,y-.55*h)],'#3e272c72',False)
    line([(x-w*.37,y-h*.28),(x-w*.3,y-h*.6),(x-w*.1,y-h*.84)],light,1.7)
    line([(x,y-h),(x,y-h-5)],ink)
    oval(x,y-h-4,1.5,1.5,gold)
    line([(x-.44*w,y),(x,y+1),(x+.44*w,y)],gold,1.6)
def tower(x,y,w,h,style):
    block(x,y,w,h)
    t=y-h
    if style=='bell':
        block(x,t+4,w+3,10)
        roof(x,t-6,w+7,w*1.4,tile)
    elif style=='spire':
        for k in [0,.26]:
            u=t+k*h
            poly([(x-w*.72,u-2),(x+w*.72,u-2),(x+w*.48,u+2),(x-w*.48,u+2)],gold)
        roof(x,t-3,w+2,11,tile)
    elif style=='round': dome(x,t,w*1.33,tile,True)
    elif style=='pagoda':
        for i in range(int(h//10)):
            u=t+i*10
            roof(x,u,w+10+i*1.4,10,tile)
            line([(x-w*.5-6,u-2),(x,u+2),(x+w*.5+6,u-2)],gold,1.2)
        line([(x,t-10),(x,t-18)])
        oval(x,t-15,1.6,2,gold)
    else:
        for i in [-1,0,1]:
            a=x+i*w*.35
            poly([(a-2,t+1),(a-2,t-4),(a+2,t-4),(a+2,t+1)],stone)
def boat(x,y):
    line([(x,y),(x,y-34)],ink,2)
    poly([(x-14,y-5),(x+15,y-7),(x+9,y),(x-9,y+1)],'#804330')
    poly([(x+1,y-32),(x+10,y-28),(x+14,y-11),(x+1,y-8)],light)
    poly([(x-2,y-26),(x-10,y-21),(x-12,y-10),(x-2,y-9)],red)
    for j in (13,18,23): line([(x+1,y-j),(x+11,y-j-1)],shade,1)
    line([(x-12,y+3),(x+13,y+2)],blue,2)
def tree(x,y):
    line([(x,y),(x,y-14)],ink,2)
    oval(x,y-14,4,9,'#405c46')
    oval(x-1,y-17,2,5,'#849256',None)
def cloth(x,y):
    line([(x,y+4),(x,y-13)],ink,1.5)
    poly([(x,y-12),(x+17,y-10),(x+11,y-7),(x+16,y-4),(x,y-5)],flag)
    line([(x+2,y-11),(x+2,y-6)],gold,1.2)
def town(c):
    global pen,stone,tile,flag
    im=Image.new('RGBA',(128*S,112*S))
    pen=ImageDraw.Draw(im)
    cid=c['id']
    r=random.Random(cid)
    stone=r.choice(['#ebce99','#f2dbad','#dfac76','#f5dfb8'])
    flag=r.choice([red,blue,'#924454','#458278','#d88630'])
    tile=r.choice([red,blue,'#43867f','#a8412c','#565579','#ba602d'])
    east=c['culture']=='east_asia' or cid=='chandu'
    port=cid in ports
    oval(66,92,55,11,'#49322655',None)
    oval(63,88,53,10,'#957445')
    oval(61,85,51,10,'#d2ac6a')
    for i in range(4): tree(r.randint(18,110),r.randint(68,84))
    for i in range(5):
        x=27+i*18+r.randint(-4,4)
        h=r.randint(17,32)
        block(x,79,17,h)
        roof(x,79-h,21,11,tile if i%2 else '#ae573b')
    a=r.randint(34,49)
    b=r.randint(79,92)
    if east:
        if cid=='zayton':
            tile='#35606b'
            tower(43,76,12,50,'pagoda')
            tower(84,75,10,40,'pagoda')
        elif cid=='cambaluc':
            for x in [36,89]: tower(x,72,12,31,'pagoda')
            block(63,72,33,33)
            roof(63,39,47,16,gold)
            roof(63,31,36,14,gold)
        else:
            tower(a if r.random()<.5 else b,76,13,r.choice([30,40,50]),'pagoda')
        block(61,86,32,23)
        roof(61,62,47,15,red if tile==blue else tile)
        roof(61,54,34,12,tile)
    elif c['culture']=='latin':
        if cid=='venice':
            tile='#49766c'
            for x in [52,69,86]: dome(x,56,24,gold if x==69 else tile)
            dome(69,45,27,tile)
            tower(33,79,12,46,'bell')
        else:
            tower(a,77,14,r.randint(31,44),'bell')
            tower(b,78,15,r.randint(33,46),'wall' if cid!='paris' else 'bell')
            block(62,83,26,31)
            if cid in ('rome','florence','pisa'): dome(62,52,30,red)
            else: roof(62,52,34,22,tile)
    elif c['culture']=='orthodox':
        for x,h in [(a,28),(b,32),(63,40)]:
            block(x,78,20,h)
            dome(x,78-h,22,gold if x==63 else tile,cid!='constantinopolis')
    elif cid in ('caracoron','tenduc','egrigaia','etzina','lop','charchan'):
        for x,y,w in [(37,76,29),(86,73,37),(61,87,45)]:
            block(x,y,w,16)
            roof(x,y-16,w+4,17,light)
            line([(x-w*.42,y-17),(x,y-14),(x+w*.42,y-17)],red,3)
        cloth(61,56)
    elif cid in ('chamba','java-major','varanasi','kannur','coilum','maabar','cail','galle','colombo','satgaon','melibar','mien','mangalore','honnavar','cranganore','goa'):
        for x,k in [(a,3),(b,4),(62,6)]:
            for i in range(k):
                block(x,77-i*8,27-i*3,10)
                roof(x,67-i*8,30-i*3,6,tile)
            dome(x,75-k*8,10,gold)
    else:
        if cid in ('samarcanda','bochara','ispahan','tauris'): tile='#28888b'
        if cid=='hierusalem': tile=gold
        tower(a,77,9,r.randint(36,50),'spire')
        if r.random()<.6: tower(b,75,9,r.randint(31,42),'spire')
        w=r.randint(24,35)
        block(62,82,w,33)
        dome(62,49,w+2,tile)
        if cid in ('tauris','samarcanda','cascar','bochara'):
            block(80,84,24,30)
            oval(79,71,7,12,blue)
            oval(79,74,4,9,ink)
    for x in (23,103): tree(x,89)
    if cid in ('kinsay','suju','venice','bruges'):
        oval(59,89,40,7,'#619495')
        for x in (38,55,72,89): oval(x,85,9,7,light)
        for x in (38,55,72,89): oval(x,89,6,5,blue)
        line([(28,81),(91,79)],ink,2)
    else:
        block(61,93,64,14)
        for x in (32,90): tower(x,93,11,17,'wall')
        block(61,95,18,21)
        oval(60,89,5,7,ink)
        if east: roof(61,74,25,8,tile)
    cloth(92 if not port else 29,58)
    if port: boat(96,94)
    return im.resize((256,224),Image.Resampling.LANCZOS)

ports={c for t in ('routes','port_routes') for r in json.load(open('content/tables/'+t+'.json'))['records']
       if r['kind'] in ('sea','coastal') for c in [r['from'],r['to']]}
cities={c['id']:c for f in glob.glob('content/tables/cities/*.json') for c in json.load(open(f))['records']}
sheet=Image.new('RGBA',(256*13,224*math.ceil(len(cities)/13)))
index={}
for i,cid in enumerate(sorted(cities)):
    index[cid]=[i%13*256,i//13*224]
    sheet.paste(town(cities[cid]),tuple(index[cid]))
sheet.save('assets/atlas/towns.webp',lossless=True)
Path('assets/atlas/towns.json').write_text(json.dumps(index,separators=(",",":"))+'\n')
