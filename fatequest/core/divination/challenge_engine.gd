class_name DivinationChallengeEngine
extends RefCounted

## Lesson-only simulation. No world mutation, clocks or global randomness.
## A round is generated from a named seed; retry and undo never reroll evidence.
const KINDS := ["cast", "parity", "rings", "route", "memory", "trace", "reading", "draft", "cycle", "numbers", "timing"]
# Major arcana numbers. The first pair answers the guest's two specific clues.
const Pack = preload("res://core/minigames/practice_pack.gd")
const READINGS := [
	[18,9,19,0], [16,17,10,19], [10,8,16,9],
	[9,11,18,14], [0,1,7,9], [15,7,12,10],
	[11,14,17,1], [12,20,7,15], [19,9,18,17]
]
var set_index := 0
var config: Dictionary = {}
var kind := ""
var state: Dictionary = {}
var round_index := 0
var mistakes := 0
var moves := 0
var assisted := false
var status := "active"
var history: Array[Dictionary] = []
var records: Array = []
var _rng: Rng
var variant := ""

func configure(source: Dictionary, rng: Rng) -> bool:
	set_index = 0
	config = source.duplicate(true)
	variant = String(config.get("variant", ""))
	kind = String(config.get("kind", ""))
	_rng = rng
	if kind not in KINDS or int(config.get("rounds", 0)) not in range(1, 9):
		status = "invalid"
		return false
	retry()
	return true

func next_set() -> void:
	set_index += 1
	retry()

func retry() -> void:
	round_index = 0
	mistakes = 0
	moves = 0
	assisted = false
	status = "active"
	records.clear()
	_generate()

