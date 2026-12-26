"""Reopen the shipped portrait files with standalone bpy; no import or writes."""
import json
from pathlib import Path
import struct

import bpy
import bmesh
from sitters import cast

ROOT = Path(__file__).resolve().parents[3]
COMMON = {"Watch", "Think", "Offer", "Salute", "Rue"}


def require(condition, label):
    if not condition:
        raise ValueError(label)


def verify(name, notes):
    source = ROOT.parent / "model-sources/tables" / (name + ".blend")
    require("FINISHED" in bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False), str(source))
    expected = COMMON if notes.texture else COMMON | {"Explain", "Encourage"}
    require({a.name for a in bpy.data.actions} == expected, name + " actions")
    require(len(bpy.data.armatures) == 1 and len(bpy.data.armatures[0].bones) == 12, name + " rig")
    image = notes.texture + ".webp" if notes.texture else f"lessons/unified/mentor-{name}.png"
    originals = [ROOT / "assets/art" / image]
    if name == "tauris":
        originals.append(ROOT / "assets/minigames/1942.1078.jpg")
    packed = {im.name: im.packed_file.data for im in bpy.data.images if im.packed_file}
    for original in originals:
        require(packed.get(original.name) == original.read_bytes(), name + " packed " + original.name)

    pieces = {"Head", "GripL", "GripR", "Mantle"}
    cloth = {"Mantle"} | {f"{part}Form{side}" for part in ("Arm", "Sleeve", "Cuff") for side in "LR"}
    pieces.update(cloth)
    for action in bpy.data.actions:
        require(all(curve.data_path.endswith(".rotation_quaternion") for curve in action.fcurves),
                f"{name}/{action.name} unexpected scale or translation")
    if name == "tauris":
        pieces.add("Brocade")
    if name == "ormus":
        pieces.add("Pearls")
    meshes = {obj.name: obj for obj in bpy.context.scene.objects if obj.type == "MESH"}
    require(pieces == set(meshes), name + " parts")
    for part, obj in meshes.items():
        label = f"{name}/{part}"
        require(obj.find_armature() is not None, label + " missing armature")
        require(len(obj.vertex_groups) == 1 and all(
            len(v.groups) == 1 and abs(v.groups[0].weight - 1) < 1e-6 for v in obj.data.vertices
        ), label + " needs a rigid binding")
        surface = bmesh.new()
        try:
            surface.from_mesh(obj.data)
            require(all(v.is_manifold for v in surface.verts), label + " disconnected vertex fans")
            require(all(e.is_manifold and e.is_contiguous for e in surface.edges), label + " rim")
            require(all(f.calc_area() > 1e-11 for f in surface.faces), label + " zero area")
        finally:
            surface.free()

    binary = (ROOT / "assets/minigames/players" / (name + ".glb")).read_bytes()
    magic, version, size, length, kind = struct.unpack_from("<4sIII4s", binary)
    require((magic, version, size, kind) == (b"glTF", 2, len(binary), b"JSON"), name + " GLB")
    doc = json.loads(binary[20:20+length])
    require({a["name"] for a in doc["animations"]} == expected, name + " GLB actions")
    require({m["name"] for m in doc["meshes"]} == pieces, name + " GLB meshes")
    require(len(doc["skins"][0]["joints"]) == 12, name + " GLB skin")
    for mesh in doc["meshes"]:
        attributes = {"POSITION", "NORMAL", "JOINTS_0", "WEIGHTS_0"}
        if mesh["name"] != "Pearls":
            attributes.add("TEXCOORD_0")
        if mesh["name"] in cloth:
            attributes.update({"COLOR_0", "TEXCOORD_1"})
        for primitive in mesh["primitives"]:
            require(attributes <= primitive["attributes"].keys(), name + " GLB " + mesh["name"])
    print(f"{name}: {len(pieces)} closed meshes, {len(expected)} actions")


if __name__ == "__main__":
    for actor, spec in cast.items():
        verify(actor, spec)
    print("BLENDER PORTRAITS PASS", len(cast))
