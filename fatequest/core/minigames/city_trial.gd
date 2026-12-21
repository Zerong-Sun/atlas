extends RefCounted

## Six local jobs. Everything here is a table simulation, including auction
## tokens. Only CityGames.settle may award the one-time wage.
const JOBS := {"cascar":"chase","tauris":"bid","zayton":"echo","maldive":"reef","samarcanda":"tile","cotan":"jade"}
const WALLS := [[7,3,17],[2,12,16,3],[3,11,16,6,13]]
const TRAILS := [[4,9,14,19,18,13,8],[4,9,8,13,14,19,18,17],[4,9,8,7,12,17,18,19,14]]
const STEPS := [-5,-1,5,1]
const TIDE := [0,1,2,1]
const REEFS := [
	[[1,3,0,3,0,1,2],[3,0,1,3,0,2,3],[3,1,3,0,0,1,0]],
	[[1,3,0,1,3,2,3],[3,1,3,3,0,2,0],[3,1,3,0,3,1,1]],
	[[3,0,0,3,3,0,1],[2,3,2,0,2,2,3],[3,0,1,2,3,0,2]]
]
const ROUTES := [[0,1,2,5,4,3,6,7,8],[0,3,6,7,4,1,2,5,8],[0,1,4,3,6,7,8,5,2]]
const RHYTHMS := ["10101010","11010100","10110101"]
const BEATS := [.72,.60,.49]
# Each lot is [face value, rival offset, resale offset]. The spice merchant
# gives a finite line of credit. Buying one lot can rule out another.
const LOTS := [[[4,0,4],[5,1,2],[4,-1,3]],[[4,1,4],[6,0,4],[3,1,1],[4,-1,3]],
	[[3,1,2],[5,-1,3],[4,1,5],[6,0,1],[4,0,5]]]
const CREDIT := [11,12,17]
const GOALS := [3,5,7]
var level: int
var kind: String
var s: Dictionary
var history: Array[Dictionary] = []
var status := "play"
var solution := []
var genuine := -1

func _init(job: String, stage: int, rng: Rng) -> void:
	kind = job
	level = stage
	match job:
		"chase": s = {"pos":15,"turn":0,"sprint":true}
		"reef": s = {"lane":1,"leg":0,"waits":0}
		"bid":
			s = {"lots":rng.shuffle(LOTS[level]),"turn":0,"profit":0,"cash":CREDIT[level],
				"checked":false,"last":[]}
		"echo":
			s = {"clock":-1.0,"beat":-1,"hits":[],"faults":0,"manual":false}
		"tile":
			s = {"tiles":[],"turns":0,"budget":2-level}
			var path: Array = ROUTES[level]
			for i in 9:
				var at := path.find(i)
				var prev := int(path[at-1])-i if at > 0 else -1
				var after := int(path[at+1])-i if at < 8 else 1
				var mask := (1 << [-3,1,3,-1].find(prev)) | (1 << [-3,1,3,-1].find(after))
				solution.append(mask)
				var turns := rng.next_int(2 if mask in [5,10] else 4) if i <= 4+2*level else 0
				if i == 0: turns = 1
				s.tiles.append(rotate(mask,4-turns))
				s.budget += turns
		"jade":
			var count: int = [4,6,9][stage]
			genuine = rng.next_int(count)
			s = {"pans":[],"weighs":0,"recent":[],"guess":false,"possible":range(count)}
			s.pans.resize(count)
			s.pans.fill(0)

static func rotate(mask: int, steps := 1) -> int:
	return ((mask << steps) | (mask >> (4-steps))) & 15

func connected() -> Array:
	# Each tile has two sockets. Follow the single unbranched glazed ribbon.
	var trail := []
	var at := 0
	var incoming := 3
	while at in range(9) and at not in trail:
		var mask := int(s.tiles[at])
		if not (mask & (1<<incoming)): break
		var out := [1,2,4,8].find(mask ^ (1<<incoming))
		trail.append(at)
		if out == 1 and at%3 == 2 or out == 3 and at%3 == 0: break
		at += int([-3,1,3,-1][out])
		incoming = (out+2)%4
	return trail

func destination(action: int) -> int:
	if action == 4: return s.pos
	if action not in range(9) or (action > 4 and not s.sprint): return -1
	var pos := int(s.pos)
	for i in (2 if action > 4 else 1):
		var next := pos+int(STEPS[action%5])
		if next not in range(20) or next in WALLS[level] or absi(next%5-pos%5)>1: return -1
		pos = next
	return pos

