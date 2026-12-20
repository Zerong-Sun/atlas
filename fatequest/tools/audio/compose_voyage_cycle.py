"""Render the remaining 33 voyages and six place cues. Requires NumPy and soundfile."""
from pathlib import Path
import soundfile as sf
from compose_voyage_scores import Mix, OUT, SR

# Scale degrees 1..9, four two-bar phrases and a separate bass line.
SCALES = dict(P=[0,2,4,7,9,12,14,16,19], H=[0,1,4,5,7,8,10,12,13],
              D=[0,2,3,5,7,9,10,12,14], M=[0,2,3,5,7,8,10,12,14],
              I=[0,2,4,5,7,9,11,12,14])
# Entries are beat offsets. Rests in "late" leave room for a missed reply.
PULSES = dict(ride=[0,1.5,2,4,5.5,6], drift=[0,4.5], sway=[0,2.5,4,6.5],
              oars=[0,1.5,3,4,5.5,7], tick=[0,2,4,6], late=[0,2.5,3.5,4,6.5])
PARTS = Path(__file__).with_name("voyage_parts.txt")


def save(mix, name, loop):
    samples = mix.master(loop)
    sf.write(OUT / (name + ".ogg"), samples, SR, format="OGG", subtype="VORBIS")


def arrange(name, tonic, tempo, mode, lead, reply, rhythm, a, b, c, d, bass):
    root, beat = int(tonic), 60 / int(tempo)
    assert all(len(s) == 8 for s in (a, b, c, d, bass)), name
    scale = SCALES[mode]
    def degree(token):
        return scale[int(token) - 1]

    track = Mix(root, beat, 64)
    for bar, part in enumerate((a, b, a, d, c, b, c, d)):
        start = bar * 8
        low = degree(bass[bar]) - 24
        track.note(start, low, "bass", .44, .04, 5)
        track.note(start + 4, low + 7, "bass", .26, .08, 4)
        for j, token in enumerate(part):
            if token == ".":
                continue
            n = degree(token)
            voice = reply if bar in (2, 5) else lead
            track.note(start+j, n, voice, .32 if voice == "reed" else .48, -.22,
                       1.85 if voice == "reed" else 2.7)
            if bar in (3, 6) and j < 6:
                track.note(start+j+1.5, n-12, reply, .16, .48, 2.5)
        for i, hit in enumerate(PULSES[rhythm]):
            if rhythm in ("ride", "oars", "late"):
                track.note(start+hit, -22 if hit in (0,4) else -14, "drum", .3, -.1)
            track.note(start+hit+.5, low+12+(7 if i%2 else 0), reply, .15, .42, 2)
    save(track, name, True)
    if name.endswith(("-town", "-road")):
        return
    # First choice recalls A or C. Fourth-city choice sets the instrument,
    # the answering voice and the final register.
    ends = ("aa", "ab", "ba", "bb") if name.startswith("coast") else ("ac", "ad", "bc", "bd")
    for i, end in enumerate(ends):
        final = Mix(root, beat/2, 14)
        part = (a, a, c, c)[i]
        for j, token in enumerate(part):
            if token != ".":
                n = degree(token)
                final.note(j+.2, n, reply if i%2 else lead, .44, -.2, 3)
                if i >= 2:
                    final.note(j+.95, n-12, lead, .21, .42, 3)
        final.note(.2, degree(bass[i])-24, "bass", .49, .1, 6)
        final.note(8.2, (7, 2, 5, 7)[i], reply, .35, .32, 3)
        final.note(9.7 if i%2 else 9.2, (0, 12, -12, 0)[i], lead, .45, -.2, 3.9)
        save(final, name + "-5" + end, False)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    for line in PARTS.read_text().splitlines():
        if line and not line.startswith("#"):
            arrange(*line.split())
            print(line.split()[0], flush=True)
