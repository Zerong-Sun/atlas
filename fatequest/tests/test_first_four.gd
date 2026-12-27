extends SceneTree

const JournalView = preload("res://game/ui/journey_notebook.gd")
const Journal = preload("res://core/world/notebook.gd")
const Four = preload("res://core/character/first_four.gd")
const Logbook = preload("res://core/world/voyage_log.gd")
const Book = preload("res://core/world/travelogue.gd")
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
	s.coins = candidate.startKit.coins
	s.character = {"first_line":candidate.first_line, "archetype_id":candidate.id,
		"person_name":candidate.person_name, "start_city":s.city, "goal":candidate.goal}
	s.visited.append(s.city)
	s.jdn = GameDate.from_gregorian(1325, 6, 14).jdn
	s.seed = candidate.candidate_id
	var opening := Four.opening(candidate.first_line)
	var tag: String = candidate.first_line + "/" + str(mask)
	check(db.get_record(opening).when.cities == [candidate.start], tag + " first city")
	check(candidate.knownCities.size() == 2 and candidate.knownRoutes.size() == 1, tag + " first leg only")
	var route := db.get_record(candidate.knownRoutes[0])
	check(route in travel.routes_from(s.city) and travel.other_end(route, s.city) == candidate.knownCities[1], tag + " exit")
	var prefix := "first." + str(candidate.first_line) + "."
	for key in [candidate.name, prefix + "intro", prefix + "origin", prefix + "task"]:
		check(I18n.has(key), tag + " profile " + key)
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
		if page.get("choices", []).size() != (3 if site == Four.DOCK else (2 if stage < 4 else 1)):
			return false
		var pick := (mask >> stage) & 1
		var key := "ui.notebook.brief." + site
		var specific := stage in [0, 3] or (stage in [1, 2] and pick == 1)
		var note := key + "." + str(pick) if specific else key
		var title := JournalView.brief(self, "event", site, pick)
		check(I18n.has(note) and title == I18n.t(note), tag + " journal choice " + site)
		check(not title.is_empty() and (I18n.lang() != "zh" or title.length() <= 10), tag + " short note")
		check(JournalView.brief(self, "event", site) == I18n.t(key), tag + " no invented choice")
		if stage < 4:
			check(title != JournalView.brief(self, "event", site, 1 - pick), tag + " distinct notes")
		if stage == 0 or (stage in [2,3] and ((mask >> (stage-1)) & 1) == 1):
			check(I18n.has(page.personal), tag + " memory " + site)
		else:
			check(page.personal.is_empty(), tag + " no unearned memory " + site)
		if stage in [1, 2]:
			var action := prefix + site.get_slice("-", 3)
			check(page.choices[1].label == action + ".act" and page.choices[1].resultText == action + ".result",
				tag + " profession " + site)
			check(page.choices[1].next == page.choices[0].resultText, tag + " shared result")
			var common := s.duplicate_state()
			check(events.choose(page, 0, common, rng).resolved, tag + " ordinary action")
			var professional := s.duplicate_state()
			check(events.choose(page, 1, professional, rng).resolved, tag + " personal action")
			check(professional.jdn == common.jdn + 1 and professional.reputation("city", s.city) ==
				common.reputation("city", s.city) + 1 and professional.coins == common.coins,
				tag + " exactly one extra day and reputation")
			check(not common.flags.has(action) and professional.flags.get(action, false), tag + " flag")
		for ch in page.choices:
			check(I18n.has(ch.label) and I18n.has(ch.resultText), tag + " translated")
			if ch.has("next"):
				check(I18n.has(ch.next), tag + " follow-up")
		var other := s.duplicate_state()
		other.character.erase("first_line")
		check(not events.choose(page, pick, other, rng).resolved, tag + " reject borrowed choice")
		check(not events.site(site, other).has("personal"), tag + " public story intact")
		if not events.choose(page, pick, s, rng).resolved:
			return false
		check(not events.choose(page, pick, s, rng).resolved, tag + " no duplicate")
		check(record == shared, tag + " no change to shared content")
		s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
		var restored := Four.page(db.get_record(site), Four.line_of(s.character), s.flags)
		check(restored.choices[pick].resultText == page.choices[pick].resultText, tag + " restored")
		if stage < 4:
			var legacy := s.duplicate_state()
			legacy.notebook.clear()
			var old := Journal.entries(legacy, db).filter(func(row): return row.id == site and row.kind == "event")
			check(old.size() == 1 and old[0].jdn == 0 and old[0].choice == pick, tag + " recover decision " + site)
			if stage in [1, 2] and pick == 1:
				legacy.character.erase("first_line")
				check(Journal._legacy_choice(legacy, record) == 0, tag + " ignore another person’s flags")
			var next := Logbook.pending(s, db, opening)
			var selected: Dictionary = page.choices[pick]
			check(I18n.t(selected.get("next", selected.resultText)).contains(I18n.t(Four.task_key(next.id))), tag + " next task")
			check(Logbook.previous_choice(next, s, db).get("label") == page.choices[pick].label, tag + " real recap")
		else:
			var work := ((mask >> 1) & 1) + ((mask >> 2) & 1)
			var ending := prefix + "end" + str(work)
			if work == 1:
				var chapter := "2" if mask & 2 else "3"
				ending = prefix + chapter + ("b" if mask & 1 else "a") + ".end"
			check(page.choices[0].next == ending, tag + " personal ending")
			check(restored.choices[0].next == ending, tag + " postscript after reload")
			var chapters := Book.chapters(s)
			check(chapters.size() == 1, tag + " one volume")
			var volume := Book.assemble(s,db,chapters.back())
			check(volume.choices.size() == 5 and volume.choices.back().followup == ending,
				tag + " personal ending in the book")
			var unrelated := s.flags.duplicate()
			var opposite := "a" if mask & 1 else "b"
			unrelated[prefix + "2" + opposite] = true
			unrelated[prefix + "3" + opposite] = true
			check(Four.page(record, candidate.first_line, unrelated).choices[0].next == ending,
				tag + " ignore choices from other branch")
	check(Four.finished(s), tag + " completed")
	if candidate.first_line in Four.STARTERS:
		check(Four.register_clear(s) and Four.unlocked(), tag + " permanent unlock")
	else:
		var available := Four.unlocked()
		check(not Four.register_clear(s) and Four.unlocked() == available, tag + " keep original entitlement")
	var copy := s.duplicate_state()
	copy.character.person_name = "person.someone_else"
	check(not Four.finished(copy), tag + " another identity")
	copy = s.duplicate_state()
	copy.once_fired.erase(opening)
	check(not Four.finished(copy), tag + " missing first chapter")
	copy = s.duplicate_state()
	copy.character.erase("first_line")
	check(Four.line_of(copy.character).is_empty() and not Four.finished(copy), tag + " ordinary legacy save")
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
	var branches := 0
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		var roster := []
		for person in Four.other_names(db):
			var line := Four.line_for_person(person.id)
			var candidate := Four.candidate(db, rng.fork(person.id), line)
			check(Four.line_of(candidate) == line and candidate.person_name == person.name, line + " identity")
			check(candidate.culture == person.culture and candidate.faith == person.faith, line + " background")
			roster.append(candidate)
		roster.append_array(Four.slate(db, rng))
		for candidate in roster:
			for mask in 16:
				check(play(candidate, mask), "%s %s %d" % [lang, candidate.id, mask])
				branches += 1
	check(branches == 640, "twenty people, sixteen paths, two languages")
	print("TRAVELLERS branches=", branches / 2, " languages=2 checks=",checks," failures=",failures)
	quit(int(failures > 0))
