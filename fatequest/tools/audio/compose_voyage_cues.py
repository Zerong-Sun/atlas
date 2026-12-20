"""Render the three story motifs from oscillators and filtered noise. No samples."""
from pathlib import Path
import wave

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/audio/voyage"
SR = 24000
TAU = np.pi * 2


def time(duration):
    return np.arange(round(SR * duration)) / SR


def fade(t, attack, release):
    return np.sin(np.pi / 2 * np.minimum(1, np.minimum(t / attack, (t[-1] - t) / release))) ** 2


def wind(t, center, width, seed):
    bins = np.fft.rfftfreq(len(t), 1 / SR)
    spectrum = np.exp(-0.5 * ((bins - center) / width) ** 2)
    phase = np.random.default_rng(seed).uniform(0, TAU, len(bins))
    y = np.fft.irfft(spectrum * np.exp(1j * phase), len(t))
    return y / np.std(y)


def add(mix, start, sound, gain=1):
    offset = round(start * SR)
    mix[offset:offset + len(sound)] += sound * gain


def phrase(score, reed=False, ratio=1, seed=0):
    mix = np.zeros(round((max(start + dur for start, dur, _ in score) + .03) * SR))
    for i, (start, dur, note) in enumerate(score):
        t = time(dur)
        f = note * ratio * (1 - .037 * np.exp(-t * 39) + .004 * np.sin(TAU * (4.8 + .13 * seed) * t))
        ph = TAU * np.cumsum(f) / SR
        if reed:
            voice = np.sin(ph) + .135 * np.sin(2 * ph) + .057 * np.sin(3 * ph)
            voice += (.054 + .17 * np.exp(-32 * t)) * wind(t, 1840, 610, i + seed)
        else:
            # A closed-mouth vowel, with rounded attacks and breathing room.
            voice = sum(a * np.sin(n * ph) for n, a in enumerate([0, .84, .39, .13, .068, .04, .02]))
            voice += .016 * wind(t, 1050, 490, i + seed)
        add(mix, start, voice * fade(t, .048 if reed else .082, min(.165, dur * .43)), 1 - i * .05)
    return mix


def write(name, duration, parts, peak=.55):
    y = np.zeros_like(time(duration))
    for start, sound, gain in parts:
        add(y, start, sound, gain)
    # Short, diffuse reflections leave space for the running score.
    for delay, gain in [(.047, .105), (.079, .08), (.136, .06), (.201, .042)]:
        hop = round(delay * SR)
        y[hop:] += gain * y[:-hop]
    y *= fade(time(duration), .012, .105)
    y *= peak / np.max(abs(y))
    with wave.open(str(OUT / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, SR, 0, "NONE", ""))
        out.writeframes((y * 32767).astype("<i2").tobytes())


def lake():
    call = [(0, .37, 293.66), (.315, .32, 369.99), (.58, .47, 440), (.99, .68, 329.63)]
    lead = phrase(call)
    write("ninth_line", 2.05, [(.09, lead, 1)])
    answers = [(1.69 + .055 * i, phrase(call, ratio=r, seed=i + 3), .26)
               for i, r in enumerate([.5, .991, 1.008])]
    write("across_water", 3.88, [(.08, lead, 1), *answers])


def desert():
    motif = [(0, .45, 880), (.4, .255, 739.99), (.655, .66, 587.33)]
    whistle = phrase(motif, reed=True)
    write("reed", 1.69, [(.08, whistle, 1)], .38)
    write("caravan_tail", 3.19, [(.06, whistle, 1), (1.47, phrase(motif, True, .994, 7), .4)], .38)
    group = [(.08 + i * .033, phrase(motif, ratio=r, seed=i), .45)
             for i, r in enumerate([.25, .496, .503])]
    write("last_verse", 2.63, [*group, (1.32, phrase([(0, .89, 293.66)]), .82)])


def channel():
    t = time(2.25)
    wash = (.37 * wind(t, 320, 102, 6) + .1 * wind(t, 970, 390, 7))
    wash *= fade(t, .23, .66) * (.6 + .34 * np.cos(7 * t))
    for i in range(12):
        b = time(.118)
        bubble = np.sin(TAU * ((370 + 163 * (i % 5)) * b + 1130 * b**2))
        add(wash, .18 + .153 * i + .04 * np.sin(i), bubble * fade(b, .009, .1), .26)
    write("still_water", 2.56, [(.04, wash, 1)], .25)
    s = time(1.12)
    scrape = (wind(s, 520, 370, 14) + .48 * wind(s, 2600, 735, 8))
    scrape *= fade(s, .12, .44) * (.7 + .27 * np.sin(71 * s + 53 * s**2))
    write("hull", 2.56, [(0, wash, 1), (.29, scrape, 1)], .63)
    w = time(.7)
    wood = sum(np.sin(TAU * f * w) for f in [105, 171, 369, 470])
    wood *= np.exp(-w * 10) * fade(w, .005, .28)
    write("mooring", 2.65, [(0, wash, 1), (.23, wood, .93), (.63, wood, .37), (1.2, scrape, .14)], .62)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    lake()
    desert()
    channel()
