"""Render original modal plucked-string loops and wood/bone impacts. No samples."""
from array import array
from math import cos, sin, exp, tau
from pathlib import Path
from random import Random
from wave import open as wav_open

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'audio' / 'minigames'
RATE = 22050
rng = Random(171)

def save(name, buf):
    peak = max(map(abs, buf))
    with wav_open(str(OUT / (name+'.wav')), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'NONE'))
        out.writeframes(array('h', (round(22000*x/peak) for x in buf)).tobytes())

def strike(buf, at, note, gain, decay, noise=0):
    pitch = 440 * 2**((note-69)/12)
    for i in range(int(RATE * 6 * decay)):
        t = i/RATE
        phase = tau*pitch*t
        tone = sin(phase) + .33*sin(2.003*phase) + .18*sin(3.012*phase)
        tone += noise*(rng.random()-.5)*exp(-t*120)
        buf[(round(at*RATE)+i)%len(buf)] += gain*tone*min(t*500,1)*exp(-t/decay)

for name, beat, bass, melody in [
    ('quay',.36,[50,45,47,43], [74,76,78,81,83,81,78,76,74,69,71,74,76,71,69,66]),
    ('reading',.6,[50,46,48,45], [69,76,77,74,72,69,70,77,76,72,67,64,69,70,73,76]),
    ('venice',.42,[48,43,45,41], [72,76,79,81,79,74,71,67,69,72,76,79,77,76,74,71]),
    ('ormus',.4,[50,48,46,45], [74,75,78,81,79,78,75,72,70,74,75,78,79,75,74,69]),
    ('zayton',.38,[45,40,42,38], [69,73,76,78,81,76,73,71,69,66,71,73,76,73,71,66])]:
    buf = [0.] * round(32*beat*RATE)
    for bar, base in enumerate(bass):
        for step, offset in [(0,0),(3,7),(6,12)]:
            strike(buf, (8*bar+step)*beat, base+offset, .44, .36)
        for j, step in enumerate([0,2,3,5]):
            strike(buf, (8*bar+step)*beat, melody[bar*4+j], [.6,.31,.38,.5][j], .27)
        if name != 'reading':
            for step in [0,3,4,6]:
                strike(buf,(8*bar+step)*beat, 38+step, .22, .046, 2)
    save(name,buf)
for name, hits in [('cast', [0,.055,.13,.16,.25]),('slide',[0,.07])]:
    buf = [0.]*round(.48*RATE)
    for j, at in enumerate(hits):
        strike(buf,at,rng.randrange(75,89) if name=='cast' else 50,1-.12*j,.024,3)
    save(name,buf)

# Local jobs. Two alternating phrases, written for this game. On the quay
# the caller and the player's independent hits replace a continuous backing.
for name, beat, bass, motif in [
    ('chase', .24, 45, [69, 72, 71, 69, 64, 67, 69, 76]),
    ('bid', .39, 43, [67, 68, 71, 72, 74, 71, 68, 67]),
    ('reef', .53, 48, [67, 72, 74, 76, 79, 76, 74, 69]),
    ('tile', .34, 50, [74, 78, 81, 78, 75, 78, 74, 69]),
    ('jade', .48, 45, [69, 72, 74, 79, 76, 74, 72, 67]),
    ('echo', .36, 50, [74, 76, 78, 81, 78, 76, 74, 69]),
]:
    buf = [0.] * round(32*beat*RATE)
    for bar in range(4):
        strike(buf, 8*bar*beat, bass+[0,5,7,0][bar], .62, .42)
        for i in range(4):
            t = 8*bar+2*i+(i%2)*.25
            strike(buf, t*beat, motif[(i+bar*3)%8], .48 if i==0 else .32, beat*.8)
        for step in ([0,2,3,6] if name=='chase' else [0,5]):
            strike(buf, (8*bar+step)*beat, 40, .29, .055, 2)
    save(name,buf)
for name, note, decay in [('call',74,.12),('clap',57,.06),('tick',86,.022),('glaze',81,.11)]:
    buf = [0.]*round(.45*RATE)
    strike(buf,0,note,.68,decay, 4 if name=='clap' else 1.2)
    save(name,buf)
