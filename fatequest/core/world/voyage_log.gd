extends RefCounted

const FirstFour = preload("res://core/character/first_four.gd")

## Some older saves contain just the final encounter. Its receipt still
## closes the line, even if the opening and transition flags are absent.
static func completed(state: WorldState, opening: String) -> bool:
	var prefix := opening.trim_suffix("1")
	for suffix in endings(opening):
		if state.once_fired.get(prefix + suffix, false):
			return true
	return false


static func endings(opening: String) -> Array:
	return ["5aa", "5ab", "5ba", "5bb"] if opening.begins_with("ev-voyage-coast") else ["5ac", "5ad", "5bc", "5bd"]


static func started(state: WorldState, opening: String) -> bool:
	if state.once_fired.get(opening, false) or completed(state, opening):
		return true
	# Old saves may preserve just the next page or a later receipt.
	var prefix := opening.trim_suffix("1")
	var flag := "fl-" + prefix.trim_prefix("ev-")
	for step in ["2a", "2b", "3a", "3b", "4a", "4b"]:
		if state.flags.get(flag + step, false) or state.once_fired.get(prefix + step, false):
			return true
	for suffix in endings(opening):
		if state.flags.get(flag + suffix, false):
			return true
	return false


## Keep the original city index for old saves and one destination in the
## guide. Independent witnesses at the same quay each have their own receipt.
static func lead_sources(state: WorldState, opening: String, city: String) -> Array[String]:
	var sources: Array[String] = []
	var first: String = state.leads.get(opening, {}).get(city, "")
	if first.is_empty():
		return sources
	sources.append(first)
	for row in state.notebook:
		if row.kind == "lead" and row.id == opening and row.city == city and row.source not in sources:
			sources.append(row.source)
	return sources


