"""Entertainment and food at the southern approach to the quay."""
group='南市 · 曲廊'
# Offset fretwork above each bay. Raised hardwood lattice, not painted decals.
for j in range(8):
    mid=j*7-9
    for i in range(12):
        Y=mid+(i-5.5)*.53
        for side in [-1,1]:
            def fret(y,z):return (-4.14,Y+y*side,2.99+z*side)
            points=[(-.265,.16),(.205,.16),(.205,-.095),(-.125,-.095),(-.125,.032),(.052,.032)]
            for p,q in zip(points,points[1:]):
                pole('ad8151',fret(*p),fret(*q),.013,6)
    for z in [2.77,3.21]:box(wood,-4.19,mid,z,.19,6.7,.083)
for i in range(22):
    box('614025',-2.98,-11.69+.25*i,.21,3.92,.242,.26)
for Y in [-11.54,-6.46]:
    pole(red,(-1.4,Y,.27),(-1.4,Y,3.62),.109,20)
    place('Lantern',-1.42,Y,2.51,0,1.45)
    for z in [.41,.52,2.97,3.11]:
        pole('b08948',(-1.4,Y,z),(-1.4,Y,z+.04),.117,20)
for side in [-1,1]:
    def curtain(f,g):
        return (-3.91+.09*cos(25*f),-9+side*(.2+2.3*f+1.44*(1-f)*sin(g*pi*.78)),3.4-g*3.02)
    grid('8d2720',42,42,curtain)
    for i in range(35):
        pole('bc9456',curtain(0,i/35),curtain(0,(i+1)/35),.023)
grid('8d2720',20,64,lambda f,g:(-4.52+3.45*f,-11.76+5.52*g,3.96-.66*f+.041*cos(48*g)))
for side in [-1,1]:
    for j in range(3):
        Y=-9+side*(1.82+.19*j)
        pole(wood,(-3.68,Y,.36),(-3.68,Y,3.32),.043)
        for l in range(5):
            pole('b38651',(-3.68,Y,.52+.58*l),(-3.68,Y,.55+.58*l),.052)
# Open tea seats by the music hall.
for Y in [-10.84,-7.22]:
    for x in [.62,1.8]:
        for p in [-1,1]:
            box(wood,x+.23*p,Y,.225,.08,.38,.44)
        box(wood,x,Y,.47,.89,.41,.095)
    place('indigo',2.42,Y,0,-1.57)
# Sesame cakes and citrus. The two shallow bamboo trays sit under a sloped awning.
group='南市 · 胡饼摊'
for Y in [-14.7,-11.94]:
    pole(wood,(-1.34,Y,0),(-1.34,Y,2.53),.05)
    for X in [-2.96,-1.84]:box(wood,X,Y,.43,.096,.1,.86)
box(wood,-2.4,-13.32,.86,1.36,2.98,.13)
grid('536867',18,40,lambda f,g:(-4.45+3.21*f,-14.8+2.91*g,3.25-.74*f+.035*sin(g*37)-.17*sin(pi*f)))
place('reader',-3.38,-13.29,0,1.21)
for j in range(3):
    X,Y=-2.32,-14.24+j*.91
    lathe('9d663b',X,Y,.93,[(0,0),(.412,0),(.413,.11),(.392,.11),(.39,.03),(0,.03)])
    for l in range(5):
        pole('ca9853',(X,Y,.94+l*.021),(X,Y,.947+l*.021),.416,48)
    for i in range(7):
        x=X+(.247*cos(i*pi/3) if i else 0)
        y=Y+(.247*sin(i*pi/3) if i else 0)
        for level in range(1 if j==2 else 2):
            z=.979+level*.059
            if j==2:
                lathe('da7720',x,y,z,[(.108*sin(pi*k/12),.1-.1*cos(pi*k/12)) for k in range(13)])
                pole('516225',(x,y,z+.17),(x+.045,y,z+.21),.01)
            else:
                lathe('bb6d2d' if j else 'd69c4a',x,y,z,[(0,0),(.097,0),(.111,.026),(.108,.046),(.084,.058),(.01,.067),(0,.067)])
                for n in range(51):
                    t=u(0,tau)
                    r=u(.004,.087)
                    px,py=x+r*cos(t),y+r*sin(t)
                    pz=z+.069-.125*r
                    pole('f4dba4',(px,py,pz),(px+.004,py+.003,pz+.001),.0019,5)
group='南市 · 唱曲处'
# Street-side beat board and a tip bowl.
for j in range(3):
    box(wood,-2.53,-4.06+j*.095,.2,.8,.09,.064)
for y in [-4.01,-3.9]:
    for x in [-2.86,-2.2]:box(wood,x,y,.1,.073,.07,.2)
lathe(jade,-2.54,-3.95,.234,[(0,0),(.079,0),(.164,.12),(.15,.128),(.084,.039),(0,.039)])
for i in range(7):
    x,y=-2.54+u(-.07,.07),-3.95+u(-.045,.045)
    pole('ab7936',(x,y,.276),(x,y,.283),.021,20)
place('fang',1.97,-7.92,0,-1.73)
for key,x,y,a in [('letter',1.16,-11.9,-1.81),('ochre',1.76,-13,2.32)]:
    place(key,x,y,0,a)
# Continue the street past the bend so the food stall has a built backdrop.
group='南市 · 街尾'
box('81796e',-7,-21,-.12,20,11,.21)
for j in range(3):
    shop(-7.6,-16-j*7,7,6.88,4.03+j*.27)
for Y in [-15.8,-19.6,-23.4]:
    place('Willow',-3.8,Y,0,Y,.75)
# Side table in the silk shop. Brocade catches light over rounded folds.
group='番坊 · 花绸'
box(wood,-3.53,12.14,.88,1.25,.82,.17)
def folds(f,g):
    x=-4.06+1.48*f
    y=11.75+1.05*g
    return x,y,1.02+.032*sin(g*23+f*2)+.013*cos(g*13-f*3)-.28*max(0,(f-.72)/.28)**2
grid('8d2720',80,100,folds)
for i in range(13):
    for j in range(8):
        def stitch(t):
            r=.031+.009*cos(4*t)
            x,y,z=folds(.05+.074*i+r*cos(t),.087+.115*j+1.4*r*sin(t))
            return x,y,z+.002
        for n in range(32):pole('cca766',stitch(n*tau/32),stitch((n+1)*tau/32),.0014,5)
for j in [.019,.028,.965,.975]:
    for i in range(64):pole('c99e50',folds(i/64,j),folds((i+1)/64,j),.002,5)
