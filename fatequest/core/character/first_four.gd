extends RefCounted

## A story belongs to one named traveller and itinerary, never to an
## occupation alone. Other travellers may still play the public voyage.
const STARTERS := ["east5", "coast1", "coast9", "coast8"]
const PEOPLE := {
	"east5": {"person":"person-lin-an", "name":"person.lin_an", "role":"cartographer", "past":"courier", "from":"caiju", "to":"kinsay"},
	"coast1": {"person":"person-matteo", "name":"person.matteo", "role":"polo", "past":"broker", "from":"venice", "to":"florence"},
	"coast9": {"person":"person-tashi", "name":"person.tashi", "role":"healer", "past":"carrier", "from":"goa", "to":"cranganore"},
	"coast8": {"person":"person-fatima", "name":"person.fatima", "role":"merchant", "past":"courier", "from":"malindi", "to":"sofala"},
	"coast2": {"person":"person-lucia", "name":"person.lucia", "role":"polo", "past":"broker", "from":"london", "to":"venice"},
	"coast4": {"person":"person-niccolo", "name":"person.niccolo", "role":"polo", "past":"courier", "from":"ragusa", "to":"marseille"},
	"inner6": {"person":"person-yaqub", "name":"person.yaqub", "role":"steppe", "past":"courier", "from":"lop", "to":"caracoron"},
	"west3": {"person":"person-yuhannan", "name":"person.yuhannan", "role":"steppe", "past":"carrier", "from":"tripolis", "to":"trapezus"},
	"inner7": {"person":"person-mariam", "name":"person.mariam", "role":"steppe", "past":"courier", "from":"caracoron", "to":"cambaluc"},
	"coast7": {"person":"person-yusuf", "name":"person.yusuf", "role":"merchant", "past":"broker", "from":"aden", "to":"malindi"},
	"south3": {"person":"person-hamid", "name":"person.hamid", "role":"merchant", "past":"carrier", "from":"coilum", "to":"cambaet"},
	"east6": {"person":"person-chen-yuan", "name":"person.chen_yuan", "role":"cartographer", "past":"courier", "from":"kinsay", "to":"chamba"},
	"east2": {"person":"person-shen-qing", "name":"person.shen_qing", "role":"cartographer", "past":"carrier", "from":"sindafu", "to":"cambaluc"},
	"west1": {"person":"person-ahmad", "name":"person.ahmad", "role":"battuta", "past":"broker", "from":"alexandria", "to":"accon"},
	"coast5": {"person":"person-zaynab", "name":"person.zaynab", "role":"pilgrim-scholar", "past":"broker", "from":"tangier", "to":"tlemcen"},
	"coast6": {"person":"person-hasan", "name":"person.hasan", "role":"pilgrim-scholar", "past":"courier", "from":"algiers", "to":"tripoli-libya"},
	"coast11": {"person":"person-bodhi", "name":"person.bodhi", "role":"translator", "past":"carrier", "from":"satgaon", "to":"coilum"},
	"inner5": {"person":"person-dorje", "name":"person.dorje", "role":"healer", "past":"carrier", "from":"cascar", "to":"lop"},
	"east1": {"person":"person-li-ming", "name":"person.li_ming", "role":"scribe", "past":"courier", "from":"chandu", "to":"linju"},
	"east3": {"person":"person-wang-de", "name":"person.wang_de", "role":"scribe", "past":"carrier", "from":"cachanfu", "to":"paukin"},
}
const BOOK := "user://completed_voyage.cfg"


static func slate(db: ContentDb, rng: Rng) -> Array:
	var out := []
	for line in STARTERS:
		out.append(candidate(db, rng.fork(line), line, out.size()))
	return out


## Named journeys use the profession's skills and supplies, but only the
## knowledge of this opening. Regional/free starts keep their own backgrounds.
static func candidate(db: ContentDb, rng: Rng, line: String, index := 0) -> Dictionary:
	if line not in PEOPLE:
		return {}
	var who: Dictionary = PEOPLE[line]
	var role := db.get_record(who.role).duplicate(true)
	var first := db.get_record(opening(line))
	role["regional"] = true
	role.start = who.from
	role.knownCities = [who.from]
	role.knownRoutes = []
	for effect in first.choices[0].effects:
		match effect.op:
			"reveal_city": role.knownCities.append(effect.value)
			"reveal_route": role.knownRoutes.append(effect.value)
	role.goal = {"type":"reach", "target":who.to}
	role.name = role_name(line, role.name)
	role.description = "first." + line + ".origin"
	role.obsession = "first." + line + ".task"
	var past := CharacterGenerator.OPENING_PASTS.find_custom(func(p): return p.id == who.past)
	assert(past >= 0)
	var result := CharacterGenerator.generate_candidate(role, db.get_record("era-1325"), rng,
		index, db.get_record(who.person), CharacterGenerator.OPENING_PASTS[past])
	result["first_line"] = line
	return result


