"""Original 24-second pentatonic studies. A synthetic wordless voice answers the lute."""
from pathlib import Path
import wave
import numpy as np
rate=32000
dst=Path(__file__).resolve().parents[3]/'assets/zayton'
rng=np.random.default_rng(321)
tau=np.pi*2
def add(start,pcm):
    i=int(start*rate)
    k=min(len(pcm),len(mix)-i)
    if k>0:mix[i:i+k]+=pcm[:k]

def pluck(on,note,gain):
    t=np.arange(rate*3)/rate
    f=220*2**(note/12)
    a=sum(np.sin(tau*f*h*t*(1+h*h*.000032))*np.exp(-t*(1.67+h*.43))*np.sin(.68*h)/h**.84 for h in range(1,12))
    add(on,gain*(a+.035*rng.standard_normal(len(t))*np.exp(-t*60))*np.minimum(1,t*400))

def voice(on,note,duration,vowel,prev):
    t=np.arange(int(rate*duration))/rate
    pitch=220*2**((note+(prev-note)*np.exp(-t*20)+.145*np.sin(5.25*tau*t)*np.minimum(1,t*3)-.4*np.exp((t-duration)*10))/12)
    phase=tau*np.cumsum(pitch)/rate
    formants=[(690,1210,2770),(380,900,2600),(510,1720,2450)][vowel]
    a=0
    for h in range(1,17):
        gain=.18/h+sum(w*np.exp(-((pitch*h-F)/band)**2) for F,band,w in zip(formants,[150,180,270],[.52,.25,.085]))
        a+=gain*np.sin(h*phase+.1*h)
    env=np.minimum(1,t/.086)*np.minimum(1,(duration-t)/.125)
    add(on,(a+.008*rng.standard_normal(len(t)))*env*.39)
for song in (False,True):
    mix=np.zeros(24*rate)
    notes=[0,3,5,7,10,7,5,3,0,5,7,10,12,10,7,5,3,0,3,5,7,12,10,7,5,3,0,-2,0,3,5,0]
    for i,n in enumerate(notes):
        on=i*.75
        pluck(on,n-12 if song else n,.42 if song else .52)
        if not song or i%4==3:
            pluck(on+.375,notes[(i+1)%32]+(0 if song else 12),.22)
        if i%2==0:pluck(on-.0,(-12,-17,-19,-17)[i//2%4],.37)
        if not song:
            t=np.arange(int(rate*.31))/rate
            add(on,.16*np.exp(-t*20)*np.sin(tau*(84*t-.8*np.exp(-30*t))))
            if i%4==2:
                for j in range(1,5):pluck(on+j*.083,n+12,.12)
    if song:
        prev=3
        for i,n in enumerate([3,5,7,10,7,5,3,3,5,7,10,12,10,7,5,3,0,3,5,7,5,3,0,0]):
            if i%6==5:continue
            voice(i*.75+i//6*1.5+.36,n,1.39 if i%6==4 else .79,i%3,prev)
            prev=n
    for k,gain in [(1311,.16),(2065,.11),(3293,.094),(5119,.061),(8102,.04)]:
        mix[k:]+=gain*mix[:-k]
    mix[-16000:]*=np.linspace(1,0,16000)
    with wave.open(str(dst/('ballad.wav' if song else 'sleeves.wav')),'wb') as f:
        f.setparams((1,2,rate,0,'NONE','not compressed'))
        f.writeframes(np.int16(mix/np.max(abs(mix))*24000).tobytes())
