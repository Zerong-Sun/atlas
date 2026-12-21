extends SceneTree

## VOYAGE_HANDOFFS §D. Play the preceding scenes rather than granting their
## flags. Position fixtures between independent lines, but buy real tickets
## for the second errands, returns, Dadu arrival and North African crossing.
const Book = preload("res://core/world/voyage_log.gd")
const Guide = preload("res://core/world/journey_guide.gd")
const View = preload("res://game/ui/handoff_inquiry.gd")
const PREFIX := "ev-voyage-"
const JUNCTIONS := {
	"cascar":["inner3", "inner5", "cotan"],
	"delli":["coast10", "inner4", "keshimur"],
	"tripolis":["west2", "west3", "tarsus"],
	"chandu":["inner7", "east1", "cambaluc"],
}

var db := ContentDb.new()
var cond := ConditionEvaluator.new(db)
var ex := EffectExecutor.new()
var events := EventMachine.new(db, cond, ex)
var travel := Travel.new(db, ex, cond)
var rng := Rng.new("handoff-crossroads")
var checks := 0
var failures := 0
var legs := 0
var main


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func fresh(city: String) -> WorldState:
	var s := WorldState.new()
	s.seed = "handoff-crossroads"
	s.jdn = GameDate.from_gregorian(1292, 5, 8).jdn
	s.city = city
	s.coins = 100000
	return s


func restore(s: WorldState) -> WorldState:
	var snapshot := SaveGame.serialize(s, WorldClock.new(s.jdn))
	var loaded: WorldState = SaveGame.deserialize(snapshot).state
	check(loaded.notebook == s.notebook and loaded.pursuit == s.pursuit, "save/load " + s.city)
	return loaded


func action(s: WorldState) -> Dictionary:
	return Guide.next_step(s, db.get_record(s.city), db, cond, travel, {}, WorldClock.new(s.jdn).month())


func choose(s: WorldState, id: String, option := 0) -> void:
	var before := s.notebook.size()
	var event := db.get_record(id)
	check(id in db.get_record(s.city).sites and cond.evaluate(event.when, s), "site " + id)
	check(events.choose(event, option, s, rng).resolved, "choice " + id)
	check(s.notebook.size() > before and s.notebook[before].id == id and s.notebook[before].choice == option
		and s.notebook[before].city == s.city, "automatic note " + id)


func through(s: WorldState, line: String, count: int, branch := 0) -> String:
	var opening := PREFIX + line + "-1"
	var next := db.get_record(opening)
	for i in count:
		s.city = next.when.cities[0]
		choose(s, next.id, branch if i == 0 else 0)
		next = Book.pending(s, db, opening)
	return next.id


func track(s: WorldState, kind: String, id: String) -> void:
	check(Guide.valid(s, db, kind, id), "valid " + kind + " " + id)
	ex.execute(s, [Book.bookmark(kind, id)])


func go(s: WorldState, dest: String) -> bool:
	for i in 12:
		if s.city == dest:
			return true
		var step := Guide.Routes.toward(travel, s, dest)
		match step.kind:
			"ask":
				if not Guide.Routes.ask(travel, s, dest):
					return false
			"prepare":
				if step.work.is_empty():
					return false
				ex.execute(s, [{"op":"day_work", "value":step.work, "reason":"season-test"}])
			"depart":
				var balance := s.coins
				var trip := travel.depart(db.get_record(step.route), step.mode, s, rng)
				if not trip.ok or balance - s.coins != trip.cost:
					return false
				legs += 1
				s.pending_events.clear()
				ex.execute(s, [{"op":"end_journey", "value":true, "reason":"controlled-arrival"}])
				Guide.reconcile(s, db, ex)
			_:
				return false
	return false


