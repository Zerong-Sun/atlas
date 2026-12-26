extends "res://tests/smoke_exploration.gd"

const Work = preload("res://core/narrative/scene_work.gd")
const Four = preload("res://core/character/first_four.gd")
const Notebook = preload("res://core/world/notebook.gd")


func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("/tmp/fq-work-" + label + ".png")


func click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _press(parent: Node, action: String) -> void:
	var b := button(parent, "work_action", action)
	if b:
		b.pressed.emit()


func _check_note(id: String) -> void:
	var restored: WorldState = SaveGame.deserialize(SaveGame.read("auto")).state
	var rows := restored.notebook.filter(func(r): return r.kind == "field" and r.id == id)
	check(rows.size() == 1 and rows[0].city == main.state.city and rows[0].jdn == main.state.jdn, id + " dated once")
	check(restored.flags.has("field." + id), id + " saved")
	var title := I18n.t("ui.field." + id + ".title").strip_edges()
	var length := title.length() if I18n.lang() == "zh" else title.split(" ",false).size()
	check(length in range(1,11), id + " brief title")


func _play(line: String) -> bool:
	var prefix := "ev-voyage-" + line + "-"
	var id := prefix + "1"
	var proof := "work." + line + ".proof"
	main._begin(Four.candidate(main.db, Rng.new("scene-work"), line))
	await drain()
	await frames()
	var w = main._scene_work
	var box = main._dialog._work_box
	var day: int = main.state.jdn
	check(Four.line_of(main.state.character) == line, "named traveller")
	main._open_city()
	main._on_site_chosen(id)
	await frames()
	capture(line + "-page")
	var open := button(box, "scene_work", id)
	if open == null:
		return false
	var skipped: WorldState = main.state.duplicate_state()
	main.events.choose(main._current_event, 0, skipped, main.rng)
	skipped.city = main.db.get_record(prefix + "2a").when.cities[0]
	var local := Work.entry(main.db, skipped, prefix + "2a")
	check(local.get("local",false) and not skipped.flags.has("field."+proof), "local offer without invented proof")
	click_at(open.get_global_rect().get_center())
	await frames()
	check(main._top_modal() == w and w.controls.get_child(2).disabled, line + " inspection first")
	if not w.visible:
		return false
	click_at(w.pins[0].get_global_rect().get_center())
	check(SaveGame.deserialize(SaveGame.read("auto")).state.flags.has("work." + line + ".point0"), "saved first observation")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	main._input(key)
	await frames()
	check(main._top_modal() == main._dialog_layer, "escape returns to same story")
	check(main._load("auto"), "restore during inspection")
	await frames()
	main._on_site_chosen(id)
	await frames()
	open = button(box, "scene_work", id)
	if open == null:
		return false
	open.pressed.emit()
	await frames()
	check(w.controls.get_child(2).disabled, "one observation is insufficient")
	click_at(w.pins[1].get_global_rect().get_center())
	await frames()
	capture(line + "-art")
	_press(w.controls, "try")
	await frames()
	var project: Transform2D = w.sketch.get_global_transform()
	var scale: Vector2 = w.sketch.size / Vector2(720,405)
	if line == "coast1":
		_press(w.controls, "pick0")
		click_at(project * (Vector2(360,292) * scale))
		_press(w.controls, "pick0")
		click_at(project * (Vector2(360,265) * scale))
	else:
		if line == "coast8":
			_press(w.frame, "pick1")
			check(not main.state.flags.has("field." + proof), "need two sightings")
			Motion.reduce_motion = false
			_press(w.controls, "move")
			var tide: Tween = w.sketch._motion
			tide.pause()
			tide.custom_step(.5)
			w.pins[1].pressed.emit()
			click_at(project * (Vector2(426,228) * scale))
			check(not w.sketch.done and w.pins[1].disabled, "wait for the second tide reading")
			tide.custom_step(1.0)
			check(not w.pins[1].disabled, "stake is selectable after ebb")
			Motion.reduce_motion = true
		_press(w.frame, "pick1" if line == "coast9" else "pick0")
	await frames()
	capture(line + "-try")
	check(not main.state.flags.has("field." + proof), "wrong answer may retry")
	if line == "coast1":
		_press(w.controls, "pick0")
	else:
		var point: Vector2 = {"east5":Vector2(360,200), "coast9":Vector2(202,222), "coast8":Vector2(426,228)}[line]
		click_at(project * (point * scale))
	await frames()
	check(w.sketch.done and main.state.jdn == day and not EventMachine.played(main.state, id), "work preserves choice")
	if not w.sketch.done:
		return false
	_check_note(proof)
	capture(line + "-done")
	w.back.pressed.emit()
	var before: WorldState = main.state.duplicate_state()
	for i in 2:
		var arm := "a" if i == 0 else "b"
		var next := prefix + "2" + arm
		main.state = before.duplicate_state()
		main.events.choose(main.events.site(id, main.state), i, main.state, main.rng)
		check(Work.entry(main.db, main.state, next).is_empty(), "must reach the next town")
		main.state.city = main.db.get_record(next).when.cities[0]
		var spent: WorldState = main.state.duplicate_state()
		spent.flags["field.work." + line + (".used_b" if i == 0 else ".used_a")] = true
		check(Work.entry(main.db, spent, next).is_empty(), "cannot reuse the opposite branch proof")
		var other := prefix + ("2b" if i == 0 else "2a")
		check(Work.entry(main.db, main.state, other).is_empty(), "no evidence on the other branch")
		main._open_city()
		main._on_site_chosen(next)
		await frames()
		var use := button(box, "scene_work", next)
		if use == null:
			return false
		var rep: int = main.state.reputation("city", main.state.city)
		click_at(use.get_global_rect().get_center())
		use.pressed.emit()
		await frames()
		check(main.state.reputation("city", main.state.city) == rep + 1, "single reward")
		check(not Work.act(main.db, main.state, main.executor, next, "show"), "proof spent")
		_check_note("work." + line + ".used_" + arm)
		capture(line + "-used-" + arm)
		main._dialog_layer.hide()
	print("SCENE ", line, " both branches")
	return true


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(1100, 650)
	check(not Notebook.valid_field("work.fake.proof"), "unknown proof")
	for line in Four.STARTERS:
		if line == "coast8":
			root.size = Vector2i(960, 600)
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await frames()
		Motion.reduce_motion = true
		I18n.load_lang("zh")
		if not await _play(line):
			check(false, "incomplete run " + line)
		main.queue_free()
		await frames()
	print("SCENE WORK failures ", failures)
	quit(1 if failures else 0)