func _generate() -> void:
	history.clear()
	state = {}
	var rng := _rng.fork("challenge-round:%d" % round_index)
	if set_index: rng = rng.fork("set:%d" % set_index)
	match kind:
		"cast":
			var coins: Array = []
			var count := 2 if config.get("variant") == "blocks" else 3
			for i in count:
				coins.append(rng.next_int(2))
			if variant == "moving" and round_index in [1,4]:
				# Include changing lines in every six-line teaching example.
				coins.fill(rng.next_int(2))
			var sum := 0
			for coin in coins:
				sum += int(coin)
			state = {"coins": coins, "answer": sum if count == 2 else sum + 6,
				"cast": false, "choice": -1}
			if variant == "moving":
				state.original = sum + 6
				state.answer = 1 if state.original in [6,7] else 0
		"parity":
			var left: Array = []
			var right: Array = []
			var target: Array = []
			for i in 4:
				left.append(rng.next_int(2) + 1)
				right.append(rng.next_int(2) + 1)
				target.append(2 if (int(left[i]) + int(right[i])) % 2 == 0 else 1)
			state = {"left": left, "right": right, "target": target, "cells": [0, 0, 0, 0]}
		"rings":
			var target: Array = [rng.next_int(12), rng.next_int(12), rng.next_int(12)]
			var rings: Array = target.duplicate()
			# Coupled controls: each ring also turns its neighbour. Scramble from
			# the target with legal moves, so every generated chart is solvable.
			for i in 3:
				_turn_ring(rings, i, rng.next_int(3) + 1)
			# Equal turns cancel on the counter-rotating chart.
			if rings == target:
				_turn_ring(rings, 0, 1)
			state = {"target": target, "rings": rings}
		"route":
			# Mirrored authored maps preserve reachability; checkpoints prevent
			# a trivial straight-line solution. Every step must be adjacent.
			var mirror := rng.next_int(2) == 1
			var path: Array = [20, 15, 10, 11, 12, 7, 2, 3, 4]
			var blocked: Array = [0, 6, 8, 13, 16, 18, 23]
			if config.get("variant") == "gates":
				path = [20, 21, 22, 17, 11, 10, 5, 0]
				blocked = [3, 6, 8, 13, 15, 18, 23]
			if set_index > 0:
				var map: Array = Pack.ROUTES[int(variant == "gates")][(set_index-1)%Pack.SIZE]
				path = map[0].duplicate()
				blocked = map[1].duplicate()
			if mirror:
				for i in path.size(): path[i] = _mirror(int(path[i]))
				for i in blocked.size(): blocked[i] = _mirror(int(blocked[i]))
			state = {"path": [path[0]], "solution": path, "blocked": blocked,
				"checkpoints": [path[3], path[5]], "goal": path.back(), "budget": path.size() if variant == "gates" else path.size() + 2}
		"memory":
			var cards: Array = []
			for i in 4:
				cards.append(i)
				cards.append(i)
			state = {"cards": rng.shuffle(cards), "open": [], "matched": [], "preview": true}
		"trace":
			var patterns: Dictionary = {
				"palm": [6, 7, 8, 13, 18, 17], "face": [5, 8, 12, 16, 17, 18],
				"cup": [3, 7, 11, 16, 17, 23], "water": [2, 6, 8, 12, 16, 18]}
			var target: Array = patterns.get(config.get("variant", "cup"), patterns.cup).duplicate()
			if variant == "palm" and round_index == 1: target = [5,6,11,12,13,18]
			if set_index and variant in ["cup","face"]:
				target = rng.shuffle(range(25)).slice(0,6)
			if set_index and variant == "palm":
				var start := rng.next_int(25)
				var chain := [start]
				while chain.size() < 6:
					var options := []
					for i in 25:
						if i not in chain and abs(i%5-start%5)+abs(i/5-start/5)==1: options.append(i)
					if options.is_empty(): break
					start = rng.pick(options)
					chain.append(start)
				if chain.size()==6: target = chain
			var rotation := rng.next_int(4)
			for i in target.size():
				for turn in rotation:
					var cell := int(target[i])
					target[i] = (cell % 5) * 5 + 4 - cell / 5
			state = {"source": target.duplicate(), "target": target, "selected": [], "preview": true}
			for i in target.size():
				var cell := int(target[i])
				if variant == "face": target[i] = _mirror(cell)
				if variant == "cup": target[i] = (cell % 5) * 5 + 4 - cell / 5
			if variant == "water":
				state.target = []
				state.remaining = []
				for i in rng.shuffle(range(25)).slice(0, 2 + round_index):
					_ripple(i)
				state.source = state.selected.duplicate()
		"reading":
			var scene := (3*set_index+round_index) % READINGS.size()
			var cards := rng.shuffle(READINGS[scene])
			state = {"scene": scene, "cards": cards, "selected": [],
				"answer": [cards.find(READINGS[scene][0]), cards.find(READINGS[scene][1])]}
		"draft":
			_deal_symbols(rng)
		"cycle":
			var target: Array = [rng.next_int(3), rng.next_int(3), rng.next_int(3), rng.next_int(3), rng.next_int(3)]
			var cells: Array = target.duplicate()
			var offset := 2 if config.get("variant") == "control" else 1
			var scramble: Array = []
			for i in 5:
				var steps := rng.next_int(2)
				scramble.append(steps)
				cells[i] = posmod(int(cells[i])+steps*(-1 if variant == "control" else 1),3)
				cells[(i + offset) % 5] = (int(cells[(i + offset) % 5]) + steps) % 3
			if cells == target:
				scramble[0] = 1
				cells[0] = (int(cells[0]) + (2 if variant == "control" else 1)) % 3
				cells[offset] = (int(cells[offset]) + 1) % 3
			state = {"cells": cells, "target": target, "offset": offset, "scramble": scramble}
		"numbers":
			var values: Array = []
			for i in 6: values.append(rng.next_int(8) + 1)
			var target := int(values[0]) + int(values[1]) + int(values[2])
			state = {"values": rng.shuffle(values), "target": target, "selected": [], "limit": 3}
			if config.get("variant") == "remainders":
				state["upper"] = target % 8 if target % 8 else 8
				state["moving"] = target % 6 if target % 6 else 6
		"timing":
			var center := 0.25 + rng.next() * 0.5
			state = {"low": center - 0.12 + round_index * 0.015,
				"high": center + 0.12 - round_index * 0.015, "phase": 0.0, "practice": false}

# Story cards are directed edges. For the two tally games A+B and B+A
# are identical, so sample from the ten unordered pairs without replacement.
func _deal_symbols(rng: Rng) -> void:
	var pool := []
	for a in 4:
		for b in 4:
			if variant == "story" and a == b: continue
			if variant != "story" and a > b: continue
			pool.append([a,b])
	if variant == "story":
		var chain := rng.shuffle(range(4))
		var cards := []
		for i in 3:
			var link := [chain[i],chain[i+1]]
			cards.append(link)
			pool.erase(link)
		cards.append_array(rng.shuffle(pool).slice(0,4))
		state = {"cards":rng.shuffle(cards), "start":chain[0], "end":chain[3], "selected":[], "limit":3}
		return
	var cards := rng.shuffle(pool).slice(0,7)
	var target := [0,0,0,0]
	for i in 3:
		for symbol in cards[i]: target[symbol] += 1
	var hand := []
	if variant == "astro":
		for i in 3: hand.append_array(rng.shuffle([cards[i],cards[3+i]]))
	else: hand = rng.shuffle(cards)
	state = {"cards":hand, "target":target, "selected":[], "limit":3}