func show_city(s: WorldState) -> Array:
	main.state = s
	main.clock = WorldClock.new(s.jdn)
	main._open_city()
	var ids := []
	for button in main._city_view._figures.get_children():
		if button is Button and not button.disabled and button.is_visible_in_tree():
			ids.append(button.get_meta("event_id", ""))
	return ids


func press_track(s: WorldState, id: String) -> void:
	show_city(s)
	main._open_bag()
	for button in main._bag.list.get_children():
		if button is Button and button.get_meta("opening", "") == id:
			check(not button.disabled and button.is_visible_in_tree(), "visible track " + id)
			button.pressed.emit()
			check(s.pursuit == {"kind":"voyage", "id":id}, "pressed track " + id)
			return
	check(false, "missing track " + id)


func cross(city: String, branch: int) -> bool:
	var pair: Array = JUNCTIONS[city]
	var s := fresh(city)
	var fourth := through(s, pair[0], 3, branch)
	var old: String = PREFIX + pair[0] + "-1"
	var new: String = PREFIX + pair[1] + "-1"
	s.city = city
	var sites := show_city(s)
	check(fourth in sites and new in sites and action(s).get("site") == fourth, "both at " + city)
	choose(s, new, branch)
	s = restore(s)
	check(s.pursuit.id == old and action(s).site == fourth, "opening preserves " + fourth)
	press_track(s, new)
	s = restore(s)
	var second := Book.pending(s, db, new)
	check(action(s).target == pair[2] and go(s, pair[2]), "new errand " + city)
	check(action(s).get("site") == second.id, "second " + new)
	choose(s, second.id)
	press_track(s, old)
	s = restore(s)
	check(action(s).target == city and go(s, city), "return to " + city)
	check(action(s).get("site") == fourth and fourth in show_city(s), "recovered fourth " + city)
	choose(s, fourth, branch)
	var last := Book.pending(s, db, old)
	check(last.id.get_slice("-", 3).begins_with("5") and action(s).opening == old, "continue old")
	check(Book.pending(s, db, new).id.get_slice("-", 3).begins_with("3"), "preserve new")
	print("CROSS ", city, " ", fourth, " -> ", new, " -> ", second.id, " -> ", fourth, " -> ", last.id)
	return true


func aden(first: int) -> bool:
	var s := fresh("aden")
	var ids := [through(s, "coast12", 1), through(s, "south4", 1), PREFIX + "coast7-1"]
	s.city = "aden"
	var sites := show_city(s)
	check(sites.has("ev-thread-aden") and not sites.has("ev-thread-aden-return"), "local debt untouched")
	for id in ids:
		check(id in sites, "available " + id)
	var chosen: String = ids.pop_at(first)
	choose(s, chosen)
	s = restore(s)
	sites = show_city(s)
	check(chosen not in sites and not s.flags.has("fl-local-aden"), "no accidental repayment")
	for other in ids:
		check(other in sites, chosen + " leaves " + other)
	choose(s, "ev-thread-aden")
	s = restore(s)
	sites = show_city(s)
	check("ev-thread-aden-return" in sites and "ev-thread-aden" not in sites, "only local debt unlocked")
	for other in ids:
		check(other in sites, "after debt " + other)
	check(s.pursuit.id == PREFIX + "coast12-1", "Aden preserves earliest bookmark")
	print("CROSS aden ", chosen, " + ev-thread-aden leaves ", ids, " tracking ", s.pursuit.id)
	return true


