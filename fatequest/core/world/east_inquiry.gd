extends RefCounted

## Optional testimony alongside east6. Only the original events can make a
## promise, settle a scene or pay out a finale. The same observations survive
## detours and a change of mind, independently of the tracked voyage.
const PREFIX := "ev-voyage-east6-"
const FLAG := "fl-voyage-east6-"
const CITIES := ["kinsay", "tanpiju", "zayton", "fuju", "chamba"]
const ENDINGS := ["5ac", "5ad", "5bc", "5bd"]
const VIEWS := ["alo", "sailor", "overlay", "shore", "deck", "flood"]
const BOATS := ["ferry", "cargo", "fishing"]
# One cell is half a beat. The long vowel takes two cells on every boat.
const BEATS := {
	"ferry":   ["pull", "tap", "land", "hold", "reply", "hold", "rest"],
	"cargo":   ["pull", "tap", "land", "hold", "rest", "reply", "hold"],
	"fishing": ["pull", "tap", "land", "hold", "reply", "hold", "rest"],
}
const FINDINGS := {"a":["corner", "base", "shore", "deck"], "b":BOATS}
const THEORIES := {"a":["mistake", "angle"], "b":["ferry", "cargo", "fishing"]}
const ANSWER := {"a":"angle", "b":"cargo"}


static func available(state: WorldState) -> bool:
	return state.city in CITIES and CityLife.blocked_reason(state).is_empty()


static func branch(state: WorldState) -> String:
	for arm in ["a", "b"]:
		for step in ["2" + arm, "3" + arm, "4" + arm, "5" + arm + "c", "5" + arm + "d"]:
			if state.flags.get(FLAG + step, false) or state.once_fired.get(PREFIX + step, false):
				return arm
	return ""


static func ending(state: WorldState) -> String:
	for step in ENDINGS:
		if state.once_fired.get(PREFIX + step, false):
			return step
	return ""


static func local_scene(state: WorldState) -> String:
	if not available(state) or not ending(state).is_empty():
		return ""
	var act_number := CITIES.find(state.city) + 1
	if act_number == 1:
		return PREFIX + "1" if not EventMachine.played(state, PREFIX + "1") and branch(state).is_empty() else ""
	for step in (ENDINGS if act_number == 5 else [str(act_number) + "a", str(act_number) + "b"]):
		if state.flags.get(FLAG + step, false) and not state.once_fired.get(PREFIX + step, false):
			return PREFIX + step
	return ""


static func seen(state: WorldState, id: String) -> bool:
	return bool(state.flags.get("field.east." + id, false))


static func marked(state: WorldState, id: String) -> bool:
	return bool(state.flags.get("east." + id, false))


static func selected(state: WorldState, group: String, options: Array) -> String:
	for option in options:
		if marked(state, group + "." + option):
			return option
	return ""


static func has_sketches(state: WorldState) -> bool:
	return state.once_fired.get(PREFIX + "2a", false) or state.flags.get(FLAG + "3a", false)


static func examining(state: WorldState) -> bool:
	var arm := branch(state)
	return state.city == "zayton" and not arm.is_empty() and (
		state.once_fired.get(PREFIX + "2" + arm, false) or state.flags.get(FLAG + "3" + arm, false))


static func resolved(state: WorldState, arm: String) -> bool:
	return seen(state, "solved_" + arm) or seen(state, "demo_" + arm)


static func ready(state: WorldState, arm: String) -> bool:
	if arm not in FINDINGS:
		return false
	for fact in FINDINGS[arm]:
		if not seen(state, fact):
			return false
	return true


static func testimony(state: WorldState) -> Array:
	var arm := branch(state)
	var end := ending(state)
	match state.city:
		"kinsay":
			# Between accepting and boarding the raft it is still possible
			# to hear both memories, but there are no drawings to remember.
			if not arm.is_empty() and state.once_fired.get(PREFIX + "2" + arm, false):
				return ["home_" + arm]
			var questions := ["memory_alo", "memory_sailor"]
			if seen(state, "window") or seen(state, "frame"):
				questions.append("show_window")
			if seen(state, "tune") or seen(state, "gesture"):
				questions.append("show_tune")
			return questions
		"tanpiju":
			if arm == "a" and has_sketches(state):
				return []
			if arm == "b":
				return ["bow", "stern"]
			return ["raftsman"]
		"zayton":
			return [] if examining(state) else ["frame", "gesture"]
		"fuju":
			var notes := ["yard"]
			if arm == "a" and has_sketches(state):
				notes.append("show_papers")
			elif arm == "b" and seen(state, "stern"):
				notes.append("show_knot")
			return notes
		"chamba":
			if not end.is_empty():
				var news := ["after_" + end]
				if seen(state, "puppet") or not EventMachine.played(state, "ev-voyage-south1-1"):
					news.append("puppet")
				if seen(state, "boatwoman") or not EventMachine.played(state, "ev-voyage-south2-1"):
					news.append("boatwoman")
				return news
			if not local_scene(state).is_empty():
				return ["arrivals"]
			return ["window", "board", "tune", "arrivals"]
	return []


