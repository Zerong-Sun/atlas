extends SceneTree

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		printerr("FAIL ", label)
		failures += 1

func frame(label: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await create_timer(.62).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/zayton/visit-" + label + ".png")

func wait_audio(ms: int) -> void:
	# Scene timers can expire on the first long render frame. Audio runs
	# on a different clock, so measure elapsed wall time from the press.
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await process_frame

func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(2)
		return
	await process_frame
	var main = load("res://game/screens/main.tscn").instantiate()
	preload("res://tests/story_ui_driver.gd").unlocked_desk()
	root.add_child(main)
	await process_frame
	main._desk.get_node("OpeningLeaf/BeginZaytonButton").pressed.emit()
	preload("res://tests/story_ui_driver.gd").depart(main)
	await process_frame
	main._on_event_dismissed()
	await frame("city")
	var city = main._city_view
	var market = main._south_market
	var use_3d := OS.get_environment("FQ_3D") == "1"
	var start: int = main.state.coins
	city._chart_btn.pressed.emit()
	await frame("plan")
	for site in city._figures.get_children():
		if site.get_meta("event_id","") == "hall":
			city._chart.get_child(site.get_index()).pressed.emit()
	await frame("hall")
	check(main._top_modal() == market and market.place == "hall", "select dance from map")
	check(market._music.playing and market._stage.visible and (market._stage is SubViewportContainer if use_3d else market._stage.texture.resource_path.ends_with("pose_hall.png")), "music and performance")
	if market._director != null:
		check(market._director._song_timer.paused, "defer background music during the performance")
	market._actions.get_child(0).pressed.emit()
	check(market._paused and market._music.stream_paused, "pause requested immediately")
	# The audio thread can finish the current mix after the pause request.
	# Sample a settled position over several mix periods, independent of FPS.
	var at_press: float = market._music.get_playback_position()
	await wait_audio(100)
	var t: float = market._music.get_playback_position()
	check(absf(t - at_press) < .05, "pause only drains the last audio buffer")
	await wait_audio(120)
	check(is_equal_approx(market._music.get_playback_position(), t) and market._music.stream_paused, "pause")
	market._actions.get_child(1).pressed.emit()
	await wait_audio(120)
	check(not market._paused and not market._music.stream_paused and market._music.get_playback_position() > 0, "restart")
	market._nav.get_node("song").pressed.emit()
	await frame("song")
	check(market._shader.get_shader_parameter("singing") if use_3d else market._stage.texture.resource_path.ends_with("pose_song.png"), "song pose")
	market._nav.get_node("cakes").pressed.emit()
	await frame("cakes")
	check(not market._music.playing and not market._stage.visible, "stop at stall")
	if market._director != null:
		check(not market._director._song_timer.paused, "background timer resumes")
		for player: AudioStreamPlayer in market._director._stem_players.values():
			check(not player.stream_paused, "background tracks resume")
	market._actions.get_child(0).pressed.emit()
	market._actions.get_child(1).pressed.emit()
	check(main.state.coins == start - 150, "prices")
	main.executor.execute(main.state,[{"op":"coins","value":-main.state.coins,"reason":"test"}])
	market._actions.get_child(0).pressed.emit()
	check(main.state.coins == 0,"no overdraft")
	market._nav.get_node("silk").pressed.emit()
	market._actions.get_child(0).pressed.emit()
	await frame("weave")
	check(market._bg.texture != null, "weave view")
	market._nav.get_node("bazaar").pressed.emit()
	await frame("street")
	market._nav.get_child(-1).pressed.emit()
	check(not market.visible and city._chart.visible and main._top_modal() == null, "back to chart")
	print("ZAYTON MARKET failures=",failures)
	quit(1 if failures else 0)
