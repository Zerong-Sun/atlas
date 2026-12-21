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

# Lesson themes. Each melody spans two phrases, then answers over a moving
# bass. Periods are in half beats, negative degrees are deliberate rests.
LESSONS = [
    # method, pulse, tonic, mode, timbre, phrase
    ('iching', .55, 50, 'pent', 'silk', '0243 102- 3102 41-0'),
    ('liuyao', .40, 48, 'pent', 'reed', '3041 324- 5320 31-0'),
    ('meihua', .46, 53, 'pent', 'bell', '5432 352- 0132 45-3'),
    ('qimen', .33, 45, 'pent', 'wire', '0310 4312 3054 310-'),
    ('bazi', .48, 48, 'pent', 'silk', '0421 320- 3245 42-0'),
    ('bazi-relationship', .43, 50, 'pent', 'reed', '2513 420- 1342 3502'),
    ('ziwei', .51, 55, 'pent', 'bell', '1523 5-42 3124 2-10'),
    ('fengshui', .53, 45, 'pent', 'reed', '0232 10-1 3235 24-3'),
    ('palmistry', .58, 50, 'pent', 'silk', '2412 01-3 5243 120-'),
    ('xiangmian', .47, 53, 'pent', 'wire', '1345 31-2 0542 3-21'),
    ('jiaobei', .36, 48, 'pent', 'wire', '302- 3021 541- 3100'),
    ('lot', .30, 50, 'pent', 'bell', '0213 0245 4352 301-'),
    ('geomancy', .48, 45, 'hijaz', 'wire', '0143 214- 0543 21-0'),
    ('numerology', .39, 50, 'dorian', 'bell', '0314 205- 5263 4210'),
    ('western', .55, 48, 'dorian', 'wire', '0465 32-0 1435 620-'),
    ('vedic', .49, 45, 'bhairav', 'reed', '0145 6432 1342 10-4'),
    ('astrodice', .35, 50, 'hijaz', 'bell', '5321 40-3 2465 4310'),
    ('runes', .57, 43, 'dorian', 'wire', '040- 2354 020- 4654'),
    ('dream', .61, 46, 'hijaz', 'reed', '534- 21-0 323- 145-'),
    ('scrying', .59, 48, 'dorian', 'bell', '412- 356- 324- 201-'),
    ('lenormand', .41, 53, 'dorian', 'silk', '0234 531- 0246 54-3'),
    ('oracle', .56, 50, 'dorian', 'reed', '530- 2432 304- 62-5'),
    ('coffee', .43, 48, 'hijaz', 'silk', '0231 0432 1654 310-'),
]
MODES = {'pent': [0, 2, 4, 7, 9, 12], 'dorian': [0, 2, 3, 5, 7, 9, 10],
         'hijaz': [0, 1, 4, 5, 7, 8, 10], 'bhairav': [0, 1, 4, 5, 7, 8, 11]}

def voice(buf, at, note, gain, instrument):
    pitch = tau * 440 * 2**((note-69)/12)
    sustain = instrument == 'reed'
    attack = .092 if sustain else .007
    decay = {'silk': .39, 'wire': .24, 'bell': .63, 'reed': .46}[instrument]
    partial, fifth = {'silk': (2.0, .13), 'wire': (2.011, .37),
                      'reed': (2.0, .045), 'bell': (2.71, .09)}[instrument]
    for i in range(round(RATE*decay*6)):
        t = i/RATE
        phase = pitch*t + (.13*sin(31*t) if sustain else 0)
        wave = sin(phase)+.22*sin(partial*phase)+fifth*sin(3.02*phase)
        buf[(round(at*RATE)+i)%len(buf)] += wave*gain*min(1, t/attack)*exp(-t/decay)

for name, pulse, tonic, mode, timbre, phrase in LESSONS:
    buf = [0.] * round(48*pulse*RATE)
    scale = MODES[mode]
    steps = {'reed': (0, 2, 3, 5), 'silk': (0, 1, 3, 4.5),
             'wire': (0, 1.5, 3, 4), 'bell': (0, 2.5, 3, 5)}[timbre]
    for bar in range(8):
        base = tonic + [0, 7, 5, 0, 0, 5, 7, 0][bar]
        strike(buf, bar*6*pulse, base, .29, .68)
        strike(buf, (bar*6+3)*pulse, base+7, .15, .40)
        for i, degree in enumerate(phrase.split()[bar%4]):
            if degree == '-':
                continue
            note = scale[int(degree)]
            if 4 <= bar < 7:
                note = scale[(int(degree)+bar-3)%len(scale)]
            voice(buf, (bar*6+steps[i])*pulse, tonic+12+note, .42 if i==0 else .29, timbre)
        if bar in [1, 5, 6]:
            strike(buf, (6*bar+5.5)*pulse, base+12, .15, .22)
    save(name, buf)
