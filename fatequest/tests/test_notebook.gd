extends SceneTree

const Notebook = preload("res://core/world/notebook.gd")
const Book = preload("res://core/world/voyage_log.gd")
const Soundings = preload("res://core/world/soundings.gd")
const Trades = preload("res://core/character/trade_stories.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var machine := EventMachine.new(db, ConditionEvaluator.new(db), executor)
var rng := Rng.new("notebook")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func fresh(city: String) -> WorldState:
	var s := WorldState.new()
	s.city = city
	s.seed = "notebook"
	s.character = {"archetype_id":"cartographer"}
	s.jdn = GameDate.from_gregorian(1292, 4, 11).jdn
	s.coins = 10000
	return s


func reload_state(s: WorldState) -> WorldState:
	check(SaveGame.write("test-notebook", s, WorldClock.new(s.jdn)), "save")
	return SaveGame.deserialize(SaveGame.read("test-notebook")).state


func events() -> bool:
	var s := fresh("kinsay")
	var scene := db.get_record("ev-voyage-east6-1")
	for i in 5:
		s.city = scene.when.cities[0]
		var index := 1 if i in [0,3] else 0
		check(machine.choose(scene, index, s, rng).resolved, scene.id)
		var expected := Notebook.entry("event", scene.id, s.city, s.jdn, index)
		if i == 4:
			expected["closed"] = s.jdn
			expected["legs"] = 0 # This fixture changes cities without a travel leg.
		check(s.notebook[i] == expected, "branch " + scene.id)
		var count := s.notebook.size()
		check(not machine.choose(scene, index, s, rng).resolved and count == s.notebook.size(), "once " + scene.id)
		s = reload_state(s)
		check(s.notebook[i] == expected, "saved decision and chapter boundary " + scene.id)
		if i < 4:
			scene = Book.pending(s, db, "ev-voyage-east6-1")
	var notes := Notebook.entries(s, db)
	check(notes.size() == 7 and notes[2].id == "ev-voyage-east6-5bd", "five pages and two leads")
	check(notes[0].kind == "lead" and notes[0].source == scene.id and notes[0].choice == -1, "source")
	check(notes[6].id == "ev-voyage-east6-1" and notes[6].choice == 1, "same-day ordering")
	notes[0].city = "x"
	check(s.notebook.back().city == "chamba", "reading does not mutate")
	var volume := LegacyBook.archive(s)
	check(volume.notebook == s.notebook, "predecessor kept pages")
	var successor := fresh("cascar")
	executor.execute(successor, LegacyBook.inheritance_effects(volume))
	check(Notebook.entries(successor, db).is_empty() and successor.once_fired.is_empty(), "no inherited promises")
	volume.notebook.clear()
	check(not s.notebook.is_empty(), "archived by value")
	return true


func encounters() -> bool:
	var s := fresh("zayton")
	var day := s.jdn
	var entry := db.get_record("ev-zayton-entry")
	machine.choice_states(entry, s)
	executor.preview(s, entry.choices[0].effects)
	check(s.notebook.is_empty(), "view and preview")
	check(machine.choose(entry, 0, s, rng).resolved and s.jdn > day, "time advances")
	check(s.notebook == [Notebook.entry("event", entry.id, "zayton", day, 0)], "pre-action date, no queued page")
	s = fresh("tauris")
	var trade := Trades.offer(s)
	check(machine.choose(trade, 1, s, rng).resolved, "commission")
	s.active_journey = {"route":"rt-tauris-baldacum"}
	var road := db.get_record("ev-road-22")
	check(machine.choose(road, 0, s, rng, {"event_committed":true}).resolved, "committed encounter")
	var notes := Notebook.entries(reload_state(s), db)
	check(notes.size() == 2 and notes[0].source == s.active_journey.route and notes[1].id == trade.id, "route and commission")
	var synthetic := {"id":"ev-test-move","title":"test","choices":[{"effects":[
		{"op":"goto","value":"kilwa","reason":"test"}]}]}
	check(machine.choose(synthetic,0,s,rng).resolved and s.city == "kilwa" and s.notebook.back().city == "tauris", "pre-action city")
	return true


func investigation() -> bool:
	var s := fresh("sofala")
	var lead := {"op":"lead","id":"ev-voyage-south3-1","value":"person","reason":"test"}
	executor.preview(s, [lead, {"op":"flag","value":"soundings.copy","reason":"test"}])
	check(s.notebook.is_empty(), "preview does not record clues")
	executor.execute(s, [lead, lead])
	check(s.notebook.size() == 1 and s.notebook.front().source == "person", "deduplicate")
	for action in ["water", "knots", "withdraw", "copy"]:
		check(Soundings.act(s, executor, action), action)
	check(s.notebook.size() == 2 and s.notebook.back().id == "copy", "facts only")
	s.city = "kilwa"
	check(Soundings.act(s, executor, "lines") and Soundings.act(s, executor, "checked"), "compare")
	s = reload_state(s)
	var notes := Notebook.entries(s, db)
	check(notes.size() == 5 and notes[0].source == "soundings" and notes[1].kind == "soundings", "two sources")
	check(not Soundings.act(s, executor, "checked") and s.notebook.size() == 5, "no double resolution")
	return true


func directions() -> bool:
	var s := fresh("kinsay")
	var travel := Travel.new(db, executor)
	const Routes = preload("res://core/world/known_routes.gd")
	var link := Routes.directions(travel, s, "tanpiju")
	check(s.notebook.is_empty(), "preview does not write directions")
	check(Routes.ask(travel, s, "tanpiju"), "clerk marks road")
	s = reload_state(s)
	check(s.notebook == [Notebook.entry("route", link.road, s.city, s.jdn, -1, link.from)], "road and direction persist")
	check(not Routes.ask(travel, s, "tanpiju") and s.notebook.size() == 1, "no duplicate directions")
	return true


func older_saves() -> bool:
	var s := fresh("kinsay")
	machine.choose(db.get_record("ev-voyage-east6-1"), 1, s, rng)
	machine.choose(db.get_record("ev-thread-kinsay"), 0, s, rng)
	s.once_fired["ev-road-22"] = true
	s.once_fired["ev-obsolete"] = true
	s.flags["soundings.copy"] = true
	var old := SaveGame.serialize(s, WorldClock.new(s.jdn))
	old.state.erase("notebook")
	s = SaveGame.deserialize(SaveGame._seal(old)).state
	var notes := Notebook.entries(s, db)
	check(s.notebook.is_empty() and notes.size() == 4, "recover only verifiable records")
	for row in notes:
		check(row.jdn == 0, "unknown date")
		match row.id:
			"ev-voyage-east6-1": check(row.choice == 1 and row.city == "kinsay", "branch proof")
			"ev-thread-kinsay": check(row.choice == 0, "thread proof")
			"ev-road-22": check(row.city.is_empty() and row.choice == -1, "unknown details")
			"copy": check(row.kind == "soundings" and row.city == "sofala", "recorded investigation")
			_: check(false, "invented " + row.id)
	s.flags["fl-voyage-east6-2a"] = true
	s.flags["thread.choice.kinsay.1"] = true
	for row in Notebook.entries(s, db):
		check(row.choice == -1, "conflicting evidence")
	old.state.notebook = [null, 1, {"kind":"event","id":4}, {"id":"old"},
		Notebook.entry("lead", "ev-road-22", "kinsay"), Notebook.entry("soundings", "water", "sofala")]
	check(SaveGame.deserialize(SaveGame._seal(old)).state.notebook.is_empty(), "malformed optional rows")
	return true


func restored_boundaries() -> bool:
	var s := fresh("kinsay")
	var opening := "ev-voyage-east6-1"
	var lead := {"op":"lead","id":opening,"value":"person","reason":"test"}
	var day := s.jdn
	executor.execute(s, [{"op":"days","value":1,"reason":"test"},
		{"op":"goto","value":"zayton","reason":"test"}, lead])
	check(s.leads[opening] == {"kinsay":"person"} and Notebook.entries(s, db).size() == 1,
		"moving during a choice cannot invent a second undated lead")
	check(s.notebook[0] == Notebook.entry("lead", opening, "kinsay", day, -1, "person"), "lead before move")
	s.city = "kinsay"
	executor.execute(s, [lead])
	check(s.notebook.size() == 1, "hearing the same lead again preserves its first date")
	var doc := SaveGame.serialize(s, WorldClock.new(s.jdn))
	var valid := Notebook.entry("event", opening, "kinsay", day, 1)
	for invalid in [0, 0.5, 13, "50", null, [], EffectExecutor.COIN_MAX + 50]:
		var bad := valid.duplicate()
		bad["coin_delta"] = invalid
		check(Notebook.restore([bad]) == [valid], "ignore malformed payment without losing the page")
	var capped := fresh("aden")
	capped.coins = EffectExecutor.COIN_MAX - 50
	var ctx := {"event_id":"ev-test-payment", "notebook_choice":0}
	executor.execute(capped, [{"op":"coins", "value":100, "reason":"test"}], ctx)
	check(Notebook.restore(capped.notebook)[0].get("coin_delta") == 50, "store only the actual payment")
	capped.coins = 0
	ctx.notebook_choice = 1
	executor.execute(capped, [{"op":"coins", "value":-50, "reason":"test"}], ctx)
	check(not capped.notebook.back().has("coin_delta"), "no charge when the payment fails")
	doc.state.notebook = [valid, valid, Notebook.entry("lead", "ev-voyage-east6-extra-1", "kinsay"),
		Notebook.entry("event", opening, "kinsay", day + 100, 1),
		{"kind":"event","id":opening,"city":"kinsay","choice":0.5}]
	doc.state.leads = {opening:{"kinsay":null,"zayton":[]}}
	doc.state.pursuit = {"kind":"lead","id":[opening]}
	doc.state.legacy.volumes = [null, {"death":[], "last_city":[], "notebook":[valid,valid]}]
	s = SaveGame.deserialize(SaveGame._seal(doc)).state
	check(s.notebook == [valid], "restore omits duplicate, forged opening, future and fractional rows")
	check(s.leads.is_empty() and s.pursuit.is_empty(), "ignore malformed lead sources and bookmark")
	check(s.legacy.volumes.size() == 1 and s.legacy.volumes[0].last_city is String
		and s.legacy.volumes[0].notebook == [valid], "recover valid inherited notes without malformed city")
	check(LegacyBook.current_volume(s).is_empty(), "skip malformed death record")
	s = fresh("kilwa")
	s.once_fired["ev-voyage-coast8-5aa"] = true
	check(Soundings.act(s, executor, "copy") and s.notebook[0].city == "kilwa", "copy obtained on Kilwa")
	s.notebook.clear()
	var recovered := Notebook.entries(s, db)
	check(recovered.back().id == "copy" and recovered.back().city == "", "old copy flag cannot prove which port")
	return true


func _init() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use node tools/test/run_isolated_godot.mjs tests/test_notebook.gd")
		quit(1)
		return
	db.load_all()
	for test in [events, encounters, investigation, directions, older_saves, restored_boundaries]:
		check(test.call() == true, "test completed")
	print("NOTEBOOK checks=", checks, " failures=", failures)
	quit(int(failures > 0))
