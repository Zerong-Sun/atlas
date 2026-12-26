extends RefCounted

## Split a public pair. Each captain loads three ships with two dice apiece.
## The rival values the expected outcome of each hold, never future rolls.
const LIMITS := {
	"venice": [6, 8, 10],
	"zayton": [5, 9, 11],
	"ormus": [7, 8, 9],
}
const ROUNDS := 6
var limits: Array
var fleet := [[], [], []]
var rival := [[], [], []]
var pair: Array[int] = []
var turn := 0
var flipped := false
var _rng: Rng

func _init(city: String, rng: Rng) -> void:
	limits = LIMITS[city]
	_rng = rng
	_roll()

func _roll() -> void:
	pair.assign([1 + _rng.next_int(6), 1 + _rng.next_int(6)])

static func load_value(hold: Array) -> int:
	var total := 0
	for die: int in hold:
		total += die
	return total

func value(hold: Array, lane: int) -> int:
	var total := load_value(hold)
	return total if total <= int(limits[lane]) else 0

func margin() -> int:
	var points := 0
	for i in 3:
		points += signi(value(fleet[i], i) - value(rival[i], i))
	return points

func _estimate(hold: Array, lane: int, against: Array) -> int:
	# Average over all six possible second dice. A lane victory dominates tonnage.
	var score := 0
	for die in range(1, 7):
		var cargo := value(hold + [die] if hold.size() == 1 else hold, lane)
		var other := value(against, lane)
		score += cargo + 10 * signi(cargo - other)
	return score

func _respond(die: int, against: Array) -> int:
	var best := -1
	var gain := -10000
	for i in 3:
		var hold: Array = rival[i]
		if hold.size() == 2: continue
		var change := _estimate(hold + [die], i, against[i]) - _estimate(hold, i, against[i])
		if change > gain:
			best = i
			gain = change
	return best

# Preview and commitment use the same public positions. Never advance the dice stream here.
func preview(index: int, lane: int, flip: bool) -> int:
	if turn >= ROUNDS or index not in [0, 1] or lane not in range(3) \
			or fleet[lane].size() == 2 or (flip and flipped):
		return -1
	var after := fleet.duplicate()
	after[lane] = fleet[lane] + [7 - pair[index] if flip else pair[index]]
	return _respond(pair[1-index],after)

func play(index: int, lane: int, flip: bool) -> int:
	var destination := preview(index,lane,flip)
	if destination < 0: return -1
	fleet[lane].append(7 - pair[index] if flip else pair[index])
	flipped = flipped or flip
	rival[destination].append(pair[1 - index])
	turn += 1
	if turn < ROUNDS: _roll()
	else: pair.clear()
	return destination

# Advice uses only the visible pair and holds. It leaves the rival's move open.
func advice() -> Dictionary:
	var best := -1000
	var move := {}
	if turn == ROUNDS: return move
	for ship in 3:
		var hold: Array = fleet[ship]
		if hold.size() == 2: continue
		for index in 2:
			for flip in [false,true]:
				if flip and flipped: continue
				var face := pair[index]
				if flip: face = 7-face
				var space := int(limits[ship]) - load_value(hold) - face
				var score := -absi(space-4) if hold.is_empty() else 6-2*space
				if space < 0: score = -40
				if flip: score -= 3
				if score > best:
					best = score
					move = {"index":index,"ship":ship,"flip":flip,"space":space}
	return move
