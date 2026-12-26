extends RefCounted

## Pixel coordinates inside the source paintings. Only load the sheet in use.
const TRIM = preload("res://assets/scene-work/river-items.png")
const AIR = preload("res://assets/scene-work/air.png")
const BOAT := Rect2(24,248,585,134)
const LENS := Rect2(676,39,522,522)
const TEA := Rect2(24,661,559,541)
const TIE := Rect2(775,637,322,606)
const GLOW := Rect2(637,625,615,628)
const SHINE := Rect2(659,184,530,280)
const SHEETS := ["res://assets/scene-work/sheet-0.png","res://assets/scene-work/sheet-1.png",
	"res://assets/scene-work/sheet-2.png","res://assets/scene-work/sheet-3.png"]
const REVISED := {0:0,1:1,17:2,22:3,30:4,58:5,54:6}
const DESKS := {63:0,44:1,64:2,51:3}
# x,y of the two observations as percentages of the cropped painting.
const TARGETS := [
	Vector4(25,55,84,33),Vector4(14,64,84,56),Vector4(35,42,75,82),Vector4(32,60,77,81),
	Vector4(24,38,73,67),Vector4(23,60,71,54),Vector4(42,49,82,63),Vector4(29,45,68,42),
	Vector4(28,65,65,28),Vector4(30,59,73,39),Vector4(29,68,80,54),Vector4(39,46,76,84),
	Vector4(36,55,84,46),Vector4(23,49,75,55),Vector4(40,53,76,69),Vector4(32,41,76,77),
	Vector4(32,60,77,37),Vector4(33,69,87,55),Vector4(40,65,80,77),Vector4(39,35,69,73),
	Vector4(32,47,79,46),Vector4(32,45,77,59),Vector4(36,56,90,72),Vector4(31,63,72,42),
	Vector4(28,59,74,52),Vector4(28,49,63,78),Vector4(27,54,73,58),Vector4(43,37,79,77),
	Vector4(23,63,69,50),Vector4(26,36,72,64),Vector4(28,63,75,64),Vector4(29,41,73,57),
	Vector4(26,25,65,50),Vector4(33,65,78,60),Vector4(32,43,77,66),Vector4(46,61,73,86),
	Vector4(23,58,67,42),Vector4(33,52,79,46),Vector4(29,52,77,68),Vector4(31,69,69,32),
	Vector4(37,62,76,82),Vector4(26,45,68,73),Vector4(45,12,80,63),Vector4(26,32,76,56),
	Vector4(27,69,74,44),Vector4(47,29,66,74),Vector4(26,57,79,51),Vector4(32,58,79,54),
	Vector4(30,74,74,68),Vector4(31,68,74,67),Vector4(25,36,82,33),Vector4(28,69,78,44),
	Vector4(26,53,73,60),Vector4(32,73,78,63),Vector4(31,47,78,61),Vector4(24,43,64,43),
	Vector4(30,74,78,66),Vector4(27,58,76,44),Vector4(31,63,83,72),Vector4(28,42,74,30),
	Vector4(22,35,67,70),Vector4(23,36,71,64),Vector4(55,34,76,81),Vector4(27,44,77,60),
	Vector4(46,60,81,83),Vector4(20,72,82,69),Vector4(27,29,78,57),Vector4(20,59,70,46),
]

static func detail(index: int) -> Dictionary:
	var pos: Vector4 = TARGETS[index] / 100.0
	var texture: Texture2D
	var tile := index % 16
	var grid := Vector2(4,4)
	if index >= 65:
		texture = preload("res://assets/scene-work/places.png")
		tile = index - 65
		grid = Vector2(2,2)
	elif DESKS.has(index):
		texture = preload("res://assets/scene-work/objects-desk.png")
		tile = DESKS[index]
		grid = Vector2(2,2)
	elif REVISED.has(index):
		texture = preload("res://assets/scene-work/revisions.png")
		tile = REVISED[index]
		grid = Vector2(4,2)
	else:
		texture = load(SHEETS[index / 16])
	return {"points":[Vector2(pos.x,pos.y),Vector2(pos.z,pos.w)], "texture":texture,
		"region":MapArt.grid_region(texture,tile,int(grid.x),int(grid.y)), "item":int(DESKS.get(index,-5))+4}