static func role_name(line: String, fallback: String) -> String:
	if line == "coast1" or (line in PEOPLE and line not in STARTERS):
		return "first." + line + ".role"
	return fallback


static func line_for_person(person: String) -> String:
	for line in PEOPLE:
		if PEOPLE[line].person == person:
			return line
	return ""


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
	if not scene_id.begins_with("ev-voyage-") or line.is_empty() or stage.is_empty():
		return ""
	if stage == "1":
		return "ui.track.clue." + line
	if line in STARTERS:
		return "first." + line + "." + stage + ".todo"
	return "ui.track.task." + line + "." + stage


static func finished(state: WorldState) -> bool:
	var line := line_of(state.character)
	if line.is_empty() or PEOPLE[line].to not in state.visited or not state.once_fired.get(opening(line), false):
		return false
	var stem := opening(line).trim_suffix("1")
	for suffix in ["5ac", "5ad", "5bc", "5bd"] if not line.begins_with("coast") else ["5aa", "5ab", "5ba", "5bb"]:
		if not state.once_fired.get(stem + suffix, false):
			continue
		for stage in ["2", "3", "4"]:
			if not state.once_fired.get(stem + stage + suffix[1], false):
				return false
		return true
	return false


static func unlocked() -> bool:
	var book := ConfigFile.new()
	return book.load(BOOK) == OK and book.get_value("journey", "completed", "") in STARTERS


## Write only after a successful checkpoint. Loading a finished slot also
## restores the entitlement if a player copied the save to a new device.
static func register_clear(state: WorldState) -> bool:
	if line_of(state.character) not in STARTERS or not finished(state):
		return false
	if unlocked():
		return true
	var book := ConfigFile.new()
	book.set_value("journey", "completed", line_of(state.character))
	return book.save(BOOK) == OK


static func other_names(db: ContentDb) -> Array:
	var out := []
	for person in db.get_table("character_names"):
		var line := line_for_person(person.id)
		if not line.is_empty() and line not in STARTERS:
			out.append(person)
	return out


## The two middle stops each have an extra professional action. It still
## performs the public handoff and preserves every route and branch flag.
static func page(event: Dictionary, line: String, flags: Dictionary) -> Dictionary:
	var id: String = event.get("id", "")
	if event.has("personal") or event.has("ferry"):
		return event
	if line not in PEOPLE or not id.begins_with("ev-voyage-" + line + "-"):
		return _ferry(event,flags)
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
		# Only the two actions on the chosen branch can belong to this ending.
		var second := prefix + "2" + step[1]
		var third := prefix + "3" + step[1]
		var worked_second: bool = flags.get(second, false)
		var worked_third: bool = flags.get(third, false)
		if worked_second != worked_third:
			ev.choices[0]["next"] = (second if worked_second else third) + ".end"
		else:
			ev.choices[0]["next"] = prefix + ("end2" if worked_second else "end0")
	return _ferry(ev, flags)


## Append after any professional action, preserving both old notebook indices.
## Old saves lack the new flag and keep their original reckoning.
const UNLOAD := "first.east5.unload"
const CROSSING := "rt-suju-chinghianfu"
const BOARDED := "first.east5.boarded"
const PASSED_ON := "first.east5.passed_on"
const DOCK := "ev-voyage-east5-2b"
const SETTLEMENTS := ["ev-voyage-east5-4b", "ev-voyage-east5-5bc", "ev-voyage-east5-5bd"]


# The tally survives saves and the final reckoning. The two seats are
# only available on the next departure, never on a return journey.
static func seats_reserved(state: WorldState) -> bool:
	return state.city == "chinghianfu" and state.flags.get(UNLOAD, false) \
		and not state.flags.get(BOARDED, false) and not state.flags.get(PASSED_ON, false) \
		and not state.once_fired.get("ev-voyage-east5-3b", false)


static func _ferry(event: Dictionary, flags: Dictionary) -> Dictionary:
	var id: String = event.get("id","")
	var honest: bool = flags.get(UNLOAD,false)
	if id != DOCK and not (honest and id in SETTLEMENTS):
		return event
	var page_copy := event.duplicate(true)
	page_copy["ferry"] = true
	if id == DOCK:
		var extra: Dictionary = event.choices[0].duplicate(true)
		extra.label = "ferry.unload"
		extra.resultText = "ferry.work"
		extra.effects.append({"op":"flag","value":UNLOAD,"reason":"ferry-work"})
		page_copy.choices.append(extra)
	else:
		var step := id.get_slice("-",3)
		page_copy.body = "ferry."+step+".body"
		if step == "4b":
			page_copy.choices[1].resultText = "ferry.4b.notice"
		elif flags.get(PASSED_ON, false):
			page_copy.body = "ferry."+step+".shared"
			page_copy.choices[0].label = "ferry."+step+".act"
			page_copy.choices[0].resultText = "ferry."+step+".sent"
		else:
			page_copy.choices[0].label = "ferry."+step+".act"
			page_copy.choices[0].resultText = "ferry."+step+".end"
	return page_copy
