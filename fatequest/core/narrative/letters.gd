extends RefCounted

## A later traveller carries news from an actual, dated choice. These pages
## never enter the mandatory story queue. Leaving town keeps the offer alive.
const Life = preload("res://core/city/city_life.gd")
const PREFIX := "ev-mail:"
const SOURCES := {
	"ev-road-08": ["mule", "cup"],
	"ev-road-14": ["notice", "bridge"],
	"ev-road-20": ["knot", "hawk"],
	"ev-road-22": ["lamp", "oil"],
	"ev-zayton-entry": ["queue", "kitchen", "pilot", "painter"],
	"ev-thread-kinsay": ["chorus", "stone"],
	"ev-thread-zayton": ["family", "cloth"],
}
const ORDERS := ["parcel", "scale"]
const TRADES := ["pay", "favor", "lesson"]
const REPLIES := ["copies", "private"]


## Keep the dated promise in the event ledger. Journal pages can be
## discarded or repaired independently without changing story progression.
static func on_choice(id: String, index: int, state: WorldState) -> Array:
	var kinds: Array = SOURCES.get(id, [])
	if id.begins_with("ev-order-"):
		kinds = ORDERS
	elif id.begins_with("ev-trade:") and id.get_slice(":", 2) in ["share", "cash"]:
		kinds = TRADES
	elif id.begins_with(PREFIX) and id.get_slice_count(":") == 2 and not page(id).is_empty():
		kinds = ["copies:" + id.trim_prefix(PREFIX), "private:" + id.trim_prefix(PREFIX)]
	if index < 0 or index >= kinds.size() or state.city.is_empty():
		return []
	var target := PREFIX + str(kinds[index])
	if state.once_fired.has(target) or state.flags.has(target):
		return []
	return [
		{"op":"flag", "value":target, "reason":"letter-request"},
		{"op":"flag", "value":target + "@" + state.city, "remember":true, "reason":"letter-posted"},
	]


static func offer(state: WorldState) -> Dictionary:
	if not Life.blocked_reason(state).is_empty():
		return {}
	var oldest := -1
	var letter := {}
	for key in state.memory_days:
		if not str(key).begins_with(PREFIX) or str(key).get_slice_count("@") != 2:
			continue
		var id := str(key).get_slice("@", 0)
		var city := str(key).get_slice("@", 1)
		if city.is_empty() or city == state.city or state.once_fired.has(id) or not state.flags.has(id):
			continue
		var day = state.memory_days[key]
		if not (day is int or day is float) or day < 0:
			continue
		var elapsed := state.days_elapsed - int(day)
		var wait := 12 if id.get_slice_count(":") == 3 else 5
		if elapsed < wait or elapsed <= oldest:
			continue
		var event := page(id)
		if not event.is_empty():
			oldest = elapsed
			event["when"] = {"cities": [state.city]}
			event["sender"] = city
			event["written"] = state.jdn - elapsed
			letter = event
	return letter


static func page(id: String) -> Dictionary:
	var kind := id.get_slice(":", 1)
	var source := id.get_slice(":", 2) if kind in REPLIES else kind
	if not id.begins_with(PREFIX) or id.get_slice_count(":") != (3 if kind in REPLIES else 2):
		return {}
	if not (source in ORDERS or source in TRADES or SOURCES.values().any(func(kinds): return source in kinds)):
		return {}
	var key := "letter." + kind
	if kind in REPLIES:
		key += "." + source
	var choices := []
	var actions := ["copy", "seal"]
	if kind in REPLIES:
		actions = ["accept", "give"]
	for action in actions:
		var effects := []
		match action:
			"copy":
				effects.append({"op":"days", "value":1, "reason":"copy-witness"})
			"accept":
				effects.append({"op":"coins", "value":250 if kind == "copies" else 150, "reason":"letter-fee"})
			"give":
				effects.append({"op":"reputation", "value":2, "reason":"letter-school"})
		var result: String = "letter." + action + ".result"
		if kind in REPLIES:
			result = key + "." + action
		choices.append({"label":"letter." + action, "resultText":result, "effects":effects})
	return {"id":id, "title":key + ".title", "body":key + ".body", "kind":"site", "once":true, "choices":choices}


## Before replies had individual endings a checkpoint stored only the
## fee class or donation. Accept that exact pair, never a different choice.
static func legacy_result(id: String, index: int) -> String:
	if not id.begins_with(PREFIX) or id.get_slice_count(":") != 3 or index not in [0, 1]:
		return ""
	var kind := id.get_slice(":", 1)
	if kind not in REPLIES:
		return ""
	return "letter.give.result" if index == 1 else "letter.accept." + kind + ".result"
