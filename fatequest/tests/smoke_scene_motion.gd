extends SceneTree
## Real screen bindings, in an isolated campaign. Also runs with --gui.
var main
var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", reason)


func settle() -> void:
	for i in 3:
		await process_frame


func page(code: String) -> void:
	var ev: Dictionary = main.db.get_record("ev-voyage-" + code)
	main.state.city = ev.when.cities[0]
	main._show_event(ev)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use tools/test/run_isolated_godot.mjs")
		quit(1)
		return
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	main._begin_kinsay()
	await settle()
	Motion.reduce_motion = false
	Motion.duration_scale = 1
	main._open_walk()
	await settle()
	var walk = main._walk.air
	check(walk.birds and walk.leaves and not walk.rain, "daytime bridge")
	check(walk.mouse_filter == Control.MOUSE_FILTER_IGNORE, "field notes clickable")
	check(not main._city_view._air.is_processing(), "city backdrop sleeps behind walk")
	var before := SaveGame.serialize(main.state, main.clock).duplicate(true)
	var seed_before: int = main.rng._state
	var start: float = walk.elapsed
	walk._process(0.12)
	check(walk.elapsed > start, "moving clock")
	check(before == SaveGame.serialize(main.state, main.clock) and main.rng._state == seed_before, "campaign unchanged")
	main._walk._switch_light()
	check(not walk.birds and walk.plate == "scene-hangzhou-lake", "dusk")
	main._show_city_menu()
	check(not walk.is_processing() and main._city_view._air.is_processing(), "return to city")
	var dialog = main._dialog
	var air = main._story_air
	var ids := ["east6-1", "east6-2a", "inner6-1", "inner6-2b", "coast8-1", "coast8-2a"]
	for i in ids.size():
		page(ids[i])
		await settle()
		var actor = dialog._actor
		check(actor.actor == i and actor.is_visible_in_tree(), ids[i])
		check(not actor.get_global_rect().intersects(dialog.get_global_rect()), "text margin " + ids[i])
		check(actor.mouse_filter == Control.MOUSE_FILTER_IGNORE, "actor input")
		check(not main._city_view._air.is_processing(), "covered city")
		if i == 2:
			check(air.dusty and not air.birds, "Lop sand")
		if i == 4:
			check(air.birds and not air.dusty, "Malindi coast")
	Motion.reduce_motion = true
	await settle()
	var still: float = dialog._actor.elapsed
	dialog._actor._process(1.0)
	check(not air.moving and not dialog._actor.moving and still == dialog._actor.elapsed, "reduce while reading")
	Motion.reduce_motion = false
	Motion.duration_scale = 0
	await settle()
	check(not air.moving, "zero duration")
	Motion.duration_scale = 1
	await settle()
	check(air.moving and dialog._actor.moving, "resume")
	root.content_scale_size = Vector2i(744, 640)
	root.size = root.content_scale_size
	await settle()
	check(dialog._inline_actor.is_visible_in_tree() and not dialog._actor.is_processing(), "compact fallback")
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	await settle()
	for clue in ["east6-3a", "inner6-4a", "coast8-5aa"]:
		page(clue)
		await settle()
		check(not dialog._actor.visible and dialog._illustration.self_modulate.a == 1, "clue restored " + clue)
	var ending: Dictionary = main.db.get_record("ev-voyage-east6-5ac")
	main._present_result(ending.choices[0].resultText, ending, 0)
	await settle()
	check(not dialog._actor.visible and dialog._illustration.texture == MapArt.voyage_result(ending.id), "outcome intact")
	for id in SceneDensity.RAIN_SCENES:
		var event: Dictionary = main.db.get_record(id)
		check(not event.is_empty() and SceneDensity.weather({}, event) == "rain", id)
	page("south2-4b")
	await settle()
	check(air.rain and air.is_processing() and "rain" in main._audio.ambient_plan(), "rain and ambience")
	page("coast11-5bb")
	await settle()
	check(not air.rain and not "rain" in main._audio.ambient_plan(), "drum only imitates rain")
	check(SceneDensity.weather({"hazards": ["storm"]}) == "", "possible storm")
	check(SceneDensity.weather({"weather":"rain"}, {"scene":{"bg":"temple-interior"}}) == "", "indoors")
	main._dialog_layer.hide()
	check(not air.is_processing() and not dialog._actor.is_processing(), "hidden page")
	main.state.city = "kinsay"
	main._city_view.hide()
	main._clear_panel()
	main._map.center_on("kinsay")
	await settle()
	var flag = main._map._flag
	check(flag.mouse_filter == Control.MOUSE_FILTER_IGNORE, "marker input")
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		var pos: Vector2 = main._map.to_screen(main._map._city_pos["kinsay"])
		check(flag.visible and flag.position == pos - Vector2(0, 16), "flag anchored on map")
	main._show_transit({"kind":"sea", "weather":"storm"}, "ship", "zayton", 7, true)
	check(main._travel_air.rain and not flag.is_processing(), "rain on voyage plate")
	main._hide_transit()
	check(not main._travel_air.is_processing(), "stop on skip")
	print("SCENE_MOTION checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