func _turn_ring(rings: Array, index: int, step: int) -> void:
	var neighbor := (index + 1) % 3
	rings[index] = posmod(int(rings[index]) + step, 12)
	rings[neighbor] = posmod(int(rings[neighbor]) + step * coupling(index), 12)

func coupling(index: int) -> int:
	if variant == "jyotisha": return -1
	if variant == "palaces": return 0 if index == 2 else 2
	return 1

func options() -> Array:
	if variant == "blocks": return [0,1,2]
	if variant == "moving": return [0,1]
	return [6,7,8,9]

func matching(a: int, b: int) -> bool:
	return (a ^ 1) == b if variant == "dream" else a == b

func _ripple(index: int) -> void:
	_toggle(state.remaining,index)
	for i in 25:
		if absi(index/5-i/5) + absi(index%5-i%5) <= 1: _toggle(state.selected,i)

func legal_step(index: int) -> bool:
	return _can_visit(state.path, index)

func _can_visit(path: Array, index: int) -> bool:
	if path.size() >= state.budget or index not in range(25) or index in state.blocked or index in path:
		return false
	var last := int(path.back())
	var dx := absi(last % 5 - index % 5)
	var dy := absi(last / 5 - index / 5)
	if variant == "gates":
		if index == state.checkpoints[1] and state.checkpoints[0] not in path: return false
		if last == state.checkpoints[0]: return dx == 1 and dy == 1
	return dx + dy == 1

func _at_destination(path: Array) -> bool:
	return path.back() == state.goal and path.size() <= state.budget \
		and state.checkpoints[0] in path and state.checkpoints[1] in path

# The two maps have at most eleven stops. Search from the current path, so
# a player entering the first gate by either street can keep that route.
func _next_stop(path: Array) -> int:
	if path.size() >= state.budget or path.back() == state.goal: return -1
	for i in 25:
		if not _can_visit(path, i): continue
		var extended := path + [i]
		if _at_destination(extended) or _next_stop(extended) >= 0: return i
	return -1

func _mirror(cell: int) -> int:
	return (cell / 5) * 5 + 4 - cell % 5

func act(action: String, index: int = 0) -> Dictionary:
	if status != "active": return _result("locked")
	if action == "undo":
		if not history.is_empty():
			var snapshot: Dictionary = history.pop_back()
			state = snapshot.state
			moves = snapshot.moves
		return _result("undo")
	if action == "hint":
		assisted = true
		if kind == "memory" and state.matched.size() < state.cards.size():
			state.preview = true
		if kind == "trace" and variant not in ["water","palm"] and not _trace_complete():
			state.preview = true
		if kind == "timing": state.practice = true
		return _result("hint")
	var before := state.duplicate(true)
	var accepted := false
	match kind:
		"cast":
			if action == "cast" and not state.cast:
				state.cast = true
				accepted = true
			if action == "choose" and state.cast:
				if index in options():
					state.choice = index
					accepted = true
		"parity":
			if action == "cell" and index in range(4):
				state.cells[index] = 1 if int(state.cells[index]) != 1 else 2
				accepted = true
		"rings":
			if action in ["left", "right"] and index in range(3):
				var step := 1 if action == "right" else -1
				_turn_ring(state.rings, index, step)
				accepted = true
		"route":
			if action == "cell" and legal_step(index):
				state.path.append(index)
				accepted = true
		"memory":
			if action == "hide":
				state.preview = false
				accepted = true
			if action == "cell" and not state.preview and index in range(8) \
					and index not in state.matched and index not in state.open:
				if state.open.size() == 2: state.open = []
				state.open.append(index)
				accepted = true
				if state.open.size() == 2:
					if matching(state.cards[state.open[0]], state.cards[state.open[1]]):
						state.matched.append_array(state.open)
						state.open = []
					else:
						moves += 1
						return _mistake("mismatch")
		"trace":
			if action == "hide":
				state.preview = false
				accepted = true
			if action == "cell" and not state.preview and index in range(25):
				if variant == "water": _ripple(index)
				elif variant == "palm":
					if not state.selected.is_empty() and index == state.selected.back(): state.selected.pop_back()
					elif index in state.selected or not adjacent_last(index): return _result("illegal")
					else: state.selected.append(index)
				else: _toggle(state.selected,index)
				accepted = true
		"reading":
			if action == "cell" and index in range(4):
				if index in state.selected or state.selected.size() < 2:
					_toggle(state.selected, index)
					accepted = true
		"draft", "numbers":
			var count: int = state.cards.size() if kind == "draft" else state.values.size()
			if action == "cell" and index in range(count):
				if variant == "astro" and (index ^ 1) in state.selected:
					state.selected.erase(index ^ 1)
				if index in state.selected or state.selected.size() < int(state.limit):
					_toggle(state.selected, index)
					accepted = true
		"cycle":
			if action == "cell" and index in range(5):
				var other := (index+int(state.offset))%5
				state.cells[index] = (int(state.cells[index])+(2 if variant == "control" else 1))%3
				state.cells[other] = (int(state.cells[other])+1)%3
				accepted = true
	if not accepted: return _result("illegal")
	# Observational memory actions cannot be undone to erase a mistake.
	if kind not in ["memory", "cast"] and action != "hide":
		history.append({"state": before, "moves": moves})
	moves += 1
	return _result("changed")

