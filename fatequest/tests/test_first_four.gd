extends SceneTree

const Four = preload("res://core/character/first_four.gd")
const Logbook = preload("res://core/world/voyage_log.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var conditions := ConditionEvaluator.new(db)
var events := EventMachine.new(db, conditions, executor)
var travel := Travel.new(db, executor, conditions)
var rng := Rng.new("four")
var checks := 0
var failures := 0


func check(value: bool, context: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", context)


func play(candidate: Dictionary, mask: int) -> bool:
	var s := WorldState.new()
	s.city = candidate.start
	s.start_city = s.city
	s.character = {"first_line":candidate.first_line, "archetype_id":candidate.id,
		"person_name":candidate.person_name, "start_city":s.city, "goal":candidate.goal}
	s.visited.append(s.city)
	s.jdn = GameDate.from_gregorian(1325, 6, 14).jdn
	s.seed = candidate.candidate_id
	var opening := Four.opening(candidate.first_line)
	var tag: String = candidate.first_line + "/" + str(mask)
	for stage in 5:
		var site := opening if stage == 0 else str(Logbook.pending(s, db, opening).get("id", ""))
		if site.is_empty():
			return false
		var record := db.get_record(site)
		var shared := record.duplicate(true)
		if stage > 0:
			executor.execute(s, [{"op":"goto","value":record.when.cities[0],"reason":"story-fixture"}])
		check(not Four.finished(s), tag + " no unlock on arrival")
		var step := JourneyGuide.next_step(s, db.get_record(s.city), db, conditions, travel, {}, 6)
		check(step.get("site") == site, tag + " guide " + site)
		check(step.get("task") == Four.task_key(site) and I18n.has(step.task), tag + " specific task")
		var page := events.site(site, s)
		if page.get("choices", []).size() != (2 if stage < 4 else 1):
			return false
		var pick := (mask >> stage) & 1
		if stage == 0 or (stage in [2,3] and ((mask >> (stage-1)) & 1) == 1):
			check(I18n.has(page.personal), tag + " memory " + site)
		for ch in page.choices:
			check(I18n.has(ch.label) and I18n.has(ch.resultText), tag + " translated")
			if ch.has("next"):
				check(I18n.has(ch.next), tag + " follow-up")
		var other := s.duplicate_state()
		other.character.erase("first_line")
		check(not events.choose(page, pick, other, rng).resolved, tag + " reject borrowed choice")
		check(not events.site(site, other).has("personal"), tag + " public story intact")
		var day := s.jdn
		if not events.choose(page, pick, s, rng).resolved:
			return false
		if stage in [1,2] and pick == 1:
			check(s.jdn == day + 1, tag + " work day")
		check(not events.choose(page, pick, s, rng).resolved, tag + " no duplicate")
		check(record == shared, tag + " no change to shared content")
		s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
		var restored := Four.page(db.get_record(site), Four.line_of(s.character), s.flags)
		check(restored.choices[pick].resultText == page.choices[pick].resultText, tag + " restored")
		if stage < 4:
			var next := Logbook.pending(s, db, opening)
			var selected: Dictionary = page.choices[pick]
			check(I18n.t(selected.get("next", selected.resultText)).contains(I18n.t(Four.task_key(next.id))), tag + " next task")
			check(Logbook.previous_choice(next, s, db).get("label") == page.choices[pick].label, tag + " real recap")
		else:
			var work := ((mask >> 1) & 1) + ((mask >> 2) & 1)
			check(page.choices[0].next.ends_with("end" + str(work)), tag + " personal ending")
	check(Four.finished(s), tag + " completed")
	check(Four.register_clear(s) and Four.unlocked(), tag + " permanent unlock")
	var copy := s.duplicate_state()
	copy.character.person_name = "person.someone_else"
	check(not Four.finished(copy), tag + " another identity")
	copy = s.duplicate_state()
	copy.once_fired.erase(opening)
	check(not Four.finished(copy), tag + " missing first chapter")
	var volume := LegacyBook.archive(s)
	check(Four.line_of(volume.predecessor) == candidate.first_line, tag + " archived identity")
	check(volume.personal_actions.size() == ((mask >> 1) & 1) + ((mask >> 2) & 1), tag + " archive choices")
	return true


func _init() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	db.load_all()
	var seen := {}
	for i in 12:
		var slate := Four.slate(db, Rng.new(str(i)))
		for candidate in slate:
			seen[candidate.person_name] = true
			check(Four.line_of(candidate) != "", "named itinerary")
	check(seen.size() == 4, "only four names before a clear")
	for person in Four.other_names(db):
		check(not seen.has(person.name), "separate roster")
		seen[person.name] = true
	check(seen.size() == 20, "all twenty available")
	check(not Four.unlocked(), "fresh install")
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		for candidate in Four.slate(db, rng):
			for mask in 16:
				check(play(candidate, mask), "%s %s %d" % [lang, candidate.id, mask])
	print("FIRST_FOUR branches=64 languages=2 checks=",checks," failures=",failures)
	quit(int(failures > 0))
