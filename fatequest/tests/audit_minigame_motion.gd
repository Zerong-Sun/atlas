extends SceneTree

## Exercise the real screens with and without movie capture. Never time video writes.
var samples: Array[int] = []
var last := 0
var failed := false
var recording := OS.has_feature("movie")
var elapsed := 0.0

func _initialize() -> void:
	call_deferred("_run")

func _process(dt: float) -> bool:
	elapsed += dt
	if elapsed > 50: quit(1)
	return false

func _frame() -> void:
	var now := Time.get_ticks_usec()
	if last > 0: samples.append(now-last)
	last = now

func measure() -> void:
	if recording: return
	last = 0
	samples.clear()
	RenderingServer.frame_post_draw.connect(_frame)

func report(label: String, completed: bool) -> void:
	if not completed:
		push_error(label + " did not reach its expected end state")
		failed = true
	if recording: return
	RenderingServer.frame_post_draw.disconnect(_frame)
	if samples.size() < 20:
		push_error("%s has too few frame intervals for P95 (%d)" % [label, samples.size()])
		failed = true
		return
	samples.sort()
	print("FRAME ",label," n=",samples.size()," median_ms=",samples[samples.size()/2]/1000.0,
		" p95_ms=",samples[floori(samples.size()*.95)]/1000.0," max_ms=",samples.back()/1000.0)

func _run() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin(main.db.get_record("merchant"))
	await process_frame
	main._dialog_layer.hide()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.seed = "harbor-night"
	main.state.city = "ormus"
	I18n.load_lang("zh")
	main._open_city()
	var table = main._city_table
	main._city_view._game_btn.pressed.emit()
	table._tale()
	await create_timer(4.5).timeout
	table._promise(0)
	await create_timer(.8).timeout
	measure()
	table._start("practice")
	await create_timer(.95).timeout
	for i in 6:
		var move: Dictionary = table.model.dice.advice()
		table._pick(move.index)
		if move.flip or i == 0:
			table._flip()
			await create_timer(.45).timeout
			if not move.flip: table._flip()
		await create_timer(.4).timeout
		table._load_ship(move.ship)
		await create_timer(.9).timeout
	report("dice", table.model.settled and table.model.dice.turn == 6)
	await create_timer(1.0).timeout
	table.close()
	main._practice_annex_method("tarot")
	measure()
	var lesson = main._lesson_ui._challenge_view
	await create_timer(1.3).timeout
	lesson._act("ask")
	await create_timer(1.6).timeout
	for i in 2:
		lesson._act("cell",lesson.engine.state.answer[i])
		await create_timer(.65).timeout
	lesson._act("submit")
	await create_timer(1.7).timeout
	report("tarot", lesson.engine.round_index == 1)
	lesson._act("leave")
	main._annex_layer.hide()
	main.state.city = "kinsay"
	main._open_city()
	main._city_view._game_btn.pressed.emit()
	table._shift(0)
	await create_timer(.6).timeout
	measure()
	for digit in "001322110023":
		table._move(int(digit))
		await create_timer(.25).timeout
	report("quay", table.model.settled and table.model.quay.solved())
	await create_timer(1.3).timeout
	table.close()
	main.queue_free()
	await process_frame
	# Let the movie mixer consume the music stop before shutting down.
	if recording:
		root.get_node("AudioDirector").queue_free()
		await create_timer(.55).timeout
	print("MINIGAMES · failed" if failed else "MINIGAMES · completed")
	quit(1 if failed else 0)