func convergence(city: String, pair: Array, next: String, signed: bool) -> bool:
	var s := fresh(city)
	var finals := [through(s, pair[0], 4), through(s, pair[1], 4)]
	var opening := PREFIX + next + "-1"
	var second := ""
	if signed:
		second = through(s, next, 1)
		track(s, "voyage", opening)
	if city == "cambaluc":
		s.character = {"archetype_id":"polo"}
		var goal := Guide.goal_for(s, db)
		if not signed:
			check("chandu" not in s.visited and not cond.evaluate(db.get_record(PREFIX + "east1-2a").when, s), "no unearned act two")
			track(s, "wish", city)
		var count := s.notebook.size()
		check(not Guide.achieved(s, goal) and go(s, city) and Guide.achieved(s, goal), "actual Dadu arrival")
		check(s.notebook.size() == count and not s.once_fired.has(finals[0]), "wish is not a story result")
		if not signed:
			check(s.pursuit.kind == "none" and PREFIX + "east1-2a" not in show_city(s), "no early Dadu show")
	else:
		s.city = city
	for id in finals:
		choose(s, id)
		s = restore(s)
		check(not events.choose(db.get_record(id), 0, s, rng).resolved, "once " + id)
		if signed:
			check(s.pursuit.id == opening and action(s).site == second, "resume " + second)
		elif id == finals[0]:
			track(s, "lead", opening)
	if signed:
		check(not s.leads.has(opening) and second in show_city(s), "second replaces invitation")
	else:
		var sources := []
		for row in s.notebook:
			if row.kind == "lead" and row.id == opening and row.city == city:
				sources.append(row.source)
		check(sources == finals and s.leads[opening] == {city:finals[0]}, "two witnesses, one city " + city)
		check(Book.lead_sources(s, opening, city) == finals, "trace each witness " + city)
		check(s.pursuit == {"kind":"lead","id":opening}, "never switch " + city)
		var count := s.notebook.size()
		for source in finals:
			ex.execute(s, [{"op":"lead", "id":opening, "value":source, "reason":"duplicate-test"}])
		check(count == s.notebook.size(), "no duplicate " + city)
		check(action(s).target == db.get_record(opening).when.cities[0], "original destination " + city)
		show_city(s)
		main._open_bag()
		var labels: Array = main._bag.list.find_children("*", "Label", true, false)
		for source in finals:
			var name: String = main.NotebookView.brief(main, "event", source)
			var expected := I18n.t("ui.notebook.source") % name
			check(not name.is_empty() and labels.any(func(label): return label.text.contains(expected)), "named source " + source)
		var targets: Array = main._bag.list.find_children("*", "Button", true, false).filter(
			func(button): return button.get_meta("lead", "") == opening)
		check(targets.size() == 1, "one bookmark for both sources")
		main._bag.layer.hide()
	show_city(s)
	main._open_field("handoff")
	var buttons := []
	for button in main._bag.list.get_children():
		if button is Button and button.get_meta("handoff", "") == ("voyage." if signed else "lead.") + next:
			buttons.append(button)
	check(buttons.size() == 1, "one destination " + city)
	if buttons.size() == 1:
		buttons[0].pressed.emit()
		check(s.pursuit.id == opening, "track combined invitation")
	print("CROSS ", city, " ", finals, " => ", s.pursuit, " site=", second)
	return true


func tripolis() -> bool:
	var s := fresh("marseille")
	var ending := through(s, "coast4", 4)
	s.city = "marseille"
	choose(s, ending)
	track(s, "lead", PREFIX + "west1-1")
	for dest in ["tunis", "tripoli-libya", "alexandria"]:
		check(go(s, dest), "African passage " + dest)
		if dest == "tripoli-libya":
			check(PREFIX + "west3-1" not in show_city(s), "wrong Tripoli has no opening")
			check(not cond.evaluate(db.get_record(PREFIX + "west3-1").when, s), "wrong Tripoli cannot trigger")
	check(action(s).site == PREFIX + "west1-1", "pilgrim at Alexandria")
	check(I18n.t(db.get_record("tripolis").name) != I18n.t(db.get_record("tripoli-libya").name), "distinct translations")
	s = fresh("tripolis")
	check(PREFIX + "west3-1" in show_city(s) and PREFIX + "coast6-5aa" not in show_city(s), "eastern Tripolis")
	print("CROSS ", ending, " via tunis / tripoli-libya / alexandria, west3 opens at tripolis")
	return true


