extends SceneTree

const Case = preload("res://core/world/east_inquiry.gd")
const View = preload("res://game/ui/east_inquiry.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var machine := EventMachine.new(db, ConditionEvaluator.new(db), executor)
var rng := Rng.new("east-inquiry")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func fresh() -> WorldState:
	var state := WorldState.new()
	state.city = "kinsay"
	state.seed = "east-inquiry"
	state.jdn = GameDate.from_gregorian(1292, 4, 11).jdn
	state.pursuit = {"kind":"free","id":""}
	return state


func choose(state: WorldState, step: String, index := 0) -> void:
	var id := Case.PREFIX + step
	var scene := db.get_record(id)
	check(Case.local_scene(state) == id, "original appointment " + step)
	var before := Case.context_key(state, id, false)
	check(before.is_empty() or I18n.has(before), "translated lead-in " + before)
	check(machine.choose(scene, index, state, rng).resolved, "story " + id)
	var after := Case.context_key(state, id, true)
	check(after.is_empty() or I18n.has(after), "translated result " + after)


func act(state: WorldState, action: String) -> void:
	var once := state.once_fired.duplicate()
	check(Case.act(state, executor, action), state.city + " " + action)
	check(once == state.once_fired and state.pursuit.kind == "free" and state.coins == 0, "optional " + action)


func reverse(state: WorldState) -> void:
	state.city = "chamba"
	for id in ["window", "board", "tune", "arrivals"]:
		act(state, id)
	check(Case.local_scene(state).is_empty() and Case.ending(state).is_empty(), "no premature finale")
	state.city = "fuju"
	act(state, "yard")
	check("show_papers" not in Case.actions(state), "no borrowed evidence")
	state.city = "zayton"
	act(state, "frame")
	act(state, "gesture")
	check(not Case.examining(state) and not Case.act(state, executor, "demo"), "no premature answer")
	state.city = "tanpiju"
	act(state, "raftsman")
	state.city = "kinsay"
	act(state, "show_tune")
	act(state, "show_window")
	check(state.once_fired.is_empty() and state.leads.has(Case.PREFIX + "1"), "rumour, not promise")


func play(end: String, method: String) -> bool:
	var s := fresh()
	var arm := end.substr(1, 1)
	if method == "revise":
		reverse(s)
	act(s, "memory_alo")
	act(s, "memory_sailor")
	choose(s, "1", int(arm == "b"))
	check(not Case.act(s, executor, "home_" + arm), "no premature reunion")
	s.city = "tanpiju"
	if arm == "b":
		act(s, "bow")
		act(s, "stern")
	choose(s, "2" + arm)
	if arm == "a":
		act(s, "view.sailor")
		act(s, "view.overlay")
		act(s, "corner")
		act(s, "base")
	s.city = "zayton"
	check(not Case.act(s, executor, "verify"), "cannot verify without evidence")
	check(not Case.act(s, executor, "demo"), "help is gradual")
	if method == "revise":
		act(s, "guess.mistake" if arm == "a" else "guess.fishing")
		var before := s.notebook.duplicate(true)
		executor.execute(s, [{"op":"days","value":1,"reason":"break"}])
		s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
		check(s.notebook == before and Case.seen(s, "wrong_" + arm), "overnight wrong guess")
		if arm == "a":
			for id in ["view.shore", "view.deck", "view.flood", "guess.angle"]:
				act(s, id)
		else:
			for boat in Case.BOATS:
				act(s, "listen." + boat)
			act(s, "guess.cargo")
		act(s, "verify")
		check(not Case.act(s, executor, "verify"), "one proof")
		check(Case.context_key(s, Case.PREFIX + "3" + arm, false).ends_with("revised_" + arm), "new dialogue")
	elif method == "demo":
		for id in ["detail","position","demo"]:
			act(s, id)
	else:
		act(s, "skip")
	check(Case.resolved(s, arm) == (method != "skip"), "skip gives no false proof")
	choose(s, "3" + arm)
	s.city = "fuju"
	var item := "show_papers" if arm == "a" else "show_knot"
	act(s, item)
	check(not Case.act(s, executor, item), "one showing")
	choose(s, "4" + arm, int(end.ends_with("d")))
	s.city = "chamba"
	choose(s, end)
	var rep := s.reputation("city", "chamba")
	check(rep == 1 and Case.ending(s) == end, "original end and reward " + end)
	check(not machine.choose(db.get_record(Case.PREFIX + end), 0, s, rng).resolved, "no repeat reward")
	for id in ["after_" + end, "puppet", "boatwoman"]:
		act(s, id)
		check(not Case.act(s, executor, id), "one epilogue " + id)
	s.city = "kinsay"
	act(s, "home_" + arm)
	check(s.reputation("city", "chamba") == rep and Case.local_scene(s).is_empty(), "return")
	for row in s.notebook:
		if row.kind == "field":
			var key: String = "ui.field." + row.id
			check(I18n.has(key + ".body") and I18n.has(key + ".title"), "translated " + key)
			if I18n.lang() == "zh":
				check(I18n.t(key + ".title").length() <= 10, "short " + key)
	return true


func audio() -> bool:
	for boat in Case.BOATS:
		var clip := View.sample(boat)
		check(clip.data.size() == 14 * View.CELL, "seven cells " + boat)
		for i in 7:
			var offset := i * 2 * View.CELL
			var silent := clip.data.slice(offset, offset + 2 * View.CELL).count(0) == 2 * View.CELL
			check(silent == (i == (4 if boat == "cargo" else 6)), "audible rest " + boat + str(i))
	return true


func press(main, id: String) -> void:
	for child in main._bag.list.get_children():
		if child is Button and child.get_meta("east","") == id:
			check(child.is_visible_in_tree() and not child.disabled, "interactive " + id)
			child.grab_focus()
			child.pressed.emit()
			return
	check(false, "missing button " + id)


func integration(arm: String) -> bool:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Motion.reduce_motion = true
	main._begin(main.db.get_record("cartographer"))
	await process_frame
	var s: WorldState = main.state
	s.city = "zayton"
	s.flags[Case.FLAG + "3" + arm] = true
	if arm == "b":
		executor.execute(s, [{"op":"field_note", "id":"journey.echo", "reason":"port-observation"}])
	main._open_city()
	var third := Case.PREFIX + "3" + arm
	main._on_site_chosen(third)
	await process_frame
	check(main._bag.layer.visible and main._bag.section == "east", "site opens evidence")
	if arm == "a":
		for id in ["view.overlay", "base", "corner", "view.shore", "view.deck", "view.flood", "guess.angle", "verify"]:
			press(main, id)
			await process_frame
	else:
		check(main._bag.list.get_children().any(func(row):
			return row is Label and row.text == I18n.t("ui.field.journey.echo.body")), "crew clue visible")
		AudioServer.set_bus_mute(0, true)
		for id in ["listen.ferry", "listen.cargo", "listen.fishing", "listen.cargo", "guess.cargo", "verify"]:
			press(main, id)
			await process_frame
		check(main.get_node_or_null("EastBeats") == null, "muted game can solve")
		check(Case.seen(s, "cargo") and Case.seen(s, "ferry") and Case.seen(s, "fishing"), "all answers visible")
	check(main._bag.list.get_viewport().gui_get_focus_owner() != null, "keyboard focus survives refresh")
	check(Case.resolved(s, arm), "player verified " + arm)
	check(Case.resolved(SaveGame.deserialize(SaveGame.read("auto")).state, arm), "autosave after verification")
	if arm == "b" and DisplayServer.get_name() != "headless":
		AudioServer.set_bus_mute(0, false)
		var count := s.notebook.size()
		for boat in Case.BOATS:
			press(main, "listen." + boat)
			var player := main.get_node_or_null("EastBeats") as AudioStreamPlayer
			check(player != null and player.playing and player.stream.data == View.sample(boat).data, "play " + boat)
		check(s.notebook.size() == count, "replays never double book")
	press(main, "site.3")
	await process_frame
	if main.has_node("EastBeats"):
		check(not main.get_node("EastBeats").playing, "song stops when story opens")
	check(main._dialog_layer.visible and main._current_event.id == third, "continue into original scene")
	main.queue_free()
	await process_frame
	return true


func _init() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use node tools/test/run_isolated_godot.mjs tests/test_east_inquiry.gd")
		quit(1)
		return
	call_deferred("_run")


func _run() -> void:
	db.load_all()
	check(audio(), "sound test completed")
	for language in ["zh","en"]:
		I18n.load_lang(language)
		for end in Case.ENDINGS:
			for method in ["revise", "demo", "skip"]:
				check(play(end, method), "completed " + end + method)
		check(await integration("a" if language == "zh" else "b"), "UI completed " + language)
		check(I18n.missing_keys().is_empty(), "missing translations %s" % [I18n.missing_keys()])
	print("EAST_INQUIRY checks=", checks, " failures=", failures)
	quit(int(failures > 0))
