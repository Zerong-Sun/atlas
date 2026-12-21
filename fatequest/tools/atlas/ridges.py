"""Draw shaded ridges, palm groves and dunes with distinct silhouettes."""
import random
from PIL import Image, ImageDraw

palette=[
    ('#654638','#955d42','#d6965d','#ffe0a0'),
    ('#46524b','#657466','#abb481','#e5d599'),
    ('#574437','#8f664a','#bb9064','#ecd59e'),
    ('#4c464a','#736364','#b29680','#fbf3da'),
    ('#664830','#b87544','#dc9e55','#f9d285'),
    ('#2e4940','#446456','#899555','#e1bf68')]
sheet=Image.new('RGBA',(12*256,len(palette)*144))
r=random.Random(1312)
for row,(ink,dark,mid,pale) in enumerate(palette):
    for n in range(12):
        im=Image.new('RGBA',(256,144))
        d=ImageDraw.Draw(im)
        if row==5:
            for i in range(5):
                x,y=42+42*i,r.randint(74,126)
                top=y-r.randrange(55,73)
                d.line([(x,y),(x-9,top+25),(x-7,top)],ink,6)
                d.line([(x-2,y-4),(x-10,top+21)],pale,2)
                for dx,dy in [(-32,19),(-29,-12),(-13,-26),(14,-19),(33,-3),(30,22)]:
                    d.polygon([(x-7,top),(x+dx*.4,top+dy*.5-9),(x+dx,top+dy),
                               (x+dx*.5,top+dy*.5+4)],r.choice([dark,mid]),ink,width=2)
            sheet.paste(im,(256*n,144*row))
            continue
        count=r.randint(3,6)
        for i in range(count):
            x=40+(173*i//(count-1))+r.randint(-12,12)
            y=r.randint(97,120)
            h=min(y-5,r.randint(61,110) if i==count//2 else r.randint(24,76))
            if row==4: h=int(h*.49)
            w=min(x-1,254-x,r.randint(44,84))
            if row==1: w=int(w*.64)
            top=x+r.randint(-w//4,w//4)
            slope=.34 if row==1 else .96
            def face(sign):
                return [(top,y-h)]+[(top+(x+sign*w-top)*(j/8)**(1/slope)+r.randint(-5,5),y-h+h*j/8) for j in range(1,9)]
            left,right=face(-1),face(1)
            ridge=face(-.15)
            d.polygon(left+ridge[::-1],mid)
            d.polygon(ridge+right[::-1],dark)
            for j in range(6):
                a=(top,y-h+4) if j==0 else left[j]
                b=(ridge[j+1][0]-3,ridge[j+1][1])
                d.polygon([a,b,(left[j+2][0],left[j+2][1])],pale if j%2==0 else mid)
                d.line([ridge[j],(right[j+1][0]-2,right[j+1][1])],ink,2)
                d.line([ridge[j+1],(right[j+2][0]-4,right[j+2][1])],mid,2)
            if row==3:
                d.polygon([*left[:4],left[4],(top-w*.12,y-h*.71),ridge[4],right[2],right[1]],pale)
            d.line(left,ink,3)
            d.line(right,ink,3)
            for j in range(5):
                q=r.randint(0,26)
                d.line([(x-q,y+j*3),(x+q+5,y+j*3-2)],r.choice([dark,mid]),2)
        for j in range(144):
            for i in range(256):
                rr,g,b,a=im.getpixel((i,j))
                if a: im.putpixel((i,j),(rr,g,b,int(a*min(1,(137-j)/36))))
        sheet.paste(im,(256*n,144*row))
sheet.save('assets/atlas/ridges.webp',lossless=True)
