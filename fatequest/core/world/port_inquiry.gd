extends RefCounted

## "kiln" in docs/research/exploration. The shop, basket and family are
## fictional. Neither an export mark nor the Kilwa sherd identifies a kiln.
const METHODS := ["chart", "ledger", "interpret", "crew", "trust", "sample", "crate_help", "pay", "wait"]
const ORIGINS := ["shop", "dehua", "unknown"]
const LOADINGS := ["zayton", "fuju", "unset"]
const OMENS := ["holy", "yin", "laugh"]
const FEE := 200
const LETTER_DAYS := 12
const LATE_DAYS := 30


static func seen(state: WorldState, fact: String) -> bool:
	return bool(state.flags.get("field.port." + fact, false))


static func _marked(state: WorldState, key: String) -> bool:
	return bool(state.flags.get("port." + key, false))


static func choice(state: WorldState, options: Array) -> String:
	for key in options:
		if _marked(state, key):
			return key
	return ""


static func available(state: WorldState) -> bool:
	if not CityLife.blocked_reason(state).is_empty():
		return false
	return state.city == "zayton" or (state.city == "fuju" and seen(state, "post")) \
		or (state.city == "kilwa" and seen(state, "review"))


static func letter_age(state: WorldState) -> int:
	# Use the delivery clock, never a readable or inherited notebook row.
	var key := "field.port.repost" if seen(state, "repost") else "field.port.post"
	var posted: Variant = state.memory_days.get(key)
	if not seen(state, "post") or not (posted is int or posted is float):
		return -1
	if posted < 0 or posted > state.days_elapsed or int(posted) != posted:
		return -1
	return state.days_elapsed - int(posted)


static func replied(state: WorldState) -> bool:
	return seen(state, "answer") or seen(state, "late")


static func _method(state: WorldState, action: String) -> bool:
	var role := str(state.character.get("archetype_id", ""))
	match action:
		"chart": return role == "cartographer"
		"ledger": return role in ["merchant", "polo"]
		"interpret": return role == "translator"
		"crew":
			for companion in state.retainers:
				if companion.get("present", true) and not str(companion.get("id", "")).is_empty():
					return true
		"sample":
			for good in ["porcelain", "dehua-porcelain"]:
				if state.goods.get(good, 0) > 0 and state.purchases.get(good, {}).has("unit"):
					return true
		"trust": return state.reputation("city", "zayton") >= 2
		"crate_help": return seen(state, "crate")
		"pay": return state.coins >= FEE
		"wait": return true
	return false


static func can(state: WorldState, action: String) -> bool:
	if not available(state) or seen(state, action):
		return false
	if state.city == "kilwa":
		return action == "island"
	if state.city == "fuju":
		if replied(state):
			return false
		var age := letter_age(state)
		match action:
			"repost": return age < 0
			"names": return true
			"wrong": return seen(state, "names")
			"answer": return seen(state, "names") and age >= LETTER_DAYS and age <= LATE_DAYS
			"late": return seen(state, "names") and age > LATE_DAYS
		return false
	if action in ORIGINS or action in LOADINGS:
		return seen(state, "mark") and not _marked(state, action)
	if action in METHODS:
		return seen(state, "mark") and not seen(state, "porter") and _method(state, action)
	match action:
		"mark": return true
		"mat", "seller", "workshop": return seen(state, "mark")
		"memory": return seen(state, "porter")
		"date_receipt", "date_office":
			return seen(state, "memory") and (seen(state, "song") or seen(state, "yuan")) and not seen(state, "date_office")
		"song", "yuan":
			var era := "yuan" if WorldClock.new(state.jdn).year() > 1278 else "song"
			return seen(state, "mark") and action == era
		"cups":
			return seen(state, "mark") and not seen(state, "porter") and "jiaobei" in state.learned_divinations \
				and DivinationRegistry.has("jiaobei") and not OMENS.any(func(k): return seen(state, k))
		"review":
			return seen(state, "mat") and seen(state, "porter") and seen(state, "seller") \
				and not choice(state, ORIGINS).is_empty() and not choice(state, LOADINGS).is_empty()
		"post", "decline": return seen(state, "review") and not seen(state, "post") and not seen(state, "decline")
		"reunion": return replied(state)
	return false


static func _note(id: String) -> Dictionary:
	return {"op":"field_note", "id":"port." + id, "reason":"port-inquiry",
		"remember":id in ["post", "repost"]}


static func _mark(key: String, op := "flag") -> Dictionary:
	return {"op":op, "value":"port." + key, "reason":"port-worksheet"}


static func act(state: WorldState, executor: EffectExecutor, action: String) -> bool:
	if not can(state, action):
		return false
	var effects := []
	if action in ORIGINS or action in LOADINGS:
		var previous := choice(state, ORIGINS if action in ORIGINS else LOADINGS)
		if not previous.is_empty():
			effects.append(_mark(previous, "unflag"))
			if not seen(state, "revised"):
				effects.append(_note("revised"))
		effects.append(_mark(action))
		if not seen(state, "draft_" + action):
			effects.append(_note("draft_" + action))
	elif action in METHODS:
		effects.append(_mark(action))
		effects.append(_note("porter"))
		if action == "pay":
			effects.append({"op":"coins", "value":-FEE, "reason":"hire-a-relief-porter"})
		elif action == "wait":
			effects.append({"op":"days", "value":2, "reason":"wait-for-porter"})
	elif action == "cups":
		var ctx := DivinationContext.new(state, Rng.new(state.seed).fork("port:wharf:" + str(state.jdn)))
		ctx.question = "risk"
		ctx.subject = state.city
		ctx.jdn = state.jdn
		var reading := DivinationRegistry.cast("jiaobei", ctx)
		if reading.is_empty():
			return false
		effects.append_array(reading.effects)
		effects.append(_note(reading.raw.outcome))
	else:
		effects.append(_note(action))
		match action:
			"post":
				effects.append({"op":"reveal_city", "value":"fuju", "reason":"address-on-family-letter"})
			"reunion":
				effects.append({"op":"reputation", "value":1, "reason":"returned-with-family-reply"})
			"workshop":
				effects.append({"op":"days", "value":1, "reason":"visit-ceramic-workshop"})
	# Reject the entire action before charging, including any stale field note.
	if not executor.preview(state, effects).rejected.is_empty():
		return false
	return executor.execute(state, effects).rejected.is_empty()


static func context_key(state: WorldState, event_id: String, result: bool) -> String:
	if event_id == "ev-zayton-entry" and not result:
		return "ui.port.context.basket"
	if event_id == "ev-zayton-harbour" and result and seen(state, "review"):
		return "ui.port.context.harbour"
	if event_id == "ev-fuju-entry" and not result:
		return "ui.port.context.letter" if seen(state, "post") and not replied(state) else "ui.port.context.fuju"
	if event_id == "ev-kilwa-entry" and not result and seen(state, "review"):
		return "ui.port.context.kilwa"
	if event_id == "ev-aden-entry" and not result:
		return "ui.port.context.aden"
	if event_id == "ev-ormus-entry" and not result:
		# See P1_PORT_TIMELINES.md. Use a neutral account for the uncertain interval.
		var year := WorldClock.new(state.jdn).year()
		if year < 1296:
			return "ui.port.context.old_port"
		return "ui.port.context.new_port" if year >= 1325 else "ui.port.context.crossing"
	if event_id == "ev-thread-zayton-return" and not result and replied(state) and not seen(state, "reunion"):
		return "ui.port.context.return"
	return ""
