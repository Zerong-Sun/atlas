"""Render circular city arrangements from original takes, never from game clips.

Use the same build/recitals inputs and dependencies as render_recitals.py,
plus the four sources in city_music.json. Each segment gives the centres of
the entry and exit transitions and the full incoming overlap, in seconds.
Run without arguments for all cities, or pass individual city IDs.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np

from render_recitals import BOOK, FF, IN, ROOT, check_source, measure, room

RATE = 44100
OUT = ROOT / "assets/audio/cities"
PLAN = json.loads(Path(__file__).with_name("city_music.json").read_text(encoding="utf8"))
SOURCES = {**BOOK["sources"], **PLAN["sources"]}
FF_ARGS = [FF, "-hide_banner", "-nostats", "-xerror"]
PCM = ["-ar", str(RATE), "-ac", "2", "-f", "f32le"]


def circular_edit(samples, segments):
    spans = [(round(a * RATE), round(b * RATE), round(width * RATE / 2))
             for a, b, width in segments]
    result = np.empty((sum(b - a for a, b, _ in spans), 2), dtype="<f4")
    pos = 0
    for i, (start, end, half) in enumerate(spans):
        prev = spans[i - 1][1]
        following = spans[(i + 1) % len(spans)][2]
        if not 0 <= start - half < start + half < end - following < end + following <= len(samples):
            raise ValueError(f"Invalid splice handles at segment {i}")
        # Overlap the last phrase into the first just like any internal join.
        phase = np.linspace(0, np.pi / 2, half * 2, dtype=np.float32)[:, None]
        result[pos:pos+2*half] = (samples[prev-half:prev+half] * np.cos(phase)
                                 + samples[start-half:start+half] * np.sin(phase))
        pos += 2 * half
        body = samples[start+half:end-following]
        result[pos:pos+len(body)] = body
        pos += len(body)
    # Put the codec boundary inside uninterrupted sound, at a gentle zero crossing.
    window = result[3*RATE:4*RATE]
    cost = np.abs(window[1:]) + 2 * np.abs(np.diff(window, axis=0))
    cut = 3 * RATE + 1 + int(np.argmin(cost.max(axis=1)))
    loop = np.roll(result, -cut, axis=0)
    # A two-millisecond taper protects the join from Vorbis block-edge error.
    ramp = np.sin(np.linspace(0, np.pi / 2, round(RATE * 0.002)))[:, None]
    loop[:len(ramp)] *= ramp
    loop[-len(ramp):] *= ramp[::-1]
    return loop


def render(city, arrangement, temp):
    key = arrangement["recording"]
    src = SOURCES[key]
    check_source(src)
    kind = src["kind"]
    args = FF_ARGS + ["-i", str(IN / src["file"]), "-vn"]
    if kind == "voice" or key == "santur":
        args = room(args, temp / "room.f32", 0.58 if kind == "voice" else 0.28)
    eq = {"bright": -5, "wind": -4, "voice": -2}.get(kind, -1.5)
    filters = ("aresample=44100,asetpts=N/SR/TB,aformat=channel_layouts=stereo,highpass=f=72,"
               f"equalizer=f=3100:t=q:w=0.82:g={eq},lowpass=f={src['lowpass']}")
    raw = subprocess.check_output(args + ["-v", "error", "-af", filters] + PCM + ["-"])
    take = circular_edit(np.frombuffer(raw, dtype="<f4").reshape(-1, 2), arrangement["segments"])
    del raw
    path = temp / "loop.f32"
    take.tofile(path)
    args = FF_ARGS + PCM + ["-i", str(path)]
    level, peak, _ = measure(args, "anull")
    target = {"bright": -27.5, "wind": -28, "voice": -31}.get(kind, -26.5)
    gain = min(target - level, -5 - peak)
    output = temp / (city + ".ogg")
    metadata = [arg for field in ("title", "artist", "license", "source")
                for arg in ("-metadata", field + "=" + src[field])]
    subprocess.run(args + ["-v", "error", "-af", f"volume={gain:.2f}dB"] + metadata +
                   ["-c:a", "libvorbis", "-q:a", "4", "-y", str(output)], check=True)
    args = FF_ARGS + ["-i", str(output)]
    level, peak, span = measure(args, "anull")
    decoded = subprocess.check_output(args + ["-v", "error"] + PCM + ["-"])
    audio = np.frombuffer(decoded, dtype="<f4").reshape(-1, 2)
    jump = np.max(np.abs(audio[0] - audio[-1]))
    print(f"{city} {len(audio)/RATE:.2f}s {level} LUFS {peak} dBTP {span} LU "
          f"wrap {20*np.log10(max(jump, 1e-9)):.1f} dBFS", flush=True)
    if abs(len(audio) - len(take)) > 256 or not (-36 < level < -23 and peak < -3 and jump < 0.01):
        raise ValueError(f"Check encoded mix or seam: {city}")
    output.replace(OUT / output.name)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / "build") as work:
        for name in sys.argv[1:] or PLAN["cities"]:
            render(name, PLAN["cities"][name], Path(work))
