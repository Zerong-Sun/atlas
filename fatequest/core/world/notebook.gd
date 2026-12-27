extends RefCounted

## A personal account of decisions that were actually taken. Never use the
## notebook as a trigger, payment ledger or source of unlocks.
const FirstFour = preload("res://core/character/first_four.gd")
const Trades = preload("res://core/character/trade_stories.gd")
const LAST_CIVIL_DAY := 5373484  # 9999-12-31
const QUOTE_MEDIA := ["seen", "reported_high", "reported_low", "guess_high",
	"guess_low", "request", "letter", "verified"]
const SOUNDINGS := {
	"trace":"kilwa", "lines":"kilwa", "tides":"kilwa", "checked":"kilwa",
	"ends":"sofala", "hours":"sofala", "keeper":"sofala", "copy":"sofala",
	"message":"sofala", "report":"sofala",
}


static func valid_field(id: String) -> bool:
	if id.begins_with("companion.npc-"):
		return id.get_slice_count(".")==2
	if id.begins_with("craft."):
		return preload("res://core/city/craft.gd").valid(id)
	if id.begins_with("trail."):
		var fact := id.trim_prefix("trail.")
		return fact in preload("res://core/city/wayside.gd").NOTES or preload("res://core/city/passage_help.gd").valid(fact)
	if id.begins_with("link."):
		return preload("res://core/city/story_links.gd").valid(id)
	if id.begins_with("visit."):
		return preload("res://core/city/story_visit.gd").valid(id)
	if id.begins_with("local."):
		return preload("res://core/city/neighbours.gd").valid(id)
	if id in preload("res://core/narrative/field_sheets.gd").LOCAL.values():
		return true
	if id.begins_with("compare."):
		return id.get_slice_count(".") == 3 and (id.get_slice(".", 1) in FirstFour.STARTERS or id.get_slice(".", 1) in preload("res://core/narrative/field_sheets.gd").PAIRS) \
				and id.get_slice(".", 2) in ["a", "b"]
	if id.begins_with("work."):
		return id.get_slice_count(".") == 3 and id.get_slice(".", 1) in FirstFour.STARTERS \
				and id.get_slice(".", 2) in ["proof", "used_a", "used_b", "local"]
	if id.get_slice(".", 0) not in ["east", "port", "handoff", "journey"] or not id.contains("."):
		return false
	for part in id.split("."):
		if not part.is_valid_identifier():
			return false
	return true


static func entry(kind: String, id: String, city: String, jdn := 0, choice := -1, source := "") -> Dictionary:
	return {"kind":kind, "id":id, "city":city, "jdn":jdn, "choice":choice, "source":source}


## Optional save extension. Reject a bad row without losing unrelated progress.
static func restore(rows: Variant, latest_jdn := LAST_CIVIL_DAY) -> Array:
	var out := []
	var seen := {}
	if rows is Array:
		for row in rows:
			if not row is Dictionary or row.get("kind") not in ["event", "lead", "soundings", "route", "field", "wish", "achievement", "quote"]:
				continue
			if not row.get("id") is String or row.id.is_empty() or not row.get("city") is String:
				continue
			if row.kind in ["wish", "achievement"]:
				if row.id not in ["reach", "network"] or row.city.is_empty() or not row.get("source") is String or row.source.is_empty():
					continue
			if row.kind == "field" and not valid_field(row.id):
				continue
			if row.kind == "lead" and not is_opening(row.id):
				continue
			if row.kind == "route" and not row.id.begins_with("rt-"):
				continue
			if row.kind == "event" and not row.id.begins_with("ev-"):
				continue
			if row.kind == "soundings" and row.id not in SOUNDINGS:
				continue
			var choice: Variant = row.get("choice", -1)
			var date: Variant = row.get("jdn", 0)
			if not (choice is int or choice is float) or not (date is int or date is float):
				continue
			var source: Variant = row.get("source", "")
			if not source is String or date < 0 or date > latest_jdn or int(date) != date or int(choice) != choice:
				continue
			var note := entry(row.kind, row.id, row.city, int(date), maxi(-1, int(choice)), source)
			if row.kind == "event" and row.id.begins_with("ev-voyage-"):
				for field in ["legs","closed"]:
					var count = row.get(field)
					var earliest := int(date) if field == "closed" else 0
					var latest := latest_jdn if field == "closed" else LAST_CIVIL_DAY
					if (count is int or count is float) and earliest <= count and count <= latest and int(count) == count:
						note[field] = int(count)
			if row.kind == "field" and row.id.begins_with("craft.") and row.has("deal"):
				var price: Variant = row.deal
				if (price is int or price is float) and price > 0 and price <= EffectExecutor.COIN_MAX \
						and int(price) == price and int(price) % 50 == 0:
					note["deal"] = int(price)
			if row.kind in ["event","field"] and row.has("coin_delta"):
				var delta: Variant = row.coin_delta
				if (delta is int or delta is float) and absf(float(delta)) <= EffectExecutor.COIN_MAX \
						and delta != 0 and int(delta) == delta and int(delta) % 50 == 0:
					note["coin_delta"] = int(delta)
			if row.kind == "quote":
				var medium: Variant = row.get("medium")
				if medium not in QUOTE_MEDIA or row.city.is_empty() or source.is_empty() or date <= 0:
					continue
				if (medium == "request" and choice != 0) or (medium != "request" and (choice <= 0 or int(choice) % 50 != 0)):
					continue
				note["medium"] = medium
			if not seen.has(note):
				seen[note] = true
				out.append(note)
	return out


