"""Build the two OFL typefaces from the four upstream TTFs. See docs/TYPE.md."""
from argparse import ArgumentParser
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
import json

from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.filterPen import DecomposingFilterPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables.otTables import Ligature
from fontTools.varLib.instancer import instantiateVariableFont

from far_roads_lettering import BRUSH, CAPS, LINK, LONG_EXIT, SIGNS

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/fonts"
FILES = {
    "almendra": ("Almendra-Regular.ttf", "b127a6121209353b53da9ce73bf9d350f74190d8384c28ede179e4fb9440f946"),
    "mashanzheng": ("MaShanZheng-Regular.ttf", "6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb"),
    "wenkai": ("LXGWWenKai-Regular.ttf", "2d73eea94ad808999d90c0000c239a84a33b09d4bc6ab6c5b8bbf1eda8a7fc8b"),
    "alegreya": ("Alegreya[wght].ttf", "ba5564634b93a8f8ba57b48cd4f1ae7417d2b4656fbac779028679b00de3cf12"),
}


def source(folder, key):
    filename, digest = FILES[key]
    file = folder / filename
    if sha256(file.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Unexpected font version: {filename}")
    font = TTFont(file, recalcTimestamp=False)
    assert font["head"].unitsPerEm == 1000
    return font


def repertoire():
    # Cover player text and hard-coded strings, including help and symbols.
    chars = set()
    for locale in ("zh", "en"):
        data = json.loads((ROOT / f"content/i18n/{locale}.json").read_text())
        for text in data.values():
            chars.update(text)
    for script in (ROOT / "game").rglob("*.gd"):
        chars.update(script.read_text())
    # Leave room for new dialogue, names, mixed European place names and lists.
    for lead in range(0xB0, 0xF8):
        for trail in range(0xA1, 0xFF):
            chars.update(bytes([lead, trail]).decode("gb2312", "ignore"))
    for lo, hi in [(0x20, 0x7F), (0xA1, 0x180), (0x2460, 0x2474)]:
        chars.update(chr(cp) for cp in range(lo, hi))
    return {ord(c) for c in chars if c.isprintable()} | {0x3000}


def trace(pen, path):
    parse_path(path, TransformPen(Cu2QuPen(pen, 0.65), (1, 0, 0, -1, 0, 845)))


def put(font, name, pen, advance):
    glyph = pen.glyph()
    glyph.recalcBounds(font["glyf"])
    font["glyf"][name] = glyph
    font["hmtx"][name] = (round(advance), getattr(glyph, "xMin", 0))


def ligatures(font):
    # Overlap only the exit and entry strokes, leaving two distinct counters.
    pen = TTGlyphPen(None)
    bowl = font.getGlyphSet()["o"]
    bowl.draw(pen)
    bowl.draw(TransformPen(pen, (0.96, 0.018, 0.04, 0.975, 438, 13)))
    trace(pen, LINK)
    put(font, "o_o.road", pen, 912)
    joined = TTGlyphPen(None)
    width, yuan = BRUSH["远"]
    trace(joined, yuan.rsplit("M", 1)[0] + LONG_EXIT)
    trace(TransformPen(joined, (1, 0, 0, 1, width, 0)), BRUSH["行"][1])
    put(font, "yuan_xing.road", joined, width + BRUSH["行"][0])
    table = font["GSUB"].table
    han = deepcopy(table.ScriptList.ScriptRecord[0])
    han.ScriptTag = "hani"
    table.ScriptList.ScriptRecord.insert(0, han)
    table.ScriptList.ScriptCount = len(table.ScriptList.ScriptRecord)
    for lookup in table.LookupList.Lookup:
        for sub in lookup.SubTable:
            if hasattr(sub, "ligatures") and "T" in sub.ligatures:
                # Remove the source font's non-textual seven-letter Easter egg.
                sub.ligatures.pop("a", None)
                cmap = font.getBestCmap()
                for text, name in [("oo", "o_o.road"), ("远行", "yuan_xing.road")]:
                    pair = Ligature()
                    pair.Component = [cmap[ord(text[1])]]
                    pair.LigGlyph = name
                    pair.CompCount = 2
                    sub.ligatures[cmap[ord(text[0])]] = [pair]
                return
    raise ValueError("Expected the Almendra Th lookup")


def describe(font, keys, face):
    family = "Far Roads " + face
    notices = [
        (OUT / (key + "-OFL.txt")).read_text().split("\n\n")[0].strip()
        for key in keys
    ]
    names = font["name"]
    names.names = [n for n in names.names if n.nameID > 25]
    for idx, text in {
        0: "\n".join(notices), 1: family, 2: "Regular", 3: family + " Regular 1.000",
        4: family + " Regular", 5: "Version 1.000", 6: "FarRoads" + face + "-Regular",
        10: "Bilingual book hand for The Book of Far Roads. Modified and subsetted.",
        13: "Licensed under the SIL Open Font License, Version 1.1.",
        14: "https://openfontlicense.org/open-font-license-official-text/",
    }.items():
        names.setName(text, idx, 3, 1, 0x409)
    font["head"].fontRevision = 1.0
    os2 = font["OS/2"]
    os2.usWeightClass = 400
    os2.fsSelection &= ~32
    os2.fsSelection |= 64
    os2.sTypoAscender = font["hhea"].ascent = 935
    os2.sTypoDescender = font["hhea"].descent = -245
    os2.sTypoLineGap = font["hhea"].lineGap = 0
    os2.usWinAscent, os2.usWinDescent = 1150, 360
    os2.recalcUnicodeRanges(font)
    os2.recalcCodePageRanges(font)
    for tag in ("DSIG", "FFTM", "STAT"):
        if tag in font:
            del font[tag]


def build(folder, quill):
    keys = ["wenkai", "mashanzheng", "almendra"] if quill else ["wenkai", "alegreya"]
    font = source(folder, keys[-1])
    if not quill:
        instantiateVariableFont(font, {"wght": 495}, inplace=True)
        # Fixed-width lining figures make quantities and prices easy to compare.
        for n in range(10):
            name = font.getBestCmap()[48+n]
            font["glyf"][name] = deepcopy(font["glyf"][name+".tf"])
            font["hmtx"][name] = font["hmtx"][name+".tf"]
    tables = [t for t in font["cmap"].tables if t.isUnicode() and t.format == 4]
    cmap = font.getBestCmap()
    originals = []
    for key in reversed(keys[:-1]):
        base = source(folder, key)
        originals.append((base.getBestCmap(), base.getGlyphSet(), base["hmtx"]))
    drawings = {**SIGNS, **BRUSH, **CAPS} if quill else SIGNS
    required = repertoire()
    for cp in sorted(required | set(map(ord, drawings))):
        char = chr(cp)
        if cp in cmap and char not in drawings:
            continue
        name = cmap.get(cp, "uni%04X" % cp)
        pen = TTGlyphPen(None)
        if char in drawings:
            advance, path = drawings[char]
            trace(pen, path)
        else:
            source_set = next((src for src in originals if cp in src[0]), None)
            if source_set is None:
                raise ValueError(f"Draw missing U+{cp:04X} {char!r} in far_roads_lettering.SIGNS")
            mapping, glyphs, metrics = source_set
            old = mapping[cp]
            advance = metrics[old][0]
            # Retain body cell widths. Give the display hand a modest rightward
            # lean centred on the middle of the ideograph, not the baseline.
            if quill and cp >= 0x3400 and cp < 0xa000:
                matrix = (0.986, 0, 0.045, 0.986, -12, 4)
            else:
                matrix = (1, 0, 0, 1, 0, 0)
            glyphs[old].draw(DecomposingFilterPen(TransformPen(pen, matrix), glyphs))
        put(font, name, pen, advance)
        for table in tables:
            table.cmap[cp] = name
    if quill:
        ligatures(font)
    face = "Quill" if quill else "Journal"
    describe(font, keys, face)
    file = OUT / ("FarRoads" + face + ".ttf")
    font.save(file)
    actual = TTFont(file).getBestCmap()
    assert required <= actual.keys()
    print(file.name, len(actual), "encoded characters")


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="directory containing the four upstream fonts")
    folder = parser.parse_args().folder
    for quill in (True, False):
        build(folder, quill)
