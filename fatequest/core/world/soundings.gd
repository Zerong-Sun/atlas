extends RefCounted

## Local investigation adapted from docs/research/exploration, card "soundings".
## Facts travel with the player. A guess never unlocks a voyage or pays a reward.
const PREFIX := "soundings."
const INSPECTIONS := ["ends", "hours", "keeper"]
const PROOFS := ["lines", "tides"]
const GUESSES := ["water", "knots"]
const LEAD := "ev-voyage-south3-1"


static func seen(state: WorldState, fact: String) -> bool:
	return bool(state.flags.get(PREFIX + fact, false))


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
		if action == "report":
			return seen(state, "checked")
		return not seen(state, "checked") and (action in INSPECTIONS or action in ["copy", "message"])
	if action == "copy":
		# A duplicate is available after the Sofala finale. Earlier visits
		# to the island still yield only the tide mark.
		for ending in ["5aa", "5ab", "5ba", "5bb"]:
			if state.once_fired.get("ev-voyage-coast8-" + ending, false):
				return true
		return false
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
	if action != "withdraw":
		effects.append({"op":"flag", "value":PREFIX + action, "reason":"note-soundings"})
	if action == "copy":
		effects.append({"op":"reveal_city", "value":"kilwa", "reason":"pilot-keeps-the-other-copy"})
	if action == "checked" and not state.once_fired.get(LEAD, false) and not state.leads.get(LEAD, {}).has("kilwa"):
		effects.append({"op":"lead", "id":LEAD, "value":"soundings", "reason":"cargo-witness"})
	return executor.execute(state, effects).rejected.is_empty()
