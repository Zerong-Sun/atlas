"""Render short original interface Foley. Run with Python 3 and NumPy."""
from pathlib import Path
import wave

import numpy as np

OUT = Path(__file__).resolve().parents[1] / "assets/audio/navigation"
RATE = 32000


class Sound:
    def __init__(self, name, ms, seed):
        self.name = name
        self.track = np.zeros(round(ms * RATE / 1000))
        self.rng = np.random.default_rng(seed)

    def add(self, ms, data):
        start = round(ms * RATE / 1000)
        out = self.track[start:start+len(data)]
        out += data[:len(out)]

    def rub(self, ms, length, lo, hi, gain, grain=0.5):
        # Uneven friction on a flexible surface, with short fibres catching.
        n = round(RATE * length / 1000)
        f = np.fft.rfftfreq(n, 1/RATE)
        shape = (1 - np.exp(-(f/lo)**4)) * np.exp(-(f/hi)**2)
        noise = np.fft.irfft(np.fft.rfft(self.rng.normal(size=n))*shape, n)
        x = np.linspace(0, 1, n)
        knots = np.linspace(0, 1, max(5, round(length / 2.4)))
        drag = np.interp(x, knots, self.rng.uniform(1-grain, 1+grain, len(knots)))
        env = np.sin(np.pi*x)**1.15 * (1.5-x) * drag
        self.add(ms, noise / np.std(noise) * env * gain)

    def tap(self, ms, freq, decay, gain, metal=False):
        # Inharmonic modes of wood or brass. The high modes decay first.
        t = np.arange(round(RATE * decay * .006))/RATE
        modes = (1, 1.59, 2.38, 3.67) if metal else (1, 2.18, 3.42, 4.8)
        for i, ratio in enumerate(modes):
            if freq*ratio > RATE*.45:
                continue
            phase = 2*np.pi*freq*ratio*(t + (0 if metal else .0006*(1-np.exp(-t*320))))
            env = np.minimum(1, t*1900)*np.exp(-1000*t*(1+i*.5)/decay)
            self.add(ms, np.sin(phase)*env*gain/(1+i*.8))
        self.rub(ms, 6, 600, 7500 if metal else 3400, gain*.19)

    def paper(self, ms, length, gain, thick=False):
        self.rub(ms, length, 210 if thick else 750, 2600 if thick else 5900, gain, .85)
        for _ in range(round(length/5)):
            at = self.rng.uniform(.04, .93)
            self.rub(ms + length*at, self.rng.uniform(2, 10), 600, 4800,
                     gain * self.rng.uniform(.25, 1.6) * np.sin(at*np.pi))

    def save(self, rms=.039):
        data = self.track
        data[-320:] *= np.linspace(1, 0, 320)
        data *= min(rms / np.std(data), .29 / np.max(np.abs(data)))
        pcm = np.rint(data*32767).astype('<i2')
        with wave.open(str(OUT / (self.name + '.wav')), 'wb') as out:
            out.setparams((1, 2, RATE, 0, 'NONE', 'NONE'))
            out.writeframes(pcm.tobytes())
        print(f"{self.name:12} {len(data)*1000/RATE:4.0f} ms  RMS {20*np.log10(np.std(data)):5.1f} dBFS")


# Soft leather flap, released buckle and the cloth inside.
s = Sound('bag', 170, 1)
s.tap(0, 230, 14, .8)
s.rub(0, 99, 130, 1350, .44, .8)
s.tap(21, 1560, 18, .39, True)
s.tap(34, 2210, 12, .21, True)
s.rub(59, 102, 280, 1920, .22)
s.save()

# A map has two stiff creases and a wooden roller landing on the desk.
s = Sound('map', 198, 2)
s.paper(0, 67, .33, True)
s.paper(28, 123, .35)
s.tap(56, 410, 12, .36)
s.tap(123, 168, 16, .76)
s.tap(132, 300, 10, .33)
s.save()

s = Sound('market', 166, 3)
s.tap(0, 530, 13, .52)
s.tap(7, 1960, 23, .39, True)
s.rub(10, 54, 360, 2500, .11)
s.tap(49, 1395, 25, .48, True)
s.tap(62, 2850, 16, .19, True)
s.save(.033)

s = Sound('party', 180, 4)
for at, freq in [(0, 185), (78, 244)]:
    s.tap(at, freq, 14, .58)
    s.rub(at+4, 68, 110, 1400, .24)
    s.rub(at+19, 31, 620, 3800, .12)
s.save()

s = Sound('book', 169, 5)
s.tap(0, 161, 19, .8)
for at, size in [(6, 53), (30, 72), (65, 94)]:
    s.paper(at, size, .22)
s.save()

s = Sound('codex', 141, 6)
s.paper(0, 107, .28, True)
s.tap(42, 730, 12, .44)
s.tap(78, 930, 11, .28)
s.save()

s = Sound('journal', 123, 7)
for at, size in [(0, 34), (29, 26), (52, 58)]:
    s.rub(at, size, 1400, 6200, .3, .7)
    s.tap(at, 590, 6, .2)
s.save(.029)

s = Sound('settings', 85, 8)
s.tap(0, 465, 10, .58)
s.tap(19, 680, 10, .38)
s.save(.032)

s = Sound('seal', 135, 9)
s.tap(0, 190, 19, .89)
s.rub(0, 56, 120, 2400, .2)
s.tap(41, 320, 15, .41)
s.save()

s = Sound('pin', 97, 10)
s.tap(0, 760, 14, .58)
s.tap(7, 370, 11, .42)
s.rub(7, 58, 230, 2200, .13)
s.save(.033)

s = Sound('route', 141, 11)
s.rub(0, 77, 310, 1720, .24)
s.tap(6, 315, 11, .42)
s.tap(50, 487, 13, .72)
s.save()

s = Sound('annex', 182, 12)
for at, pitch in [(0, 780), (31, 1060), (58, 910)]:
    s.tap(at, pitch, 22, .56, True)
s.save(.03)

s = Sound('leaf', 81, 13)
s.paper(0, 78, .34)
s.save(.025)

s = Sound('cloth', 84, 14)
s.rub(0, 81, 165, 1600, .31)
s.tap(9, 310, 10, .3)
s.save(.028)
