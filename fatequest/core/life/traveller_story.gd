extends RefCounted

## The offer and the notebook have separate purposes. The live flags decide
## which choices remain. Old volumes carry the story, never a paid benefit.
const JOBS := {
	"merchant": "wealth", "polo": "wealth", "scribe": "wealth",
	"healer": "rapport", "translator": "rapport", "pilgrim-scholar": "rapport",
	"steppe": "travel", "cartographer": "travel", "battuta": "travel",
}
const TRAITS := ["travel", "rapport", "wealth"]
const CHOICES := ["apprentice", "hire", "teach", "send", "copy", "visit"]
const PREFIX := "journey.family."
const FLAG := "field." + PREFIX


static func stage(state: WorldState) -> int:
	if not JOBS.has(state.character.get("archetype_id", "")):
		return 0
	var legs := state.journey_legs.size() - int(not state.active_journey.is_empty())
	var work := CityLife.work_history(state).size()
	var practice := maxi(0, legs) + work + int(not state.best_trade.is_empty())
	if practice == 0:
		return 0
	if practice >= 3 or state.days_elapsed >= 90:
		return 3
	if practice >= 2 or state.days_elapsed >= 45:
		return 2
	return 1


static func decision(state: WorldState) -> String:
	for choice in CHOICES:
		if state.flags.has(FLAG + choice):
			return choice
	return ""


## A family may have sent letters home or left a page of practical instruction.
## A successor can act on that page even when starting in an earlier era.
static func inherited(state: WorldState) -> String:
	var volumes: Array = state.legacy.get("volumes", [])
	if volumes.is_empty() or not volumes.back() is Dictionary:
		return ""
	var document: Variant = volumes.back().get("family_document", "")
	return document if document in ["copy", "visit"] else ""


static func bequest(state: WorldState) -> String:
	match decision(state):
		"send", "visit": return "visit"
		"hire", "apprentice", "teach", "copy": return "copy"
	return ""


static func craft(state: WorldState) -> String:
	var role: String = state.character.get("archetype_id", "")
	return "work_" + role.replace("-", "_") if role in JOBS else ""


static func profession(state: WorldState) -> String:
	var age := Mortality.age_years(state)
	if age > 0 and age < 30:
		return "apprentice"
	return "teach" if age >= 50 else "hire"


## Do not call an equal skill a defect. A balanced traveller gets a different
## observation, and the first written impression stays fixed after training.
static func insight(state: WorldState, strong: bool) -> String:
	var prefix := "gift_" if strong else "difficulty_"
	for name in TRAITS + ["even"]:
		if state.flags.has(FLAG + prefix + name):
			return prefix + name
	var best := ""
	var high := -1
	var low := 32
	for name in TRAITS:
		var value := int(state.fate.get(name, 15))
		if (strong and value > high) or (not strong and value < low):
			best = name
		high = maxi(high, value)
		low = mini(low, value)
	return prefix + ("even" if high == low else best)


static func discoveries(state: WorldState) -> Array[String]:
	var out: Array[String] = []
	var level := stage(state)
	if level >= 1:
		var past: Dictionary = state.character.get("opening_past", {})
		out.append(past.id if past.get("id") in ["carrier", "broker", "courier"] else "first")
	if level >= 2:
		out.append(insight(state, true))
	if level >= 3:
		out.append(insight(state, false))
	return out


static func unread(state: WorldState) -> Array[String]:
	var out: Array[String] = []
	for id in discoveries(state):
		if not state.flags.has(FLAG + id):
			out.append(id)
	return out


static func choices(state: WorldState) -> Array[String]:
	var out: Array[String] = []
	if not CityLife.blocked_reason(state).is_empty() or stage(state) < 2:
		return out
	var choice := decision(state)
	if choice == "send" and not state.flags.has(FLAG + "reply"):
		if state.days_elapsed - int(state.memory_days.get(FLAG + "send", state.days_elapsed)) >= 14:
			out.append("reply")
	elif choice.is_empty():
		out.append(profession(state))
		out.append("send")
		var other := inherited(state)
		if not other.is_empty():
			out.append(other)
	return out


static func _note(id: String) -> Dictionary:
	return {"op":"field_note", "id":PREFIX + id, "remember":true, "reason":"traveller-memory"}


static func resolve(state: WorldState, executor: EffectExecutor, choice: String) -> bool:
	if not CityLife.blocked_reason(state).is_empty():
		return false
	var effects: Array = []
	for id in unread(state):
		effects.append(_note(id))
	if choice != "read":
		if choice not in choices(state):
			return false
		var role: String = state.character.archetype_id
		match choice:
			"send":
				if state.coins < 50:
					return false
				effects.append({"op":"coins", "value":-50, "reason":"letter-carriage"})
			"reply":
				effects.append({"op":"fate", "id":"rapport", "value":2, "reason":"family-letter"})
			"visit":
				effects.append({"op":"reputation", "value":2, "reason":"letter-of-introduction"})
			"copy":
				effects.append({"op":"fate", "id":JOBS[role], "value":1, "reason":"family-ledger"})
			"apprentice", "hire", "teach":
				effects.append(_note(craft(state)))
				if choice == "apprentice":
					effects.append({"op":"fate", "id":JOBS[role], "value":2, "reason":"apprenticeship"})
				elif choice == "hire":
					effects.append({"op":"coins", "value":250, "reason":"paid-demonstration"})
				else:
					effects.append({"op":"reputation", "value":2, "reason":"teaching"})
					effects.append({"op":"fate", "id":"rapport", "value":1, "reason":"teaching"})
		effects.append(_note(choice))
		if choice in ["apprentice", "hire", "teach"]:
			effects.append({"op":"days", "value":1, "reason":"trade-workshop"})
	if effects.is_empty():
		return false
	return executor.execute(state, effects).rejected.is_empty()
