extends RefCounted

## A story belongs to one named traveller and itinerary, never to an
## occupation alone. Other travellers may still play the public voyage.
const PEOPLE := {
	"east5": {"person":"person-lin-an", "name":"person.lin_an", "role":"cartographer", "past":"courier", "from":"caiju", "to":"kinsay"},
	"coast1": {"person":"person-matteo", "name":"person.matteo", "role":"polo", "past":"broker", "from":"venice", "to":"florence"},
	"coast9": {"person":"person-tashi", "name":"person.tashi", "role":"healer", "past":"carrier", "from":"goa", "to":"cranganore"},
	"coast8": {"person":"person-fatima", "name":"person.fatima", "role":"merchant", "past":"courier", "from":"malindi", "to":"sofala"},
}
const BOOK := "user://completed_voyage.cfg"


static func slate(db: ContentDb, rng: Rng) -> Array:
	var out := []
	var era := db.get_record("era-1325")
	for line in PEOPLE:
		var who: Dictionary = PEOPLE[line]
		var base := db.get_record(who.role)
		var role := CharacterGenerator.regional_role(base)
		if line == "east5":
			role.start = who.from
			role.knownCities = [who.from, "chinghianfu"]
			role.knownRoutes = ["rt-caiju-chinghianfu"]
			role.goal = {"type":"reach", "target":who.to}
		role.name = role_name(line, role.name)
		var past := CharacterGenerator.OPENING_PASTS.find_custom(func(p): return p.id == who.past)
		assert(past >= 0)
		var candidate := CharacterGenerator.generate_candidate(role, era, rng.fork(line),
			out.size(), db.get_record(who.person), CharacterGenerator.OPENING_PASTS[past])
		candidate["first_line"] = line
		out.append(candidate)
	return out


static func role_name(line: String, fallback: String) -> String:
	return "first.coast1.role" if line == "coast1" else fallback


static func line_of(character: Dictionary) -> String:
	var line := str(character.get("first_line", ""))
	var who: Dictionary = PEOPLE.get(line, {})
	if who.is_empty() or character.get("person_name") != who.name:
		return ""
	var goal = character.get("goal")
	if not goal is Dictionary or goal.get("target") != who.to or goal.get("type") != "reach":
		return ""
	if character.get("archetype_id", character.get("id")) != who.role:
		return ""
	return line if character.get("start_city", character.get("start")) == who.from else ""


static func opening(line: String) -> String:
	return "ev-voyage-" + line + "-1"


static func task_key(scene_id: String) -> String:
	var line := scene_id.get_slice("-", 2)
	var stage := scene_id.get_slice("-", 3)
	if line not in PEOPLE or not scene_id.begins_with("ev-voyage-") or stage.is_empty():
		return ""
	return "ui.track.clue." + line if stage == "1" else "first." + line + "." + stage + ".todo"


static func finished(state: WorldState) -> bool:
	var line := line_of(state.character)
	if line.is_empty() or PEOPLE[line].to not in state.visited or not state.once_fired.get(opening(line), false):
		return false
	var stem := opening(line).trim_suffix("1")
	for suffix in ["5ac", "5ad", "5bc", "5bd"] if line == "east5" else ["5aa", "5ab", "5ba", "5bb"]:
		if not state.once_fired.get(stem + suffix, false):
			continue
		for stage in ["2", "3", "4"]:
			if not state.once_fired.get(stem + stage + suffix[1], false):
				return false
		return true
	return false


static func unlocked() -> bool:
	var book := ConfigFile.new()
	return book.load(BOOK) == OK and book.get_value("journey", "completed", "") in PEOPLE


## Write only after a successful checkpoint. Loading a finished slot also
## restores the entitlement if a player copied the save to a new device.
static func register_clear(state: WorldState) -> bool:
	if not finished(state):
		return false
	if unlocked():
		return true
	var book := ConfigFile.new()
	book.set_value("journey", "completed", line_of(state.character))
	return book.save(BOOK) == OK


static func other_names(db: ContentDb) -> Array:
	var out := []
	for person in db.get_table("character_names"):
		if not PEOPLE.values().any(func(who): return who.person == person.id):
			out.append(person)
	return out


## The two middle stops each have an extra professional action. It still
## performs the public handoff and preserves every route and branch flag.
static func page(event: Dictionary, line: String, flags: Dictionary) -> Dictionary:
	var id: String = event.get("id", "")
	if line not in PEOPLE or not id.begins_with("ev-voyage-" + line + "-") or event.has("personal"):
		return event
	var ev := event.duplicate(true)
	var step := id.get_slice("-", 3)
	var prefix := "first." + line + "."
	ev["personal"] = prefix + "intro" if step == "1" else ""
	if step[0] in ["3","4"]:
		var previous := prefix + str(int(step[0]) - 1) + step[1]
		if flags.get(previous, false):
			ev.personal = previous + ".echo"
	if step[0] in ["2","3"] and ev.choices.size() == 1:
		var choice: Dictionary = ev.choices[0].duplicate(true)
		var key := prefix + step
		choice.label = key + ".act"
		choice["next"] = choice.resultText
		choice.resultText = key + ".result"
		choice.effects.append({"op":"flag", "value":key, "reason":"personal-work"})
		choice.effects.append({"op":"days", "value":1, "reason":"personal-work"})
		choice.effects.append({"op":"reputation", "value":1, "reason":"personal-work"})
		ev.choices.append(choice)
	if step.begins_with("5"):
		var effort := int(flags.get(prefix + "2" + step[1], false)) + int(flags.get(prefix + "3" + step[1], false))
		ev.choices[0]["next"] = prefix + "end" + str(effort)
	return ev
