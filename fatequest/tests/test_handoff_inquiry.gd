extends SceneTree

const Case = preload("res://core/world/handoff_inquiry.gd")
const View = preload("res://game/ui/handoff_inquiry.gd")
const Routes = preload("res://core/world/known_routes.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var travel := Travel.new(db, executor)
var failures := 0
var journeys := 0
var legs := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func fresh(line: String, suffix: String) -> WorldState:
	var s := WorldState.new()
	s.city = Case.STOPS[line][0]
	s.jdn = GameDate.from_gregorian(1292, 5, 8).jdn
	s.seed = line + suffix
	s.pursuit = {"kind":"free", "id":""}
	# Pre-inquiry saves can lack a lead, a notebook row and a branch flag.
	s.once_fired["ev-voyage-%s-%s" % [line, suffix]] = true
	return s


func restore(s: WorldState) -> WorldState:
	return SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state


func go(s: WorldState, city: String) -> bool:
	for i in 20:
		if s.city == city:
			return true
		var step := Routes.toward(travel, s, city)
		match step.kind:
			"ask":
				if not Routes.ask(travel, s, city):
					return false
			"prepare":
				if step.work.is_empty():
					return false
				executor.execute(s, [{"op":"day_work", "value":step.work, "reason":"test-fare"}])
			"depart":
				var trip := travel.depart(db.get_record(step.route), step.mode, s, Rng.new(s.seed + str(i)))
				if not trip.ok:
					return false
				legs += 1
				# Control encounters to isolate travel from unrelated scene choices.
				s.pending_events.clear()
				executor.execute(s, [{"op":"end_journey","value":true,"reason":"test-leg"}])
			_:
				return false
	return false


func play(line: String, suffix: String, way: String) -> void:
	var before := legs
	var s := fresh(line, suffix)
	var event := "ev-voyage-%s-%s" % [line, suffix]
	var label := event + "/" + way
	check(db.get_record(event).when.cities.has(s.city), label + " correct ending city")
	check(Case.context_key(s, event, true) == "ui.handoff.%s.%s" % [line, suffix], label + " exact invitation")
	check(View.available(s) and not Case.act(s, executor, line, way), label + " evidence first")
	var start := s.city
	var stop := Case.stop(line, way)
	var witness := "ask" if way == "a" else "look"
	var verify := "verify_" + way
	var reply := "return_" + way
	check(Case.act(s, executor, line, witness), label + " source")
	check(Case.act(s, executor, line, way), label + " promise")
	check(not Case.act(s, executor, line, "b" if way == "a" else "a"), label + " no overwrite")
	check(not Case.act(s, executor, line, verify), label + " no local proof")
	check(not Case.act(s, executor, line, reply), label + " no early return")
	check(s.coins == 0 and s.revealed.get(stop) == 1 and s.revealed.size() == 1, label + " no road spoilers")
	s = restore(s)
	check(Case.destination(s, line) == stop, label + " pending destination")
	check(go(s, stop), label + " travel out to " + stop)
	s = restore(s)
	check(View.available(s) and Case.act(s, executor, line, verify), label + " verify")
	var count := s.notebook.size()
	s = restore(s)
	check(not Case.act(s, executor, line, verify) and s.notebook.size() == count, label + " reload")
	for next in Case.Log.HANDOFFS[line]:
		var opening := "ev-voyage-%s-1" % next
		check(JourneyGuide.valid(s, db, "lead", opening), label + " legacy lead " + next)
		var matches: bool = next == Case.Log.HANDOFFS[line][1 if way == "b" and Case.STOPS[line].size() == 3 else 0]
		check(s.leads[opening].has(stop) == matches, label + " witness for " + next)
		check(Case.context_key(s, opening, false).is_empty() != matches, label + " meeting " + next)
	check(Case.destination(s, line) == start, label + " pending return")
	check(go(s, start), label + " travel back to " + start)
	s = restore(s)
	var balance := s.coins
	check(Case.act(s, executor, line, reply), label + " revisit")
	s = restore(s)
	check(not Case.act(s, executor, line, reply) and Case.actions(s, line).is_empty(), label + " settled")
	check(s.notebook.size() == count + 1 and s.coins == balance and Case.seen(s, line, reply), label + " single receipt")
	check(s.pursuit == {"kind":"free", "id":""} and s.once_fired.size() == 1, label + " no forced tracking or scenes")
	check(Case.destination(s, line).is_empty() and legs - before >= 2, label + " round trip")
	print("HANDOFF_CSV ", ",".join([line, suffix, way, start, stop, s.city, str(legs - before), verify, reply]))
	journeys += 1


func overlap(first: String, second: String, target: String) -> void:
	var s := fresh(first, Case.endings(first)[0])
	s.once_fired["ev-voyage-%s-%s" % [second, Case.endings(second)[0]]] = true
	s.once_fired["ev-voyage-%s-1" % target] = true
	s.flags["fl-voyage-%s-2a" % target] = true
	s.pursuit = {"kind":"voyage", "id":"ev-voyage-%s-1" % target}
	var track := s.pursuit.duplicate()
	for line in [first, second]:
		s.city = Case.STOPS[line][0]
		check(Case.act(s, executor, line, "ask") and Case.act(s, executor, line, "a"), line + " overlap")
		s = restore(s)
		s.city = Case.stop(line, "a")
		check(Case.act(s, executor, line, "verify_a"), line + " overlap proof")
		check(s.pursuit == track and not s.leads.has(track.id) and JourneyGuide.valid(s, db, "voyage", track.id), line + " preserve second act")
	check(Case.seen(s, first, "verify_a") and Case.seen(s, second, "verify_a"), "independent proofs")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	db.load_all()
	intersections()
	legacy_and_pending()
	ui_checks()
	check(Case.STOPS.size() == 36, "complete catalogue")
	print("HANDOFF_CSV voyage,ending,choice,origin,witness,return,legs,checked,reported")
	for line in Case.Log.HANDOFFS:
		for suffix in Case.endings(line):
			for way in ["a", "b"]:
				play(line, suffix, way)
	for pair in [["coast12","inner1","inner2"], ["east2","inner7","east1"], ["inner3","inner4","inner5"]]:
		overlap(pair[0], pair[1], pair[2])
		overlap(pair[1], pair[0], pair[2])
	check(journeys == 288, "both choices after 144 endings")
	print("HANDOFF journeys=", journeys, " real legs=", legs, " failures=", failures)
	quit(int(failures > 0))


func intersections() -> void:
	# Seed the precise prior flag of one page per voyage in each shared
	# town. Commit actual choices in every order, saving after each one.
	var places := {}
	for event in db.get_table("events"):
		if not event.id.begins_with("ev-voyage-"):
			continue
		var city: String = event.when.cities[0]
		var line: String = event.id.get_slice("-", 2)
		if not places.has(city):
			places[city] = {}
		if not places[city].has(line):
			places[city][line] = event
	var towns := 0
	var runs := 0
	var machine := EventMachine.new(db, ConditionEvaluator.new(db), executor)
	for city in places:
		var scenes: Array = places[city].values()
		if scenes.size() < 2:
			continue
		towns += 1
		for order in ([[0,1], [1,0]] if scenes.size() == 2 else [[0,1,2], [0,2,1], [1,0,2], [1,2,0], [2,0,1], [2,1,0]]):
			var s := WorldState.new()
			s.city = city
			s.seed = "junction-" + city
			s.jdn = GameDate.from_gregorian(1325, 4, 1).jdn
			s.pursuit = {"kind":"free", "id":""}
			for event in scenes:
				for flag in event.when.get("flags", []):
					s.flags[flag] = true
					s.once_fired[Case.Log.first_id(event)] = true
			for idx in order:
				var event: Dictionary = scenes[idx]
				check(not s.once_fired.get(event.id, false), event.id + " untouched")
				check(machine.choose(event, 0, s, Rng.new(s.seed)).resolved, event.id + " at " + city)
				if event.id.get_slice("-", 3).begins_with("5"):
					check(Case.act(s, executor, event.id.get_slice("-", 2), "look"), event.id + " independent witness")
				s = restore(s)
				check(s.pursuit.kind == "free", event.id + " preserved freedom")
			for event in scenes:
				check(s.once_fired.get(event.id, false), event.id + " kept")
				check(not machine.choose(event, 0, s, Rng.new(s.seed)).resolved, event.id + " paid once")
			runs += 1
	check(towns == 22 and runs == 56, "all shared towns")
	print("HANDOFF junctions=", towns, " orders=", runs)


class Page extends RefCounted:
	var state: WorldState
	var db: ContentDb
	var executor: EffectExecutor
	var _bag := {"section":"handoff"}
	var changed := 0
	var tracked := ""
	func _note(list: VBoxContainer, text: String) -> void:
		var label := Label.new()
		label.text = text
		list.add_child(label)
	func _action(list: VBoxContainer, text: String, action: Callable) -> Button:
		var button := Panels.styled_button(text, action)
		list.add_child(button)
		return button
	func _city_name(city: String) -> String:
		return I18n.t(db.get_record(city).name)
	func _field_changed(section: String) -> void:
		if section == "handoff":
			changed += 1
	func _track(kind: String, id: String) -> void:
		tracked = kind + "." + id


func ui_checks() -> void:
	var page := Page.new()
	page.db = db
	page.executor = executor
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		for line in Case.STOPS:
			for fact in ["ask", "look", "a", "b", "verify_a", "verify_b", "return_a", "return_b"]:
				var key := "ui.field.handoff.%s.%s" % [line, fact]
				check(not I18n.t(key + ".body").is_empty(), key)
				var title := I18n.t(key + ".title")
				check(not title.is_empty() and (lang != "zh" or title.length() <= 10), key + " short title")
			var echoes := {}
			for suffix in Case.endings(line):
				echoes[I18n.t("ui.handoff.%s.%s" % [line, suffix])] = true
			check(echoes.size() == 4, line + " distinct replies")
			var list := VBoxContainer.new()
			root.add_child(list)
			page.state = fresh(line, Case.endings(line)[0])
			View.add(page, list)
			var buttons := {}
			for child in list.get_children():
				if child is Button:
					buttons[child.get_meta("handoff")] = child
			var ask: Button = buttons[line + ".ask"]
			var before := page.changed
			page._bag.section = "port"
			ask.pressed.emit()
			check(page.changed == before, "ignore hidden actions")
			page._bag.section = "handoff"
			ask.pressed.emit()
			ask.pressed.emit()
			check(page.changed == before + 1, line + " single callback")
			list.free()
		var shared := VBoxContainer.new()
		root.add_child(shared)
		page.state = fresh("coast12", "5aa")
		page.state.once_fired["ev-voyage-inner1-5ac"] = true
		page.state.leads["ev-voyage-inner2-1"] = {"ormus":"ev-voyage-coast12-5aa"}
		View.add(page, shared)
		var count := 0
		for child in shared.get_children():
			if child.get_meta("handoff", "") == "lead.inner2":
				count += 1
				child.pressed.emit()
		check(count == 1 and page.tracked == "lead.ev-voyage-inner2-1", "one optional destination for two sources")
		shared.free()
		check(I18n.missing_keys().is_empty() and I18n.untranslated_keys().is_empty(), lang + " translations")



func legacy_and_pending() -> void:
	var s := fresh("east5", "5ac")
	s.once_fired["ev-voyage-east6-5bd"] = true
	var partial := fresh("east5", "5ac")
	partial.flags["fl-voyage-east6-2b"] = true
	check(Case.Log.started(partial, "ev-voyage-east6-1") and JourneyGuide.valid(partial, db, "voyage", "ev-voyage-east6-1"), "partial progress resumes")
	check(Case.act(partial, executor, "east5", "look") and partial.leads.is_empty(), "no invitation to accepted voyage")
	check(Case.act(partial, executor, "east5", "a"), "accept on partial save")
	partial.flags["field.handoff.east5.b"] = true
	partial.city = "tanpiju"
	check(Case.destination(partial, "east5").is_empty() and Case.actions(partial, "east5").is_empty(), "contradictory choices cannot double settle")
	var before := s.once_fired.duplicate()
	var machine := EventMachine.new(db, ConditionEvaluator.new(db), executor)
	var opening := db.get_record("ev-voyage-east6-1")
	check(not machine.choose(opening, 0, s, Rng.new(s.seed)).resolved, "terminal-only save cannot replay")
	check(opening not in machine.candidates(opening.kind, s), "terminal-only save no opening offered")
	s.active_event = "ev-voyage-east5-5ac"
	check(not View.available(s) and not Case.act(s, executor, "east5", "ask"), "wait for dismissal")
	s.active_event = ""
	s.pending_events.append("another")
	check(not Case.act(s, executor, "east5", "look"), "wait for queued choices")
	s.pending_events.clear()
	check(not Case.act(s, executor, "east6", "look"), "wrong city")
	check(not Case.act(s, executor, "unknown", "ask"), "unknown case")
	check(Case.act(s, executor, "east5", "look") and Case.act(s, executor, "east5", "b"), "choose at leisure")
	s.city = Case.stop("east5", "b")
	check(Case.act(s, executor, "east5", "verify_b"), "independent return after the other story")
	check(s.leads.is_empty() and s.once_fired == before, "no renewed lead when legacy finale survives alone")
	s.city = "kinsay"
	s.city_life.ending = {"done":true}
	check(not View.available(s) and not Case.act(s, executor, "east5", "return_b"), "retirement")
