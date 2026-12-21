extends SceneTree

const Case = preload("res://core/world/soundings.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var travel := Travel.new(db, executor)
var rng := Rng.new("soundings")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func restore(state: WorldState) -> WorldState:
	return SaveGame.deserialize(SaveGame.serialize(state, WorldClock.new(state.jdn))).state


func sail(state: WorldState, dest: String) -> void:
	var road := db.get_record("rt-kilwa-sofala")
	var trip := travel.depart(road, "ship", state, rng)
	check(trip.ok and state.city == dest, "travel to " + dest)
	check(not Case.act(state, executor, "copy"), "in transit")
	state.pending_events.clear()
	executor.execute(state, [{"op":"end_journey","value":true,"reason":"controlled-crossing"}])


func play(first: String, second: String, finished: bool) -> void:
	var state := WorldState.new()
	state.seed = "soundings"
	state.city = "kilwa"
	state.jdn = GameDate.from_gregorian(1325, 6, 14).jdn
	state.revealed["rt-kilwa-sofala"] = 1
	state.coins = 10000
	state.pursuit = {"kind":"city", "id":"zanzibar"}
	if finished:
		state.once_fired["ev-thread-sofala-return"] = true
		state.once_fired[Case.LEAD] = true
	var original := state.once_fired.duplicate()
	check(Case.act(state, executor, "trace"), "independent visit")
	check(not Case.act(state, executor, first), "cannot compare before getting a copy")
	sail(state, "sofala")
	check(Case.act(state, executor, "message"), "pass word to skipper")
	sail(state, "kilwa")
	check(not Case.act(state, executor, first), "word alone is not evidence")
	sail(state, "sofala")
	for key in Case.INSPECTIONS:
		check(Case.act(state, executor, key), key)
	check(Case.act(state, executor, "water"), "water guess")
	check(Case.act(state, executor, "copy"), "obtain copy")
	check(not Case.act(state, executor, "copy"), "double click")
	check(not Case.act(state, executor, first), "island record not here yet")
	state = restore(state)
	sail(state, "kilwa")
	check(Case.seen(state, "trace") and Case.guess(state) == "water", "recover mark and guess")
	check(not Case.act(state, executor, "checked"), "need a comparison")
	check(Case.act(state, executor, first), first)
	check(Case.act(state, executor, "knots") and Case.guess(state) == "knots", "revise")
	check(Case.act(state, executor, "withdraw") and Case.guess(state).is_empty(), "withdraw")
	check(Case.seen(state, first), "facts survive revision")
	check(Case.act(state, executor, "checked"), "one source sufficient")
	state = restore(state)
	check(not Case.act(state, executor, "checked"), "do not settle twice")
	check(Case.act(state, executor, second), "other proof remains accessible")
	check(state.leads.has(Case.LEAD) != finished, "only suggest an unopened story")
	check(state.coins == 10000 - 4 * 1400, "only paid fares")
	sail(state, "sofala")
	check(Case.act(state, executor, "report"), "report back")
	check(not Case.act(restore(state), executor, "report"), "no duplicate delivery")
	check(state.once_fired == original and state.pursuit.id == "zanzibar", "preserve events and pursuit")


func variants() -> bool:
	var machine := EventMachine.new(db, ConditionEvaluator.new(db), executor)
	for suffix in ["5aa", "5ab", "5ba", "5bb"]:
		var s := WorldState.new()
		s.seed = "sofala-" + suffix
		s.jdn = GameDate.from_gregorian(1325, 6, 14).jdn
		s.city = "sofala"
		s.coins = 10000
		s.revealed[Case.ROUTE] = 1
		s.flags["fl-voyage-coast8-" + suffix] = true
		s.pursuit = {"kind":"free", "id":""}
		var finale := db.get_record("ev-voyage-coast8-" + suffix)
		check(machine.choose(finale, 0, s, rng).resolved, "original finale " + suffix)
		check(not machine.choose(finale, 0, s, rng).resolved, "no repeat " + suffix)
		check(s.coins == 10800 and s.reputation("city","sofala") == 2, "original settlement " + suffix)
		check(Case.act(s, executor, "memo") and not Case.seen(s,"copy"), "note only")
		s = restore(s)
		check(not Case.act(s, executor, "memo") and Case.seen(s,"memo"), "retained note")
		sail(s,"kilwa")
		check(not Case.act(s, executor, "lines"), "memo never substitutes for readings")
		check(Case.act(s, executor, "copy"), "obtain island duplicate")
		check(Case.act(s, executor, "lines") and Case.act(s, executor, "checked"), "compare island copy")
		check(not Case.seen(s, "reply") and s.pursuit.kind == "free", "no invented message or goal")
		check(not Case.act(restore(s), executor, "checked"), "retained result")
	var old := WorldState.new()
	old.city = "sofala"
	old.coins = 10000
	old.jdn = GameDate.from_gregorian(1292, 1, 1).jdn
	old.once_fired["ev-voyage-south3-5ac"] = true
	check(not Case.passage(old, travel).known, "no disclosure of an uncharted exit")
	old.revealed[Case.ROUTE] = 1
	check(Case.act(old, executor, "message"), "send without finale")
	sail(old,"kilwa")
	check(Case.act(old, executor, "copy") and Case.seen(old,"reply"), "reply recovers duplicate")
	check(Case.act(old, executor, "tides") and Case.act(old, executor, "checked"), "legacy finale permits local check")
	check(not old.leads.has(Case.LEAD), "no invitation to finished legacy voyage")
	var witness := WorldState.new()
	witness.seed = "kilwa-source"
	witness.city = "kilwa"
	witness.jdn = old.jdn
	witness.flags = {"soundings.copy":true, "soundings.lines":true}
	executor.execute(witness,[{"op":"lead", "id":Case.LEAD, "value":"person", "reason":"test"}])
	check(Case.act(witness, executor, "checked"), "independent recruit")
	check(Case.Logbook.lead_sources(restore(witness), Case.LEAD, "kilwa") == ["person","soundings"], "both witnesses preserved")
	return true


func press(main, action: String) -> void:
	for btn in main._bag.list.get_children():
		if btn is Button and btn.get_meta("sounding","") == action:
			check(btn.is_visible_in_tree() and not btn.disabled, "active button " + action)
			btn.pressed.emit()
			await process_frame
			check(Case.seen(main.state, action), "button committed " + action)
			return
	check(false, "no button " + action)


func test_notes() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Motion.reduce_motion = true
	main._begin(main.db.get_record("cartographer"))
	await process_frame
	main.state.city = "kilwa"
	main.state.revealed["rt-kilwa-sofala"] = 1
	main._open_city()
	main._city_view.news_button.pressed.emit()
	await process_frame
	await press(main,"trace")
	main._bag.layer.hide()
	sail(main.state,"sofala")
	main._refresh_hud()
	main._open_city()
	main._open_bag()
	await process_frame
	await press(main,"water")
	await press(main,"memo")
	check(not Case.seen(main.state, "copy"), "note did not grant a copy")
	var size: int = main.state.notebook.size()
	var read_memo := false
	main._open_notebook()
	await process_frame
	for btn in main._bag.list.get_children():
		if btn is Button and btn.get_meta("entry", "") == "journey.soundings_memo":
			btn.pressed.emit()
			await process_frame
			read_memo = main._bag.list.get_child(btn.get_index() + 1).visible
			break
	check(read_memo and main.state.notebook.size() == size and not Case.seen(main.state, "copy"), "reading never grants evidence")
	main._open_bag(true)
	await process_frame
	await press(main,"copy")
	check(main._load("auto") and Case.seen(main.state,"copy"), "autofiled copy")
	sail(main.state,"kilwa")
	I18n.load_lang("en")
	main._refresh_hud()
	main._open_city()
	main._open_bag()
	await process_frame
	await press(main,"tides")
	await press(main,"knots")
	await press(main,"checked")
	await press(main,"lines")
	check(main._load("auto") and Case.seen(main.state,"checked"), "autofiled result")
	sail(main.state,"sofala")
	main._refresh_hud()
	main._open_city()
	main._open_bag()
	await process_frame
	await press(main,"report")
	check(I18n.missing_keys().is_empty(), "no missing translations")


func _init() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use node tools/test/run_isolated_godot.mjs tests/test_soundings.gd")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	db.load_all()
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for key in Case.PROOFS + Case.INSPECTIONS + ["trace", "checked", "message", "copy", "report"]:
			check(I18n.has("ui.soundings." + key) and I18n.has("ui.soundings." + key + ".result"), lang + key)
	var island := WorldState.new()
	island.city = "kilwa"
	check(not Case.available(island, "copy"), "an early visit only gives a tide mark")
	for ending in ["5aa", "5ab", "5ba", "5bb"]:
		island.once_fired = {"ev-voyage-coast8-" + ending: true}
		check(Case.available(island, "copy"), "pilot keeps a spare " + ending)
	check(Case.act(island, executor, "copy") and Case.act(island, executor, "tides"), "missed copy recovered without another crossing")
	check(island.notebook[0].city == "kilwa", "duplicate credited at the island")
	check(variants(), "variants completed")
	play("lines", "tides", false)
	play("tides", "lines", true)
	await test_notes()
	print("SOUNDINGS checks=", checks, " failures=", failures)
	quit(int(failures > 0))