func adjacent_last(index: int) -> bool:
	if state.selected.is_empty(): return true
	var last := int(state.selected.back())
	return absi(last/5-index/5)+absi(last%5-index%5) == 1

func valid_hand(choice: Array) -> bool:
	if choice.size() != 3: return false
	if kind == "numbers":
		var n := 0
		for i in choice: n += int(state.values[i])
		if variant == "remainders":
			return (n-1)%8+1 == state.upper and (n-1)%6+1 == state.moving
		return n == state.target
	if variant == "story":
		var at: int = state.start
		for i in choice:
			if state.cards[i][0] != at: return false
			at = state.cards[i][1]
		return at == state.end
	var sums := [0,0,0,0]
	for i in choice:
		if variant == "astro" and (int(i)^1) in choice: return false
		for symbol in state.cards[i]: sums[symbol] += 1
	return sums == state.target

func _toggle(list: Array, index: int) -> void:
	if index in list: list.erase(index)
	else: list.append(index)

func tick(delta: float) -> void:
	if kind == "timing" and status == "active" and not state.practice:
		state.phase = fposmod(float(state.phase) + maxf(delta, 0.0) * (0.45 + round_index * 0.09), 2.0)

func needle() -> float:
	var phase := float(state.get("phase", 0.0))
	return phase if phase <= 1.0 else 2.0 - phase

func _trace_complete() -> bool:
	if state.selected.size() != state.target.size(): return false
	for cell in state.target:
		if cell not in state.selected: return false
	return true

# Check structural readiness only. Never disclose a hidden answer before submission.
func ready_to_check() -> bool:
	if status != "active": return false
	match kind:
		"cast": return state.cast and state.choice >= 0
		"parity": return 0 not in state.cells
		"route": return _at_destination(state.path)
		"memory": return state.matched.size() == state.cards.size()
		"trace": return not state.preview and (variant == "water" or state.selected.size() == state.target.size())
		"reading": return state.selected.size() == 2
		"draft","numbers": return state.selected.size() == state.limit
	return true

func submit() -> Dictionary:
	if status != "active": return _result("locked")
	if not ready_to_check(): return _result("incomplete")
	var solved := false
	match kind:
		"cast":
			solved = state.choice == state.answer
		"parity", "cycle": solved = state.cells == state.target
		"rings": solved = state.rings == state.target
		"route":
			solved = _at_destination(state.path)
		"memory": solved = state.matched.size() == state.cards.size()
		"trace":
			solved = _trace_complete()
		"reading":
			solved = state.selected == state.answer
		"draft","numbers":
			solved = valid_hand(state.selected)
		"timing": solved = state.practice or (needle() >= float(state.low) and needle() <= float(state.high))
	if not solved: return _mistake("wrong")
	records.append(state.duplicate(true))
	round_index += 1
	if round_index >= int(config.rounds):
		status = "passed"
		return _result("complete")
	_generate()
	return _result("round")

func totals() -> Array:
	var result: Array = [0, 0, 0, 0]
	for index in state.get("selected", []):
		for symbol in state.cards[index]: result[int(symbol)] += 1
	return result

func _mistake(code: String) -> Dictionary:
	mistakes += 1
	if mistakes >= int(config.get("lives", 3)): status = "failed"
	return _result(code)

func stars() -> int:
	if status != "passed": return 0
	if assisted: return 1
	return 3 if mistakes == 0 else 2

