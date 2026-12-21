extends RefCounted

## Local investigation adapted from docs/research/exploration, card "soundings".
## Facts travel with the player. A guess never unlocks a voyage or pays a reward.
const Logbook = preload("res://core/world/voyage_log.gd")
const ROUTE := "rt-kilwa-sofala"
const RECORDS := ["memo", "reply"]
const PREFIX := "soundings."
const INSPECTIONS := ["ends", "hours", "keeper"]
const PROOFS := ["lines", "tides"]
const GUESSES := ["water", "knots"]
const LEAD := "ev-voyage-south3-1"


static func seen(state: WorldState, fact: String) -> bool:
	var prefix := "field.journey.soundings_" if fact in RECORDS else PREFIX
	return bool(state.flags.get(prefix + fact, false))


static func returned_again(state: WorldState) -> bool:
	# A report remains readable immediately. Show the new tags on the next
	# actual landing, never on an extra click or a language switch.
	if not seen(state, "report"):
		return false
	for row in state.notebook:
		if row.kind == "soundings" and row.id == "report":
			for leg in state.journey_legs:
				if leg.get("to") == "sofala" and int(leg.get("jdn", 0)) > row.jdn:
					return true
	return false


static func passage(state: WorldState, travel: Travel, care_days := 0) -> Dictionary:
	if not CityLife.blocked_reason(state).is_empty() or state.city not in ["sofala", "kilwa"]:
		return {}
	var road := travel.db.get_record(ROUTE)
	if road.is_empty():
		return {}
	var month := WorldClock.new(state.jdn).month()
	var quote := travel.availability(road, state, month, "ship")
	quote["opens"] = Travel.next_open_month(road, month)
	quote["known"] = travel.is_route_known(road, state)
	var days := care_days if care_days > 0 else travel.preparation_days(road, state)
	quote["care"] = care_days > 0
	quote["work"] = preload("res://core/city/passage_plan.gd").quote(state, travel.db, days)
	return quote


static func guess(state: WorldState) -> String:
	for key in GUESSES:
		if seen(state, key):
			return key
	return ""


static func available(state: WorldState, action: String) -> bool:
	if not CityLife.blocked_reason(state).is_empty() or state.city not in ["kilwa", "sofala"]:
		return false
	if action == "withdraw":
		return not guess(state).is_empty()
	if seen(state, action):
		return false
	if action in GUESSES:
		return state.city == "sofala" or seen(state, "copy")
	if state.city == "sofala":
		if action == "memo":
			return not seen(state, "copy") and not seen(state, "message") and not seen(state, "checked")
		if action == "report":
			return seen(state, "checked")
		return not seen(state, "checked") and (action in INSPECTIONS or action in ["copy", "message"])
	if action == "copy":
		# A message or note locates the duplicate, but neither is a
		# reading. The traveller must still request and compare it.
		return seen(state, "message") or seen(state, "memo") or Logbook.completed(state, "ev-voyage-coast8-1")
	if action == "trace":
		return not seen(state, "copy")
	if action in PROOFS:
		return seen(state, "copy")
	if action == "checked":
		return seen(state, "copy") and (seen(state, "lines") or seen(state, "tides"))
	return false


static func act(state: WorldState, executor: EffectExecutor, action: String) -> bool:
	if not available(state, action):
		return false
	var effects := []
	if action in GUESSES or action == "withdraw":
		for key in GUESSES:
			if seen(state, key):
				effects.append({"op":"unflag", "value":PREFIX + key, "reason":"revise-sounding-guess"})
	if seen(state, "message") and not seen(state, "reply") and state.city == "kilwa" \
			and (action in PROOFS or action in ["copy", "checked"]):
		effects.append({"op":"field_note", "id":"journey.soundings_reply", "reason":"skipper-delivered-word"})
	if action == "memo":
		effects.append({"op":"field_note", "id":"journey.soundings_memo", "reason":"keep-pilot-address"})
	elif action != "withdraw":
		effects.append({"op":"flag", "value":PREFIX + action, "reason":"note-soundings"})
	if action in ["copy", "message", "memo"]:
		effects.append({"op":"reveal_city", "value":"kilwa", "reason":"pilot-keeps-the-other-copy"})
	if action == "checked" and not Logbook.started(state, LEAD) \
			and "soundings" not in Logbook.lead_sources(state, LEAD, "kilwa"):
		effects.append({"op":"lead", "id":LEAD, "value":"soundings", "reason":"cargo-witness"})
	return executor.execute(state, effects).rejected.is_empty()
