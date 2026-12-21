extends RefCounted

## Entries remain distinct even where two informants recommend the same
## opening. Only a completed ending, never a lead or a branch flag, qualifies.
const Log = preload("res://core/world/voyage_log.gd")
const STOPS := {
	# Terminal, corroborating town, optional alternate town.
	"coast8":["sofala", "kilwa"], "coast4":["marseille", "tunis"],
	"west5":["kiovia", "caffa"], "coast1":["florence", "venice"],
	"coast3":["barcelona", "valencia"], "east1":["linju", "sinjumatu"],
	"south4":["calatu", "dufar"],
	# The new story can start locally. An optional errand survives it.
	"east5":["kinsay", "tanpiju"], "coast7":["malindi", "mombasa"],
	"inner5":["lop", "sachiu"], "inner6":["caracoron", "camul"],
	"coast2":["venice", "milan"], "south1":["samara", "cail"],
	"coast11":["coilum", "melibar"], "south3":["cambaet", "tana"],
	"west1":["accon", "tyrus"], "west3":["trapezus", "tana-azov"],
	"inner2":["merva", "bochara"],
	"coast5":["tlemcen", "algiers"], "coast6":["tripoli-libya", "alexandria"],
	"coast9":["cranganore", "coilum"], "coast10":["varanasi", "delli", "satgaon"],
	"coast12":["ormus", "cobinan"], "east2":["cambaluc", "chandu", "kinsay"],
	"east3":["paukin", "coigangiu"], "east4":["nanghin", "caiju"],
	"east6":["chamba", "mien", "samara"], "south2":["maabar", "coilum"],
	"south5":["petra", "accon"], "west2":["antiochia", "tripolis"],
	"west4":["caffa", "trapezus"], "west6":["basora", "ispahan"],
	"inner1":["ormus", "cobinan"], "inner3":["yarcan", "cascar"],
	"inner4":["badashan", "cascar"], "inner7":["cambaluc", "chandu", "kinsay"],
}


static func endings(line: String) -> Array:
	return ["5aa", "5ab", "5ba", "5bb"] if line.begins_with("coast") else ["5ac", "5ad", "5bc", "5bd"]


static func ending(state: WorldState, line: String) -> String:
	for suffix in endings(line):
		if state.once_fired.get("ev-voyage-%s-%s" % [line, suffix], false):
			return suffix
	return ""


static func seen(state: WorldState, line: String, action: String) -> bool:
	return bool(state.flags.get("field.handoff.%s.%s" % [line, action], false))


static func choice(state: WorldState, line: String) -> String:
	for way in ["a", "b"]:
		if seen(state, line, way):
			return way
	return ""


static func stop(line: String, way: String) -> String:
	return STOPS[line][2 if way == "b" and STOPS[line].size() > 2 else 1]


static func local(state: WorldState) -> Array[String]:
	var lines: Array[String] = []
	if not CityLife.blocked_reason(state).is_empty():
		return lines
	for line in STOPS:
		if state.city not in STOPS[line] or ending(state, line).is_empty():
			continue
		var way := choice(state, line)
		if state.city == STOPS[line][0] or (not way.is_empty() and state.city == stop(line, way)):
			lines.append(line)
	return lines


static func actions(state: WorldState, line: String) -> Array:
	if line not in local(state):
		return []
	var way := choice(state, line)
	if way.is_empty():
		var options := []
		for witness in ["ask", "look"]:
			if not seen(state, line, witness):
				options.append(witness)
		if options.size() < 2:
			options.append_array(["a", "b"])
		return options
	var check := "verify_" + way
	var reply := "return_" + way
	if state.city == stop(line, way):
		return [] if seen(state, line, check) else [check]
	return [reply] if seen(state, line, check) and not seen(state, line, reply) else []


static func act(state: WorldState, executor: EffectExecutor, line: String, action: String) -> bool:
	if action not in actions(state, line):
		return false
	var effects := [{"op":"field_note", "id":"handoff.%s.%s" % [line, action], "reason":"handoff-inquiry"}]
	if action in ["a", "b"]:
		effects.append({"op":"reveal_city", "value":stop(line, action), "reason":"named-by-witness"})
	elif action.begins_with("verify_"):
		# Older saves may have a completed story without a lead. Restore the
		# invitation, never a meeting or a decision to pursue it.
		effects.append({"op":"reveal_city", "value":STOPS[line][0], "reason":"return-to-witness"})
		for next in Log.HANDOFFS[line]:
			if not ending(state, next).is_empty():
				continue
			var opening := "ev-voyage-%s-1" % next
			if not state.once_fired.get(opening, false) and not state.leads.get(opening, {}).has(state.city):
				effects.append({"op":"lead", "id":opening, "value":"ev-voyage-%s-%s" % [line, ending(state, line)],
					"reason":"witness-introduction"})
	return executor.execute(state, effects).rejected.is_empty()


static func context_key(state: WorldState, event_id: String, result: bool) -> String:
	if not event_id.begins_with("ev-voyage-") or event_id.get_slice_count("-") != 4:
		return ""
	var line := event_id.get_slice("-", 2)
	var scene := event_id.get_slice("-", 3)
	if line not in STOPS:
		return ""
	if result and scene in endings(line) and state.city == STOPS[line][0]:
		return "ui.handoff.%s.%s" % [line, scene]
	if not result and scene == "1":
		for source in STOPS:
			if line not in Log.HANDOFFS[source] or ending(state, source).is_empty():
				continue
			var way := choice(state, source)
			if not way.is_empty() and seen(state, source, "verify_" + way):
				return "ui.field.handoff.%s.verify_%s.body" % [source, way]
	return ""
