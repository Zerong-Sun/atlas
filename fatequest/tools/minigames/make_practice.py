"""Build small, reproducible, solver-checked puzzle packs for the game room."""
from collections import deque
from itertools import combinations, product
from pathlib import Path
from random import Random
import json

R = Random(2764)
SIZE = 8
STEPS = (-5,-1,5,1)

def near(a,b):
    return abs(a%5-b%5)+abs(a//5-b//5) == 1


def warehouse(level):
    # BFS over actual steps, including the walk to the other side of a crate.
    floor = set(range(20))-set(R.sample(range(20), 2+level%2))
    boxes = frozenset(R.sample(sorted(floor & {6,7,8,11,12,13}), 2+int(level==2)))
    start = R.choice(sorted(floor-boxes))
    queue = deque([(start, boxes,'')])
    seen = {(start,boxes)}
    reached = set()
    lo,hi = [(10,16),(19,27),(29,40)][level]
    while queue:
        at, cargo, path = queue.popleft()
        if len(path)>hi: break
        if cargo not in reached and len(path)>=lo and not cargo & (boxes|{start}):
            grid = ['#######']
            for row in range(4):
                grid.append('#'+''.join('#' if i not in floor else '@' if i==start else
                      '$' if i in boxes else '.' if i in cargo else ' '
                      for i in range(row*5,row*5+5))+'#')
            return [grid+['#######'],path]
        reached.add(cargo)
        for action,step in enumerate(STEPS):
            dest = at+step
            if dest not in floor or not near(at,dest): continue
            after = cargo
            if dest in cargo:
                beyond = dest+step
                if beyond in cargo or beyond not in floor or not near(dest,beyond): continue
                after = cargo-{dest}|{beyond}
            if (dest,after) in seen: continue
            seen.add((dest,after))
            queue.append((dest,after,path+str(action)))


def chase(level):
    walls = R.sample([i for i in range(20) if i not in [4,15]],3+level)
    trail = [R.choice([4,0,9,19])]
    if trail[0] in walls: return
    for _ in range(6+level):
        choices = [i for i in range(20) if i not in walls+trail and near(i,trail[-1])]
        if not choices: return
        trail.append(R.choice(choices))
    queue = deque([(15,True,'')])
    seen = set()
    while queue:
        at,sprint,path = queue.popleft()
        if at==trail[len(path)]:
            if len(path)==4+level*2: return [walls,trail,path]
            return
        if len(path)==len(trail)-1 or (at,sprint,len(path)) in seen: continue
        seen.add((at,sprint,len(path)))
        for act in range(9 if sprint else 5):
            dest = at
            if act!=4:
                step = STEPS[act%5]
                for _ in range(2 if act>4 else 1):
                    if dest+step in walls or not 0<=dest+step<20 or not near(dest,dest+step):
                        dest = -1
                        break
                    dest += step
            if dest>=0: queue.append((dest,sprint and act<5,path+str(act)))


def reef(level):
    sea = [R.choices([0,1,2,3],weights=[3,3,2,3],k=7) for _ in range(3)]
    queue = deque([(1,0,0,'')])
    seen = set()
    while queue:
        lane,x,w,path = queue.popleft()
        if x==7:
            if w==level and len(set(path))>=3: return [sea,path]
            return
        if (lane,x,w) in seen: continue
        seen.add((lane,x,w))
        tide = (0,1,2,1)[(x+1+w)%4]
        for d in (-1,0,1):
            if 0<=lane+d<3 and sea[lane+d][x]<=tide:
                queue.append((lane+d,x+1,w,path+str(d+1)))
        if w<2: queue.append((lane,x,w+1,path+'3'))


def auction(level):
    lots = [[R.randint(3,6),R.randint(-1,1),R.randint(1,5)] for _ in range(3+level)]
    budget = [11,12,17][level]
    goal = [3,5,7][level]
    best,solution = 0,''
    # A useful lot must sometimes be passed over. The best feasible hand
    # has enough profit to pay one inspection fee, including its cash cost.
    if not any(rival+1>=sale for _,rival,sale in lots): return
    if len({a for a,_,_ in lots})==1: return
    for take in product([True,False],repeat=len(lots)):
        cost = gain = 0
        path = ''
        for buy,(base,rival,sale) in zip(take,lots):
            path += str(rival+1 if buy else 3)
            if buy:
                cost += base+rival+1
                gain += sale-rival-1
        if cost<budget and gain>best: best,solution = gain,path
    if best in (goal+1,goal+2) and solution.count('3')<=len(lots)-2:
        return [lots,solution]


def routes(gates):
    at = R.randrange(20,25)
    path = [at]
    moves = []
    for j in range(7 if gates else 8):
        choices = [i for i in range(25) if i not in path and
                   ((abs(at%5-i%5)==abs(at//5-i//5)==1) if gates and j==3 else near(at,i))]
        if not choices: return
        nxt = R.choice(choices)
        moves.append(nxt-at)
        path.append(nxt)
        at = nxt
    if at >= 10 or len(set(moves))<3 or near(path[0],at): return
    blocked = R.sample([i for i in range(25) if i not in path],7)
    return [path,blocked]


def series(generator,level):
    result = []
    for _ in range(50000):
        item = generator(level)
        if item and item not in result and item[-1] not in [e[-1] for e in result]:
            result.append(item)
            if len(result)==SIZE: return result
    raise RuntimeError((generator,level,len(result)))


def make():
    source = ['extends RefCounted','','# Generated by tools/minigames/make_practice.py. Last string is a checked replay.',
              f'const SIZE := {SIZE}']
    for fn in (warehouse,chase,reef,auction,routes):
        data = [series(fn,level) for level in range(2 if fn==routes else 3)]
        source.append('const '+fn.__name__.upper()+' := [')
        for group in data:
            source.append('\t[')
            for item in group: source.append('\t\t'+json.dumps(item,separators=(',',':'))+',')
            source.append('\t],')
        source.append(']')
    source.append('const RHYTHMS := [')
    for count in [3,4,5]:
        patterns = [''.join('1' if i in x else '0' for i in range(8)) for x in combinations(range(8),count)]
        patterns = [s for s in patterns if '0000' not in s and '1111' not in s and s not in ('10101010','11010100','10110101')]
        source.append('\t'+json.dumps(R.sample(patterns,SIZE))+',')
    source.append(']')
    output = Path(__file__).resolve().parents[2]/'core/minigames/practice_pack.gd'
    output.write_text('\n'.join(source)+'\n')

if __name__ == '__main__': make()