## A branch flag can identify a decision even if the next scene was never
## visited. Never infer an option from the event title or from available funds.
static func _legacy_choice(state: WorldState, event: Dictionary) -> int:
	var id: String = event.id
	if id == FirstFour.DOCK and state.flags.get(FirstFour.UNLOAD,false):
		return 2 if FirstFour.line_of(state.character) == "east5" else 1
	# Both actions reach the same city. Only the personal flag identifies
	# the extra work when an older save has lost its dated notebook row.
	if id.begins_with("ev-voyage-") and id.get_slice("-", 3) in ["2a", "2b", "3a", "3b"]:
		var line := FirstFour.line_of(state.character)
		if line == id.get_slice("-", 2) and state.flags.get("first." + line + "." + id.get_slice("-", 3), false):
			return 1
	var found := -1
	for index in event.choices.size():
		var known := false
		if id.begins_with("ev-thread-"):
			known = state.flags.get("thread.choice.%s.%d" % [id.trim_prefix("ev-thread-"), index], false)
		elif id.begins_with("ev-voyage-"):
			for effect in event.choices[index].get("effects", []):
				if effect.op == "flag" and str(effect.value).begins_with("fl-voyage-") and state.flags.get(effect.value, false):
					known = true
		if known:
			if found >= 0:
				return -1
			found = index
	return found


## Dated entries are in reverse commit order, including choices on the same
## day. Put identifiable records from older saves at the end, explicitly
## undated. Reading this view never writes back to the world or to the save.
static func entries(state: WorldState, db: ContentDb) -> Array:
	var out := state.notebook.duplicate(true)
	out.reverse()
	var seen := {}
	for row in out:
		seen[_key(row.kind, row.id, row.city, row.source)] = true
	var ids := state.once_fired.keys()
	ids.sort()
	for id in ids:
		if not state.once_fired[id] or seen.has(_key("event", id, "")):
			continue
		var trade: bool = id.begins_with(Trades.PREFIX)
		var event := Trades.page(id, state) if trade else db.get_record(id)
		if not event.has("choices") or not event.has("title"):
			continue
		var places: Array = event.get("when", {}).get("cities", [])
		var city := str(places[0]) if places.size() == 1 else ""
		if trade:
			city = id.get_slice(":", 3)
		out.append(entry("event", id, city, 0, _legacy_choice(state, event)))
	for opening in state.leads:
		if not is_opening(opening) or not db.get_record(opening).has("choices"):
			continue
		for city in state.leads[opening]:
			var source := str(state.leads[opening][city])
			if not seen.has(_key("lead", opening, city, source)):
				out.append(entry("lead", opening, city, 0, -1, source))
	for fact in SOUNDINGS:
		if state.flags.get("soundings." + fact, false) and not seen.has(_key("soundings", fact, "")):
			var city: String = SOUNDINGS[fact]
			if fact == "copy":
				# After the Sofala finale copies are also available on Kilwa.
				# The old flag alone no longer proves where one was obtained.
				for id in ids:
					if id.begins_with("ev-voyage-coast8-5") and state.once_fired[id]:
						city = ""
						break
			out.append(entry("soundings", fact, city))
	return out


static func is_opening(id: String) -> bool:
	return id.begins_with("ev-voyage-") and id.ends_with("-1") and id.get_slice_count("-") == 4 and not id.get_slice("-", 2).is_empty()


static func _key(kind: String, id: String, city: String, source := "") -> String:
	return kind + "/" + id + ("/" + city + "/" + source if kind == "lead" else "")