func _result(code: String) -> Dictionary:
	return {"status": status, "code": code, "round": round_index, "mistakes": mistakes}

## A hint names one legal move. It never mutates the board or grants success.
func suggestion() -> Dictionary:
	if kind == "reading" and status == "active":
		for i in 2:
			if state.selected.size() <= i:
				return {"action": "cell", "index": state.answer[i]}
			if state.selected[i] != state.answer[i]:
				return {"action": "cell", "index": state.selected[i]}
		return {"action": "submit"}
	match kind:
		"cast":
			if state.cast and int(state.choice) == int(state.answer): return {"action": "submit"}
			return {"action": "choose", "index": int(state.answer)} if state.cast else {"action": "cast"}
		"parity":
			for i in 4:
				if state.cells[i] != state.target[i]: return {"action": "cell", "index": i}
		"rings", "cycle":
			var n := 3 if kind == "rings" else 5
			var modulus := 12 if kind == "rings" else 3
			var cells: Array = state.rings if kind == "rings" else state.cells
			var offset := 1 if kind == "rings" else int(state.offset)
			if cells == state.target: return {"action": "submit"}
			var best_cost := 999
			var best := {}
			for combination in int(pow(modulus, n)):
				var digits: Array = []
				var code := combination
				for i in n:
					digits.append(code % modulus)
					code /= modulus
				var cost := 0
				for i in n:
					var prev := posmod(i-offset,n)
					var multiplier := coupling(prev) if kind == "rings" else 1
					if posmod(int(cells[i])+int(digits[i])*(-1 if variant == "control" else 1)+int(digits[prev])*multiplier,modulus) != int(state.target[i]):
						cost = 999
						break
					var delta := int(digits[i])
					cost += mini(delta,12-delta) if kind == "rings" else delta
				if cost < best_cost:
					best_cost = cost
					for i in n:
						if digits[i] != 0:
							var action := "cell" if kind == "cycle" else ("left" if digits[i] > 6 else "right")
							best = {"action":action,"index":i}
							break
			if not best.is_empty(): return best
		"route":
			if _at_destination(state.path): return {"action":"submit"}
			var next := _next_stop(state.path)
			return {"action":"cell", "index":next} if next >= 0 else {"action":"undo"}
		"memory":
			if state.preview: return {"action": "hide"}
			var opened: Array = state.open
			if opened.size() == 1:
				for i in 8:
					if i not in state.matched and i != int(opened[0]) and matching(state.cards[i],state.cards[opened[0]]):
						return {"action": "cell", "index": i}
			for i in 8:
				if i not in state.matched and i not in opened: return {"action": "cell", "index": i}
		"trace":
			if state.preview: return {"action": "hide"}
			if variant == "water":
				if not state.selected.is_empty(): return {"action":"cell","index":state.remaining[0]}
				return {"action":"submit"}
			if variant == "palm":
				if _trace_complete(): return {"action":"submit"}
				var path: Array = state.target.duplicate()
				if not state.selected.is_empty() and state.selected.front() == path.back():
					path.reverse()
				var count: int = state.selected.size()
				if state.selected != path.slice(0,count): return {"action":"undo"}
				return {"action":"cell","index":path[count]}
			for cell in state.selected:
				if cell not in state.target: return {"action": "cell", "index": cell}
			for cell in state.target:
				if cell not in state.selected: return {"action": "cell", "index": cell}
		"draft", "numbers":
			return _hand_hint()
	return {"action": "submit"}

# A valid partial hand may lead to more than one solution. Search all hands
# before proposing a removal, so the first solution never dictates play.
func _hand_hint() -> Dictionary:
	if valid_hand(state.selected): return {"action":"submit"}
	var count: int = state.cards.size() if kind == "draft" else state.values.size()
	var best := []
	var kept := -1
	for a in count:
		for b in count:
			if a == b: continue
			for c in count:
				if c == a or c == b: continue
				var choice := [a,b,c]
				if not valid_hand(choice): continue
				if variant == "story":
					var n: int = state.selected.size()
					if state.selected == choice.slice(0,n):
						return {"action":"cell","index":choice[n]}
					continue
				var matches := 0
				for i in state.selected:
					if i in choice: matches += 1
				if matches > kept:
					best = choice
					kept = matches
	if variant == "story": return {"action":"undo"}
	for i in state.selected:
		if i not in best: return {"action":"cell","index":i}
	for i in best:
		if i not in state.selected: return {"action":"cell","index":i}
	return {"action":"submit"}
