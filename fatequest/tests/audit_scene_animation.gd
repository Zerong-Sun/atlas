extends "res://tests/smoke_scene_work.gd"

## Deterministic sampling of the actual Godot tween, independent of screen
## capture latency. In headless mode this only verifies the timing and state.
func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(1100,650)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang("zh")
	main._begin(Four.candidate(main.db,Rng.new("animation"),"coast9"))
	await drain()
	main._open_city()
	main._on_site_chosen("ev-voyage-coast9-1")
	await frames()
	var open := button(main._dialog._work_box,"scene_work","ev-voyage-coast9-1")
	if not open:
		quit(1)
		return
	open.pressed.emit()
	var w = main._scene_work
	w.pins[0].pressed.emit()
	w.pins[1].pressed.emit()
	Motion.reduce_motion = false
	_press(w.controls,"try")
	var interrupted: Tween = w.sketch._motion
	_press(w.controls,"again")
	check(not interrupted.is_valid(), "leaving the bench cancels the reading")
	_press(w.controls,"try")
	# Exercise automatic completion as well as deterministic sampling.
	await create_timer(1.75).timeout
	check(not w.sketch.measuring and w.pins[2].is_visible_in_tree() and not w.pins[2].disabled, "live cord unlocks the knot")
	var live_only := OS.get_environment("FQ_CORD_LIVE_ONLY") == "1"
	if live_only:
		_press(w.frame,"pick3")
		await frames()
		check(w.sketch.done and main.state.flags.has("field.work.coast9.proof"), "real-time proof")
		print("LIVE CORD failures=", failures)
		quit(int(failures>0))
		return
	_press(w.controls,"again")
	_press(w.controls,"try")
	var motion: Tween = w.sketch._motion
	motion.pause()
	await frames()
	check(w.sketch._reach == 0.0,"cord begins at little finger")
	var knot: Vector2 = Vector2(202,222) * w.sketch.size / Vector2(720,405)
	check(w.sketch.target_at(knot) == -1 and w.pins[2].disabled, "unlaid knot is unavailable")
	w.pins[2].pressed.emit()
	click_at(w.sketch.get_global_transform() * knot)
	check(not main.state.flags.has("field.work.coast9.proof"), "early input cannot award evidence")
	for frame in 32:
		motion.custom_step(.05)
		await process_frame
		capture("cord-%02d" % frame)
		if frame == 15:
			check(w.sketch._reach > .1 and w.sketch._reach < .8,"cord paying out")
	check(w.sketch._reach == 1.0,"laid taut")
	_press(w.frame,"pick3")
	await frames()
	check(w.sketch.done,"interactive after animation")
	await create_timer(.75).timeout
	capture("cord-32")
	print("CORD MOTION failures=", failures)
	quit(int(failures>0))
