extends RefCounted

## # wall, @ porter, $ crate, . marked berth. Coordinates are in tiles.
const Pack = preload("res://core/minigames/practice_pack.gd")
const PAR := [12,27,37]
const LEVELS := [
	["#######", "#  . ##", "#   $ #", "# # $.#", "#    @#", "#######"],
	["#######", "# . # #", "## $$@#", "# .   #", "#     #", "#######"],
	["#######", "#  # .#", "#  $$.#", "#  $ .#", "#  @ ##", "#######"],
]
const STEPS := [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]
var walls: Array[Vector2i] = []
var berths: Array[Vector2i] = []
var boxes: Array[Vector2i] = []
var porter: Vector2i
var history: Array[Dictionary] = []
var level: int
var par: int

static func target(index: int, sheet: int) -> int:
	return PAR[index] if sheet == 0 else Pack.WAREHOUSE[index][sheet-1][1].length()

func _init(index: int, sheet := 0) -> void:
	level = index
	par = target(level,sheet)
	var layout: Array = LEVELS[index] if sheet == 0 else Pack.WAREHOUSE[index][sheet-1][0]
	for y in layout.size():
		for x in layout[y].length():
			var p := Vector2i(x, y)
			match layout[y][x]:
				"#": walls.append(p)
				".": berths.append(p)
				"$": boxes.append(p)
				"@": porter = p

func solved() -> bool:
	return boxes.all(func(p: Vector2i) -> bool: return p in berths)

func move(direction: int) -> bool:
	if solved() or direction not in range(4): return false
	var step: Vector2i = STEPS[direction]
	var dest := porter + step
	if dest in walls: return false
	var box := boxes.find(dest)
	if box >= 0 and (dest + step in walls or dest + step in boxes): return false
	history.append({"porter": porter, "boxes": boxes.duplicate()})
	if box >= 0: boxes[box] += step
	porter = dest
	return true

func undo() -> void:
	if history.is_empty() or solved(): return
	var before: Dictionary = history.pop_back()
	porter = before.porter
	boxes = before.boxes

# The quay has 20 floor positions at most. Six low bits encode the porter,
# the rest are a bit per crate position. A search runs only on explicit request.
func hint() -> int:
	if solved(): return -1
	var walkable := 0
	for y in range(1,5):
		for x in range(1,6):
			if Vector2i(x,y) not in walls: walkable |= 1 << (7*y+x)
	var goal := 0
	var crates := 0
	for p in berths: goal |= 1 << (7*p.y+p.x)
	for p in boxes: crates |= 1 << (7*p.y+p.x)
	var start := (crates << 6) | (7*porter.y+porter.x)
	var queue: Array[int] = [start]
	var first := {start:-1}
	var cursor := 0
	while cursor < queue.size():
		var key := queue[cursor]
		cursor += 1
		for d in 4:
			var step: int = [-7,-1,7,1][d]
			var at := (key & 63) + step
			if not (walkable & (1 << at)): continue
			var cargo := key >> 6
			if cargo & (1 << at):
				var dest := 1 << (at+step)
				if not (walkable & dest) or (cargo & dest): continue
				cargo = (cargo ^ (1 << at)) | dest
			var next := (cargo << 6) | at
			if first.has(next): continue
			first[next] = d if key == start else first[key]
			if cargo == goal: return first[next]
			queue.append(next)
	return -1