static func actions(state: WorldState) -> Array:
	var out := []
	if not available(state):
		return out
	for id in testimony(state):
		if not seen(state, id):
			out.append(id)
	var arm := branch(state)
	var port := examining(state)
	if arm == "a" and has_sketches(state) and state.city in ["tanpiju", "zayton"]:
		for view in VIEWS:
			if not port and view in ["shore", "deck", "flood"]:
				continue
			if view == "flood" and not seen(state, "deck"):
				continue
			if not marked(state, "view." + view):
				out.append("view." + view)
		for mark in ["corner", "base"]:
			if not seen(state, mark):
				out.append(mark)
	if not port:
		return out
	if arm == "b":
		for boat in BOATS:
			if not seen(state, boat):
				out.append("listen." + boat)
	if resolved(state, arm):
		return out
	for guess in THEORIES[arm]:
		if not marked(state, "guess." + guess):
			out.append("guess." + guess)
	if ready(state, arm) and marked(state, "guess." + ANSWER[arm]):
		out.append("verify")
	if not marked(state, "detail"):
		out.append("detail")
	elif not marked(state, "position"):
		out.append("position")
	else:
		out.append("demo")
	if not marked(state, "skip"):
		out.append("skip")
	return out


static func _note(effects: Array, id: String) -> void:
	effects.append({"op":"field_note", "id":"east." + id, "reason":"east-observation"})


static func act(state: WorldState, executor: EffectExecutor, action: String) -> bool:
	if action not in actions(state):
		return false
	var effects := []
	var arm := branch(state)
	var verb := action.get_slice(".", 0)
	var part := action.get_slice(".", 1)
	if verb in ["guess", "view"]:
		var previous := selected(state, verb, VIEWS if verb == "view" else THEORIES[arm])
		if not previous.is_empty():
			effects.append({"op":"unflag", "value":"east." + verb + "." + previous, "reason":"east-reconsider"})
		effects.append({"op":"flag", "value":"east." + action, "reason":"east-observe"})
	match verb:
		"guess":
			if part != ANSWER[arm] and not seen(state, "wrong_" + arm):
				_note(effects, "wrong_" + arm)
		"view":
			if part in ["shore", "deck", "flood"] and not seen(state, part):
				_note(effects, part)
		"listen": _note(effects, part)
		"detail", "position", "skip":
			effects.append({"op":"flag", "value":"east." + action, "reason":"east-help"})
		"demo": _note(effects, "demo_" + arm)
		"verify": _note(effects, "solved_" + arm)
		_:
			_note(effects, action)
			if action in ["puppet", "boatwoman"]:
				var opening := "ev-voyage-south1-1" if action == "puppet" else "ev-voyage-south2-1"
				if not EventMachine.played(state, opening):
					if not state.leads.get(opening, {}).has(state.city):
						effects.append({"op":"lead", "id":opening, "value":PREFIX + ending(state), "reason":"east-news"})
					effects.append({"op":"reveal_city", "value":"mien" if action == "puppet" else "samara", "reason":"east-news"})
			elif action in ["raftsman", "gesture", "frame", "arrivals"] and not EventMachine.played(state, PREFIX + "1"):
				if not state.leads.get(PREFIX + "1", {}).has(state.city):
					effects.append({"op":"lead", "id":PREFIX + "1", "value":"person", "reason":"east-news"})
				effects.append({"op":"reveal_city", "value":"kinsay", "reason":"east-news"})
	return executor.execute(state, effects).rejected.is_empty()


static func context_key(state: WorldState, event_id: String, result: bool) -> String:
	if not event_id.begins_with(PREFIX):
		return ""
	var step := event_id.trim_prefix(PREFIX)
	var key := "ui.east.scene."
	if step == "1":
		if seen(state, "show_window") or seen(state, "show_tune"):
			return key + ("remembered" if result else "brought")
		return "" if result else key + "first"
	if step in ["2a", "2b"]:
		if result:
			return key + step
		return key + "raftsman" if seen(state, "raftsman") else ""
	if step in ["3a", "3b", "4a", "4b"] or step in ENDINGS:
		var arm := step.substr(1, 1)
		if step in ENDINGS:
			if result:
				return key + step + ("_sure" if resolved(state, arm) else "_open")
			if seen(state, "window" if arm == "a" else "board"):
				return key + "return_" + arm
			return ""
		if step.begins_with("4"):
			return "" if result else key + "risk_" + arm
		if result:
			return ""
		if resolved(state, arm):
			return key + ("revised_" if seen(state, "wrong_" + arm) else "sure_") + arm
		if seen(state, "wrong_" + arm):
			return key + "doubt_" + arm
		return key + "try_" + arm
	return ""
