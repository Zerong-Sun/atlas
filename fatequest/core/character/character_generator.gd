class_name CharacterGenerator
extends RefCounted

## Builds the opening slate without touching WorldState.
##
## A candidate is a complete snapshot: era, identity, birth date, starting
## knowledge and fate values all come from the same named RNG branch.  The desk
## shows only the public introduction. World creation uses the complete
## snapshot without rolling any of its hidden fields a second time.

const DEFAULT_AGE_MIN := 18
const DEFAULT_AGE_MAX := 60
const FATE_KEYS := ["travel", "rapport", "wealth"]

# Deal these separately from heritage and occupation. Coin adjustments are
# in fen. The poorest authored start still keeps 12 silver after buying bags.
const OPENING_PASTS := [
	{"id": "carrier", "coins": -800, "cargo": 2, "travel": 0},
	{"id": "broker", "coins": 1600, "cargo": -1, "travel": 0},
	{"id": "courier", "coins": -500, "cargo": 0, "travel": 4},
]


static func generate_slate(archetypes: Array, eras: Array, names: Array, rng: Rng,
		count: int = 3) -> Array:
	if archetypes.is_empty() or eras.is_empty() or names.is_empty() or count <= 0:
		return []
	# One draw is one historical moment. Its three choices must be comparable
	# contemporaries, rather than travellers from different centuries.
	var viable_eras: Array = []
	for era in eras:
		var cultures := {}
		for archetype in archetypes:
			var available_eras: Array = archetype.get("availableEras", [])
			if not available_eras.is_empty() and era.get("id", "") not in available_eras:
				continue
			var culture := String(archetype.get("culture", ""))
			if culture.is_empty() or String(archetype.get("id", "")).is_empty():
				continue
			for person in names:
				if person.get("culture", "") == culture \
					and person.get("faith", "") == archetype.get("faith", "") \
					and not String(person.get("name", "")).is_empty():
					cultures[culture] = true
					break
		if cultures.size() >= count:
			viable_eras.append(era)
	if viable_eras.is_empty():
		return []
	var era: Dictionary = rng.fork("era").pick(viable_eras)
	var pool := rng.fork("archetype-order").shuffle(archetypes)
	# Keep the historical vignettes intact. On the ordinary three-card desk,
	# offer a second itinerary for these trades without doubling their odds.
	if count == 3:
		pool = pool.duplicate()
		for i in pool.size():
			var role: Dictionary = pool[i]
			if role.has("regionalStart") and rng.fork("itinerary:" + role.id).next_int(3) != 0:
				pool[i] = regional_role(role)
	var out: Array = []
	var used_cultures := {}
	var used_names := {}
	var used_starts := {}
	# Keep single-person vignettes on their authored kits. For a three-way
	# draw, prefer different departure cities before considering repeats.
	var deal := rng.fork("opening-pasts").shuffle(OPENING_PASTS) if count == 3 else []
	for position in range(pool.size() * 2):
		var archetype: Dictionary = pool[position % pool.size()]
		if position < pool.size() and used_starts.has(archetype.get("start", "")):
			continue
		if out.size() >= count:
			break
		var available_eras: Array = archetype.get("availableEras", [])
		if not available_eras.is_empty() and era.get("id", "") not in available_eras:
			continue
		var culture := String(archetype.get("culture", ""))
		if culture.is_empty() or String(archetype.get("id", "")).is_empty() \
			or used_cultures.has(culture):
			continue
		var available_names: Array = []
		for person in names:
			if person.get("culture", "") == culture \
				and person.get("faith", "") == archetype.get("faith", "") \
				and not String(person.get("name", "")).is_empty() \
				and not used_names.has(String(person.get("name", ""))):
				available_names.append(person)
		if available_names.is_empty():
			continue
		var index := out.size()
		var person: Dictionary = rng.fork("name:%d" % index).pick(available_names)
		var past: Dictionary = deal[index] if not deal.is_empty() else {}
		out.append(generate_candidate(archetype, era,
			rng.fork("candidate:%d" % index), index, person, past))
		used_starts[archetype.get("start", "")] = true
		used_cultures[culture] = true
		used_names[String(person.get("name", ""))] = true
	return out if out.size() == count else []


static func regional_role(role: Dictionary) -> Dictionary:
	var variant := role.duplicate(true)
	variant.merge(role.get("regionalStart", {}), true)
	variant["regional"] = true
	return variant


