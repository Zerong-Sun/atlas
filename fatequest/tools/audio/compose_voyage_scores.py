"""Render the three original voyage scores and twelve final phrases. NumPy only."""
from pathlib import Path
import wave

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/audio/voyage/scores"
SR = 24000
TAU = 2 * np.pi

# Each phrase covers two bars. Numbers are semitones above the tonic.
# A dot is a rest. The second voice answers in the gaps.
LAKE = [
    "0 4 7 . 2 . . .", "7 . 9 7 4 . 2 .",
    "0 . 4 7 12 9 . .", "7 4 2 . 0 . . .",
    "9 . 12 14 16 . 14 .", "12 . 9 7 4 . . .",
    "0 4 7 . 2 . 4 .", "7 . 2 . 0 . . .",
]
SAND = [
    "7 . 4 0 . . . .", "7 . 4 0 . -3 0 .",
    "2 4 . 7 9 . . .", "7 . 4 2 0 . . .",
    "12 . 9 7 . 4 7 .", "9 7 . 4 . 2 . .",
    "7 . 4 0 . 7 4 .", "2 . . 0 . . . .",
]
TIDE = [
    "0 . 3 7 . 10 7 .", "5 . 3 . 0 . . .",
    "3 5 . 7 . 10 12 .", "10 7 . 5 . 3 . .",
    "0 . 3 7 . . . .", "12 . 15 12 10 7 . .",
    "5 . 7 10 . 7 5 .", "3 5 . 3 0 . . .",
]
# Arc, MIDI tonic, seconds per beat, tune, bass, melodic voice and pulse.
SCORES = [
    ("east6", 62, .75, LAKE, [0, 7, 9, 0, 4, 9, 7, 0], "silk", "bell"),
    ("inner6", 62, .82, SAND, [0, 0, -3, 0, 5, -3, 7, 0], "reed", "lute"),
    ("coast8", 60, .64, TIDE, [0, 5, 3, 7, 0, 3, 5, 0], "wood", "silk"),
]
# Roast cane / window / pier / knot. Drum / whistle / tracing / shoes.
# Net / footprints / correction / two signatures.
CODAS = [
    ("5ac", [7, 9, 12, 7, 4, 0]), ("5ad", [4, 7, 4, 2, 0, 12]),
    ("5bc", [0, 4, 7, None, 2, 0]), ("5bd", [7, 4, None, 2, 0, 0]),
    ("5ac", [0, 2, 4, 7, None, 12]), ("5ad", [7, None, 4, 0, 0, 0]),
    ("5bc", [0, 4, 7, 7, 4, 0]), ("5bd", [9, 7, 4, 2, 0, -12]),
    ("5aa", [0, 3, 5, None, 7, 0]), ("5ab", [0, 7, 3, 10, 7, 12]),
    ("5ba", [7, 5, 3, 5, 3, 0]), ("5bb", [3, 7, 10, 12, 7, 0]),
]


def voice(kind, hz, seconds):
    t = np.arange(int(seconds * SR)) / SR
    end = np.clip((t[-1] - t) / .13, 0, 1) ** 2
    phase = TAU * hz * t
    if kind == "drum":
        return np.sin(phase + 8 * (1 - np.exp(-42*t))) * np.exp(-12*t) * end
    if kind == "reed":
        phase += .19 * np.sin(TAU * 4.9*t) - 1.1 * (1 - np.exp(-28*t))
        v = np.sin(phase) + .17*np.sin(2*phase) + .12*np.sin(3*phase)
        return v * np.minimum(t / .105, 1) * np.exp(-.84*t) * end
    # Inharmonic upper partials on the struck voices, paired courses on the lute.
    modes, decay = {
        "bell": ([1, 2.01, 2.71, 4.08, 5.42], 1.65),
        "wood": ([1, 3.99, 9.19], 4.7),
        "silk": ([1, 2, 3.003, 4.008, 5.012, 6.02], 2.5),
        "lute": ([1, 1.004, 2, 3, 4.005], 2.05),
        "bass": ([1, 2, 3, 4], 1.15),
    }[kind]
    harmonics = sum(np.sin(phase*m) * np.exp(-decay*t*(1+.42*i)) / (1+i)**1.28
                    for i, m in enumerate(modes))
    return harmonics * np.minimum(t / (.026 if kind == "bass" else .005), 1) * end


