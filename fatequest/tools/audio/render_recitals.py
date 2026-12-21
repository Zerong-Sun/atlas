"""Edit recorded phrases for FateQuest. Requires NumPy and ffmpeg 7 with libvorbis.
Put licensed originals listed in recitals.json in build/recitals before running.
For earlier samples see samples/<instrument>/PERFORMANCES.json for extraction.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
IN = ROOT / "build/recitals"
OUT = ROOT / "assets/audio/recitals"
FF = os.getenv("FFMPEG", "ffmpeg")
BOOK = json.loads(Path(__file__).with_name("recitals.json").read_text(encoding="utf8"))


def check_source(source):
    path = IN / source["file"]
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(block)
    if digest.hexdigest() != source["sha256"]:
        raise ValueError(f"Different or incomplete recording: {path}")


def measure(args, filters):
    proc = subprocess.run(args + ["-af", filters + ",ebur128=peak=true:framelog=verbose",
                                  "-f", "null", "-"], capture_output=True, check=True)
    summary = proc.stderr.decode(errors="replace").split("Summary:")[-1]
    return tuple(float(re.search(pattern, summary)[1]) for pattern in
                 (r"I:\s+([-\d.]+) LUFS", r"Peak:\s+([-\d.]+) dBFS", r"LRA:\s+([\d.]+) LU"))


def room(args, path, wet):
    """Diffuse reflections behind the close microphones, without a repeating echo."""
    raw = subprocess.check_output(args + ["-v", "error", "-ar", "44100", "-ac", "2", "-f", "f32le", "-"])
    samples = np.frombuffer(raw, dtype="<f4").reshape(-1, 2)
    rng = np.random.default_rng(155)
    block = 65536
    t = np.arange(block) / 44100
    envelope = (1 - np.exp(-t * 160)) * np.exp(-t * 5)
    ir = rng.normal(size=(block, 2)) * envelope[:, None]
    ir[:900] = 0
    ir = (ir + np.roll(ir, 1, axis=0) + np.roll(ir, 2, axis=0)) / 3
    kernel = np.fft.rfft(ir, n=2*block, axis=0)
    reflections = np.zeros((len(samples) + 2*block, 2))
    for i in range(0, len(samples), block):
        spectrum = np.fft.rfft(samples[i:i+block], n=2*block, axis=0)
        reflections[i:i+2*block] += np.fft.irfft(spectrum * kernel, axis=0)
    reflections = reflections[:len(samples)]
    gain = wet * np.linalg.norm(samples) / max(np.linalg.norm(reflections), 1e-6)
    (samples + reflections * gain).astype("<f4").tofile(path)
    return [FF, "-hide_banner", "-nostats", "-xerror", "-f", "f32le",
            "-ar", "44100", "-ac", "2", "-i", str(path)]


def render(name, clip, temp):
    src = BOOK["sources"][clip["recording"]]
    kind = src["kind"]
    length = clip["end"] - clip["start"]
    args = [FF, "-hide_banner", "-nostats", "-xerror", "-ss", str(clip["start"]),
            "-t", str(length), "-i", str(IN / src["file"]), "-vn", "-map_metadata", "-1"]
    if kind == "voice" or clip["recording"] == "santur":
        args = room(args, temp / "room.f32", 0.68 if kind == "voice" else 0.28)
    # Remove rumble, soften mallet transients, leave breathing and tempo intact.
    eq = {"bright": -5, "wind": -4, "voice": -2}.get(kind, -1.5)
    fade = 4.5 if kind == "voice" else 2.8
    filters = (f"aresample=44100,asetpts=N/SR/TB,atrim=duration={length},aformat=channel_layouts=stereo,highpass=f=72,"
               f"equalizer=f=3100:t=q:w=0.82:g={eq},lowpass=f={src['lowpass']},"
               f"afade=t=in:d={fade}:curve=hsin,afade=t=out:st={length-4}:d=4:curve=hsin")
    loudness, peak, _ = measure(args, filters)
    target = {"bright": -25, "wind": -27, "voice": -30}.get(kind, -24)
    # A single gain for the whole take. No beat grid, compressor or automatic riding.
    gain = min(target - loudness, -5 - peak)
    rest = 8 if kind == "voice" else 3
    output = OUT / (name + ".ogg")
    subprocess.run(args + ["-v", "error", "-af", f"{filters},volume={gain:.2f}dB,apad=pad_dur={rest}",
                           "-metadata", "title=" + src["title"], "-metadata", "artist=" + src["artist"],
                           "-metadata", "license=" + src["license"], "-metadata", "source=" + src["source"],
                           "-c:a", "libvorbis", "-q:a", "4", "-y", str(output)], check=True)
    level, true_peak, span = measure([FF, "-hide_banner", "-nostats", "-xerror", "-i", str(output)], "anull")
    if not (-36 < level < -22 and true_peak < -3):
        raise ValueError(f"Check mix: {name} {level} LUFS {true_peak} dBTP")
    print(f"{name} {length+rest:.1f}s {level} LUFS {true_peak} dBTP {span} LU", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or BOOK["clips"]
    for key in {BOOK["clips"][name]["recording"] for name in names}:
        check_source(BOOK["sources"][key])
    with tempfile.TemporaryDirectory() as work:
        for name in names:
            render(name, BOOK["clips"][name], Path(work))