static func generate_candidate(archetype: Dictionary, era: Dictionary, rng: Rng,
		index: int, person: Dictionary, past: Dictionary = {}) -> Dictionary:
	var start: Dictionary = era.get("startDate", {})
	var start_year := int(start.get("year", 1292))
	var age_range: Array = era.get("ageRange", [DEFAULT_AGE_MIN, DEFAULT_AGE_MAX])
	var age_min := int(age_range[0]) if age_range.size() >= 1 else DEFAULT_AGE_MIN
	var age_max := int(age_range[1]) if age_range.size() >= 2 else DEFAULT_AGE_MAX
	if age_max < age_min:
		var swap := age_min
		age_min = age_max
		age_max = swap
	var age := age_min + rng.fork("age").next_int(age_max - age_min + 1)
	var birth_month := 1 + rng.fork("birth-month").next_int(12)
	var birth_day := 1 + rng.fork("birth-day").next_int(28)
	# Preserve the displayed age on the exact campaign start date.  Merely
	# subtracting years makes a December birthday one year too young in an April
	# start scenario.
	var start_month := int(start.get("month", 4))
	var start_day := int(start.get("day", 11))
	var birthday_still_ahead := birth_month > start_month \
		or (birth_month == start_month and birth_day > start_day)
	var birth_year := start_year - age - (1 if birthday_still_ahead else 0)

	var fate := {"travel": 15, "rapport": 15, "wealth": 15}
	for key in FATE_KEYS:
		var jitter := rng.fork("fate:%s" % key).next_int(7) - 3
		var authored := int(archetype.get("bonus", {}).get(key, 0)) \
			+ int(archetype.get("malus", {}).get(key, 0))
		fate[key] = clampi(15 + jitter + authored, 0, 31)

	var candidate := archetype.duplicate(true)
	if not past.is_empty():
		# Save actual deltas if a future kit would otherwise go below zero
		# or exceed the fate ceiling. Never mutate shared content records.
		var changes := past.duplicate(true)
		var kit: Dictionary = candidate.get("startKit", {})
		var coins := int(kit.get("coins", 0))
		changes.coins = maxi(-coins, int(changes.coins))
		changes.travel = mini(31 - int(fate.travel), int(changes.travel))
		kit["coins"] = coins + int(changes.coins)
		candidate["startKit"] = kit
		fate.travel += int(changes.travel)
		candidate["opening_past"] = changes
	var fingerprint := "%s:%s:%s:%d:%d-%02d-%02d:%d-%d-%d" % [
		String(era.get("id", "era")), String(archetype.get("id", "traveller")),
		String(person.get("id", "")), index, birth_year, birth_month, birth_day,
		fate.travel, fate.rapport, fate.wealth]
	if not past.is_empty():
		fingerprint += ":" + String(past.id)
	if candidate.get("regional", false):
		fingerprint += ":" + String(candidate.start)
	candidate["candidate_id"] = "%s:%s:%08x" % [String(era.get("id", "era")),
		String(archetype.get("id", "traveller")), Rng.hash_seed(fingerprint)]
	candidate["era_id"] = String(era.get("id", ""))
	candidate["person_name"] = String(person.get("name", ""))
	candidate["start_date"] = {
		"year": start_year,
		"month": int(start.get("month", 4)),
		"day": int(start.get("day", 11)),
	}
	candidate["birth"] = {
		"year": birth_year,
		"month": birth_month,
		"day": birth_day,
		"age": age,
	}
	candidate["fate"] = fate
	return candidate


static func age_on_date(birth: Dictionary, date: Dictionary) -> int:
	var age := int(date.get("year", 0)) - int(birth.get("year", 0))
	var before_birthday := int(date.get("month", 1)) < int(birth.get("month", 1)) \
		or (int(date.get("month", 1)) == int(birth.get("month", 1)) \
		and int(date.get("day", 1)) < int(birth.get("day", 1)))
	return age - (1 if before_birthday else 0)


static func validate_candidate(candidate: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for field in ["id", "candidate_id", "era_id", "person_name", "start", "birth", "start_date", "fate"]:
		if not candidate.has(field):
			errors.append("CHARACTER_FIELD_MISSING:%s" % field)
	if String(candidate.get("person_name", "")).is_empty():
		errors.append("CHARACTER_NAME_MISSING")
	var birth: Dictionary = candidate.get("birth", {})
	var start: Dictionary = candidate.get("start_date", {})
	if int(birth.get("age", -1)) < DEFAULT_AGE_MIN:
		errors.append("CHARACTER_AGE_TOO_LOW")
	if int(birth.get("age", -1)) > DEFAULT_AGE_MAX:
		errors.append("CHARACTER_AGE_TOO_HIGH")
	if age_on_date(birth, start) != int(birth.get("age", -1)):
		errors.append("CHARACTER_AGE_DATE_MISMATCH")
	if int(birth.get("year", 9999)) >= int(start.get("year", 0)):
		errors.append("CHARACTER_BIRTH_AFTER_START")
	for key in FATE_KEYS:
		var value := int(candidate.get("fate", {}).get(key, -1))
		if value < 0 or value > 31:
			errors.append("CHARACTER_FATE_OUT_OF_RANGE:%s" % key)
	return errors