class Mix:
    def __init__(self, root, beat, beats):
        self.root, self.beat = root, beat
        self.samples = np.zeros((round(beat * beats * SR), 2))

    def note(self, start, offset, instrument, gain, pan, length=2.4):
        hz = 440 * 2 ** ((self.root + offset - 69) / 12)
        y = voice(instrument, hz, length * self.beat)
        i = round(start * self.beat * SR)
        # Wrap tails into the first bar so loop playback preserves the decay.
        pos = np.arange(i, i+len(y)) % len(self.samples)
        self.samples[pos] += gain * y[:, None] * np.sqrt([1-pan, 1+pan])

    def master(self, loop):
        y = self.samples
        for delay, gain in [(.041, .16), (.089, .11), (.232, .08), (.367, .06), (.51, .04)]:
            y += gain * np.roll(y[:, ::-1], round(delay * SR), axis=0)
        if not loop:
            y[:480] *= np.linspace(0, 1, 480)[:, None]
            y[-7200:] *= np.linspace(1, 0, 7200)[:, None]
        y *= min(.74 / np.max(abs(y)), .102 / np.sqrt(np.mean(y**2)))
        return y

    def save(self, stem, loop):
        y = self.master(loop)
        with wave.open(str(OUT / (stem + ".wav")), "wb") as out:
            out.setparams((2, 2, SR, 0, "NONE", ""))
            out.writeframes(np.rint(y * 32767).astype("<i2").tobytes())


def render(index, name, root, beat, phrases, bass, lead, pulse):
    song = Mix(root, beat, 64)
    for bar, pattern in enumerate(phrases):
        base = bar * 8
        low = bass[bar] - 24
        for step, token in enumerate(pattern.split()):
            if token == ".":
                continue
            n = int(token)
            start = base + step
            song.note(start, n, lead, .52 if index != 1 else .32, -.18, 1.8 if index == 1 else 2.8)
            if bar in [1, 4, 6]:
                song.note(start + 1.5, n - 12, pulse, .18, .52)
        song.note(base, low, "bass", .47, 0, 5)
        song.note(base+4, low+7, "bass", .27, 0, 4)
        if index == 0:
            for j in [0, 2, 4, 6]:
                song.note(base+j+.5, low+12+(7 if j % 4 else 0), "silk", .23, -.48)
            song.note(base+6.5, 14 if bar % 2 == 0 else 12, pulse, .19, .41)
        elif index == 1:
            for j in [0, 3.5, 4, 6]:
                song.note(base+j, -19 if j in [0, 4] else -12, "drum", .36, -.27)
            for j in [1.5, 4.5, 5.5]:
                song.note(base+j, low+12, pulse, .28, .32)
        else:
            for j in [0, 1.5, 3, 4, 5.5, 7]:
                song.note(base+j, -24 if j in [0, 4] else -15, "drum", .28, .15)
                song.note(base+j+.25, low+(12 if j in [0, 4] else 19), pulse, .27, -.43)
            if bar in [2, 5, 7]:
                song.note(base+4.5, 12, "bell", .17, .51)
    song.save(name, True)
    for ix, (stage, notes) in enumerate(CODAS[4*index:4*index+4]):
        final = Mix(root, beat/2, 13)
        for j, n in enumerate(notes):
            if n is None:
                continue
            at = j + .35 + (.5 if j >= 3 and ix in (1, 3) else 0)
            final.note(at, n, lead if ix != 1 else pulse, .49, -.22, 4)
            if j in [0, 5]:
                final.note(at, -12, "bass", .4, .07, 5)
            if ix in [2, 3]:
                final.note(at + (1 if ix == 2 else .04), n-12, pulse, .33, .44, 3)
        final.save(name+"-"+stage, False)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    for number, score in enumerate(SCORES):
        render(number, *score)