## Only a transition flag can open the next page. A finished page is
## identified by its own once-only receipt, independently of old flags.
static func entries(state: WorldState, db: ContentDb, finished := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var records := state.once_fired if finished else state.flags
	var prefix := "ev-voyage-" if finished else "fl-voyage-"
	for key in records:
		if not str(key).begins_with(prefix) or not records[key]:
			continue
		var id := str(key) if finished else "ev-" + str(key).trim_prefix("fl-")
		if finished:
			if not id.get_slice("-", 3).begins_with("5"):
				continue
		elif state.once_fired.get(id, false) or completed(state, "ev-voyage-" + id.get_slice("-", 2) + "-1"):
			continue
		var event := db.get_record(id)
		if not event.is_empty():
			out.append(event)
	return out


static func first_id(event: Dictionary) -> String:
	return "ev-voyage-" + String(event.id).get_slice("-", 2) + "-1"


## Recover the choice that opened the current page, never its unread result.
## Require the previous scene to have fired. Partial older saves still have
## a usable destination even if the recap cannot be reconstructed.
static func previous_choice(scene: Dictionary, state: WorldState, db: ContentDb) -> Dictionary:
	var id := str(scene.get("id", ""))
	var step := id.get_slice("-", 3)
	if step.length() < 2 or step[0] not in ["2", "3", "4", "5"]:
		return {}
	var prev := "1" if step[0] == "2" else str(int(step[0]) - 1) + step[1]
	var source := id.trim_suffix(step) + prev
	if not state.once_fired.get(source, false):
		return {}
	var flag := "fl-" + id.trim_prefix("ev-")
	if not state.flags.get(flag, false):
		return {}
	var page := FirstFour.page(db.get_record(source), FirstFour.line_of(state.character), state.flags)
	if source == FirstFour.DOCK and state.flags.get(FirstFour.UNLOAD,false):
		return page.choices.back()
	if prev[0] in ["2", "3"] and page.has("personal") and state.flags.get("first." + id.get_slice("-", 2) + "." + prev, false):
		return page.choices[1]
	for choice in page.get("choices", []):
		for effect in choice.get("effects", []):
			if effect.op == "flag" and effect.value == flag:
				return choice
	return {}


## Ordered editorial cross-references from docs/VOYAGE_HANDOFFS.md.
## These are invitations, never transitions or permission to fire a scene.
const HANDOFFS := {
	"coast8":["south3","south2"], "coast4":["west1","coast6"], "west5":["west4"],
	"coast1":["coast4"], "coast3":["coast6","coast1"], "east1":["east4"], "south4":["coast7"],
	"east5":["east6"], "coast7":["coast8"], "inner5":["inner6"], "inner6":["inner7"],
	"coast2":["coast1"], "south1":["south2"], "coast11":["south3"], "south3":["south4"],
	"west1":["west2"], "west3":["west5"], "inner2":["inner3"],
	"coast5":["coast6"], "coast6":["west1"], "coast9":["south3"], "coast10":["inner4","coast11"],
	"coast12":["inner2"], "east2":["east1","east6"], "east3":["east4"], "east4":["east5"],
	"east6":["south1","south2"], "south2":["south3"], "south5":["west2"], "west2":["west3"],
	"west4":["west5"], "west6":["inner1"], "inner1":["inner2"], "inner3":["inner5"],
	"inner4":["inner5"], "inner7":["east1","east6"]
}


static func bookmark(kind: String, id := "") -> Dictionary:
	return {"op":"pursuit", "value":{"kind":kind,"id":id}, "reason":"personal-bookmark"}


static func on_choice(scene: Dictionary, state: WorldState, db: ContentDb) -> Array:
	var opening := first_id(scene)
	var current := state.pursuit
	var effects := []
	if scene.id == opening:
		# Preserve the sole legacy promise even if another opening is chosen
		# before the first explicit bookmark.
		if current.is_empty():
			var active := entries(state, db)
			if active.size() == 1:
				effects.append(bookmark("voyage", first_id(active[0])))
			elif active.is_empty():
				effects.append(bookmark("voyage", opening))
		elif current.get("kind") == "none" or (current.get("kind") == "lead" and current.get("id") == opening):
			# A resolved bookmark leaves room for the next accepted story.
			effects.append(bookmark("voyage", opening))
	elif String(scene.id).get_slice("-", 3).begins_with("5"):
		if current.get("id") == opening:
			effects.append(bookmark("none"))
		for line in HANDOFFS.get(opening.get_slice("-", 2), []):
			var id := "ev-voyage-%s-1" % line
			if started(state, id) or db.get_record(id).is_empty():
				continue
			# Local opening already investigated at the same site (e.g.
			# Kinsay). Two independent endings naming a distant contact
			# retain both witnesses instead of overwriting the first.
			if state.leads.get(id, {}).has(state.city) and id in db.get_record(state.city).get("sites", []):
				continue
			effects.append({"op":"lead","id":id,"value":scene.id,"reason":"heard-after-voyage"})
	return effects


static func pending(state: WorldState, db: ContentDb, opening: String) -> Dictionary:
	for scene in entries(state, db):
		if first_id(scene) == opening:
			return scene
	return {}


## Find the origin, never a future title or the branch of a scene not yet read.
static func local_leads(state: WorldState, db: ContentDb) -> Array[String]:
	var out: Array[String] = []
	for id in db.get_record(state.city).get("sites", []):
		if not str(id).begins_with("ev-voyage-"):
			continue
		var opening := first_id(db.get_record(id))
		if opening not in out and not started(state, opening):
			out.append(opening)
	return out


## A passing witness can point to an opening at the other end of one
## known outward road. The list contains no unopened intermediate acts.
static func nearby(state: WorldState, travel: Travel) -> Array[String]:
	var openings: Array[String] = []
	for road in travel.routes_from(state.city):
		if not travel.is_route_known(road, state):
			continue
		var dest := travel.other_end(road, state.city)
		for id in travel.db.get_record(dest).get("sites", []):
			if str(id).begins_with("ev-voyage-") and str(id).ends_with("-1") \
					and not started(state, id) and id not in openings:
				openings.append(id)
	openings.sort()
	return openings


static func investigate(state: WorldState, travel: Travel, opening: String, source: String) -> bool:
	if not CityLife.blocked_reason(state).is_empty() or source not in ["person", "record"]:
		return false
	if opening not in local_leads(state, travel.db) and opening not in nearby(state, travel):
		return false
	if state.leads.get(opening, {}).has(state.city):
		return false
	var dest: String = travel.db.get_record(opening).when.cities[0]
	travel.executor.execute(state, [
		{"op":"lead","id":opening,"value":source,"reason":"local-account"},
		{"op":"reveal_city","value":dest,"reason":"named-in-account"}])
	return true
