extends RefCounted

## Optional city encounters. The id encodes the page the player read so a
## saved response survives even when the next offer has already changed.
const Life = preload("res://core/city/city_life.gd")
const PREFIX := "ev-trade:"
const JOBS := {
	"polo": "merchant", "merchant": "merchant", "steppe": "guide",
	"translator": "scribe", "scribe": "scribe", "healer": "healer",
	"cartographer": "guide", "battuta": "acolyte", "pilgrim-scholar": "scribe",
}

# Day fee, full contract fee before bonuses (fen), contract duration.
const TERMS := {
	"polo": [200, 500, 3], "merchant": [150, 700, 4],
	"steppe": [200, 600, 4], "cartographer": [150, 500, 3],
	"healer": [250, 500, 3], "translator": [200, 300, 2],
	"scribe": [150, 400, 3], "pilgrim-scholar": [150, 600, 4],
	"battuta": [200, 400, 3],
}

static func offer(state: WorldState) -> Dictionary:
	var role := String(state.character.get("archetype_id", ""))
	if not JOBS.has(role) or not Life.blocked_reason(state).is_empty():
		return {}
	var stage := "open"
	if state.flags.has("trade.settled"):
		stage = "work"
	elif state.flags.has("trade.started"):
		if state.flags.has("trade.origin." + state.city):
			return {}
		stage = "share" if state.flags.has("trade.share") else "cash"
	var id := PREFIX + role + ":" + stage + ":" + state.city
	if state.once_fired.has(id):
		return {}
	return page(id, state)

static func _premium(role: String, state: WorldState) -> bool:
	match role:
		"polo": return not state.goods.is_empty()
		"merchant": return not state.best_trade.is_empty()
		"steppe": return not state.retainers.is_empty()
		"translator": return state.languages.size() >= 3
		"scribe": return state.reputation("city", state.city) >= 2
		"healer": return state.days_elapsed >= 90
		"cartographer": return state.journey_legs.size() >= 4
		"battuta": return state.visited.size() >= 4
		"pilgrim-scholar": return not state.learned_divinations.is_empty()
	return false

static func page(id: String, state: WorldState) -> Dictionary:
	var parts := id.split(":")
	if parts.size() != 4 or not id.begins_with(PREFIX) or not JOBS.has(parts[1]):
		return {}
	var role := parts[1]
	var stage := parts[2]
	var key := "trade.%s.%s" % [role, stage]
	var choices := []
	match stage:
		"open":
			var start := ["trade.started", "trade.origin." + parts[3]]
			choices.append(_choice(key + ".a", 400, 1, start))
			choices.append(_choice(key + ".b", 100, 2, start + ["trade.share"]))
			for choice in choices:
				choice["next"] = "trade.next"
		"cash", "share":
			choices.append(_choice(key + ".a", 800 if stage == "share" else 200, 1, ["trade.settled"]))
			choices.append(_choice("trade." + role + ".favor", 0, 1, ["trade.settled", "trade.network"], 2))
			choices[1]["benefit"] = "trade.network"
			if stage == "share":
				var lesson := _choice("trade." + role + ".exchange", 0, 2, ["trade.settled", "trade.skill." + role])
				if role == "polo":
					lesson.effects.append({"op": "cargo_slots", "value": 1, "reason": "sample-case"})
				elif role == "translator":
					lesson.effects.append({"op": "language", "value": "arabic", "reason": "freight-terms"})
					lesson.effects.append({"op": "fate", "id": "rapport", "value": 2, "reason": "joint-bargain"})
				choices.append(lesson)
		"work":
			var bonus := 200 if _premium(role, state) else 0
			if state.flags.has("trade.network"):
				bonus += 100
			var terms: Array = TERMS[role]
			choices.append(_choice(key + ".a", terms[0], 1, []))
			choices.append(_choice(key + ".b", terms[1] + bonus, terms[2], [], 1))
		_: return {}
	return {"id": id, "kind": "site", "job": JOBS[role], "once": true,
		"trade_role": role, "title": key + ".title", "body": key + ".body", "choices": choices,
		"lore": {"origin": "authored"}}

static func _choice(key: String, pay: int, days: int, flags: Array, rep: int = 0) -> Dictionary:
	var effects := [{"op": "days", "value": days, "reason": key}]
	if pay > 0:
		effects.append({"op": "coins", "value": pay, "reason": key})
	if rep > 0:
		effects.append({"op": "reputation", "value": rep, "reason": key})
	for flag in flags:
		effects.append({"op": "flag", "value": flag, "reason": key})
	return {"label": key, "resultText": key + ".result", "effects": effects,
		"fee": pay, "standing": rep}