func next_tide() -> int:
	return TIDE[(s.leg+s.waits+1)%4]

func undo() -> bool:
	if status != "play" or history.is_empty(): return false
	s = history.pop_back()
	return true

func play(action: int) -> bool:
	if status != "play": return false
	match kind:
		"chase":
			var dest := destination(action)
			if dest < 0: return false
			history.append(s.duplicate(true))
			s.pos = dest
			if action > 4: s.sprint = false
			s.turn += 1
			if dest == TRAILS[level][s.turn]: status = "won"
			elif s.turn == TRAILS[level].size()-1: status = "escaped"
		"reef":
			if action not in range(4): return false
			if action == 3:
				if s.waits >= 2: return false
				history.append(s.duplicate(true))
				s.waits += 1
			else:
				var lane := int(s.lane)+action-1
				if lane not in range(3): return false
				history.append(s.duplicate(true))
				if REEFS[level][lane][s.leg] > next_tide(): status = "stranded"
				s.lane = lane
				s.leg += 1
				if status == "play" and s.leg == 7: status = "won"
		"tile":
			if action not in range(9): return false
			history.append(s.duplicate(true))
			s.tiles[action] = rotate(s.tiles[action])
			s.turns += 1
			var path := connected()
			if path.size() == 9 and path.back() == ROUTES[level].back() and (s.tiles[path.back()] & 2):
				status = "won"
			elif s.turns >= s.budget: status = "cracked"
		"bid": return _auction(action)
		"jade": return _weigh(action)
		"echo": return _answer(action)
		_: return false
	return true

func _auction(action: int) -> bool:
	if action not in range(5): return false
	var lot: Array = s.lots[s.turn]
	if action == 4:
		if s.checked or s.cash < 1: return false
		s.cash -= 1
		s.profit -= 1
		s.checked = true
		return true
	var price := int(lot[0])+action if action < 3 else 0
	if price > s.cash: return false
	var rival := int(lot[0])+int(lot[1])
	var resale := int(lot[0])+int(lot[2])
	var gain := 0
	if price > rival:
		gain = resale-price
		s.cash -= price
		s.profit += gain
	s.last = [price,rival,resale,gain]
	s.checked = false
	s.turn += 1
	if s.turn == s.lots.size(): status = "won" if s.profit >= GOALS[level] else "short"
	return true

func _weigh(action: int) -> bool:
	if action == 10:
		if s.weighs >= 2: return false
		s.guess = not s.guess
	elif action == 9:
		if s.guess or s.pans.count(1) == 0 or s.pans.count(1) != s.pans.count(2): return false
		var tilt := int(s.pans[genuine])
		s.recent = [s.pans.duplicate(),tilt]
		for i in s.possible.duplicate():
			if s.pans[i] != tilt: s.possible.erase(i)
		s.pans.fill(0)
		s.weighs += 1
		s.guess = s.weighs == 2
	elif action in range(s.pans.size()):
		if s.guess: status = "won" if action == genuine else "stone"
		else: s.pans[action] = (s.pans[action]+1)%3
	else: return false
	return true

func _answer(action: int) -> bool:
	if s.clock < 0:
		if action not in [8,9]: return false
		s.clock = 0.0
		s.manual = action == 9
		return true
	if s.manual:
		if s.beat < 8: return false
		if action in range(8):
			if action in s.hits: s.hits.erase(action)
			else: s.hits.append(action)
		elif action == 10: _grade()
		else: return false
	else:
		if action != 10 or s.beat < 8: return false
		var i := int(s.beat)-8
		var error := absf(s.clock/BEATS[level]-s.beat-.5)
		if error > .35 or i in s.hits: s.faults += 1
		else: s.hits.append(i)
	return true

func tick(delta: float) -> void:
	if kind != "echo" or status != "play" or s.clock < 0: return
	if s.manual and s.beat >= 8: return
	s.clock += maxf(delta,0)
	s.beat = floori(s.clock/BEATS[level])
	if s.manual: s.beat = mini(8,s.beat)
	elif s.beat >= 16: _grade()

func _grade() -> void:
	for i in 8:
		if (i in s.hits) != (RHYTHMS[level][i] == "1"): s.faults += 1
	status = "won" if s.faults <= (0 if s.manual else 1) else "miss"