func finished(line: String, target: String, alternate: String = "") -> bool:
	var s := fresh("ormus")
	var opening := PREFIX + target + "-1"
	var done := through(s, target, 4, 1)
	s.city = db.get_record(done).when.cities[0]
	choose(s, done)
	var origin := through(s, line, 4)
	s.city = db.get_record(origin).when.cities[0]
	choose(s, origin)
	s = restore(s)
	check(Book.completed(s, opening) and not s.leads.has(opening), "finished line is never reissued")
	check(not Guide.valid(s, db, "voyage", opening) and not Guide.valid(s, db, "lead", opening), "neither stale track kind")
	var follow := Guide.follow_up(s, db, cond, travel, {})
	if alternate.is_empty():
		check(follow.is_empty(), "no route back to finished opening " + opening)
	else:
		check(follow.get("opening") == PREFIX + alternate + "-1", "fall back to active invitation")
	check(not events.choose(db.get_record(origin), 0, s, rng).resolved, "no repeated handoff")
	print("CROSS finished ", done, " then ", origin, " => ", follow.get("opening", "none"))
	return true


func old_save() -> bool:
	var s := fresh("ormus")
	var opening := PREFIX + "inner2-1"
	s.once_fired = {PREFIX + "coast12-5bb":true, PREFIX + "inner2-5bd":true}
	s.flags["fl-voyage-inner2-2a"] = true
	s.leads[opening] = {"ormus":"person"}
	s.pursuit = {"kind":"lead","id":opening}
	s = restore(s)
	check(Book.entries(s, db, true).size() == 2, "finals without transition flags")
	check(Book.pending(s, db, opening).is_empty(), "stale flag cannot revive a completed voyage")
	check(PREFIX + "inner2-2a" not in show_city(s), "hide stale act two in city")
	check(not Guide.valid(s, db, "lead", opening), "old finale closes invitation")
	check(Guide.follow_up(s, db, cond, travel, {}).is_empty(), "old finale cannot lead to repeated story")
	Guide.reconcile(s, db, ex)
	check(s.pursuit.kind == "none" and opening not in Book.local_leads(s, db), "old bookmark cleared")
	s.city = "cobinan"
	check(action(s).get("site") != opening and not Book.investigate(s, travel, opening, "person"), "no opening at origin")
	check(opening not in show_city(s), "no stale site at origin")
	check(not events.choose(db.get_record(opening), 0, s, rng).resolved, "reject stale opening after reload")
	check(ex.execute(s, [{"op":"lead", "id":opening, "value":"test", "reason":"legacy"}]).applied.is_empty(), "cannot reissue")
	return true


func _init() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use node tools/test/run_isolated_godot.mjs tests/test_handoff_crossroads.gd")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	db.load_all()
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Motion.reduce_motion = true
	main._begin(main.db.get_record("cartographer"))
	await process_frame
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		for city in JUNCTIONS:
			for branch in 2:
				check(cross(city, branch), "cross completed " + city)
		for first in 3:
			check(aden(first), "Aden completed")
		for signed in [true, false]:
			for reverse in [true, false]:
				var pair := ["coast12", "inner1"]
				var second := ["east2", "inner7"]
				if reverse:
					pair.reverse()
					second.reverse()
				check(convergence("ormus", pair, "inner2", signed), "Ormus completed")
				check(convergence("cambaluc", second, "east1", signed), "Dadu completed")
		check(tripolis(), "Tripoli completed")
		check(finished("coast12", "inner2"), "finished mirror maker")
		check(finished("east2", "east1", "east6"), "finished horse troupe")
		check(old_save(), "legacy completed")
		check(I18n.missing_keys().is_empty(), "missing translations " + str(I18n.missing_keys()))
		await process_frame
	main.queue_free()
	await process_frame
	print("CROSSROADS checks=", checks, " legs=", legs, " failures=", failures)
	quit(int(failures > 0))
