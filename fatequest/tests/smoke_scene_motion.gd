extends SceneTree
## Real screen bindings, in an isolated campaign. Also runs with --gui.
const Cast = preload("res://game/fx/cast.gd")
const Flag = preload("res://game/fx/pennant.gd")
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


# A city card can be behind a dialog while its parent is still visible.
func city_overlays() -> void:
	var city = main._city_view
	var card: Button
	var flag: Control
	var cast: Control
	for button in city._figures.get_children():
		for child in button.find_children("*", "Control", true, false):
			if child is Flag and not card:
				card = button
				flag = child
			elif child is Cast:
				cast = child
	check(card != null and cast != null, "Hangzhou has interactive flags and a portrait")
	if card == null or cast == null:
		return
	card.grab_focus()
	await settle()
	check(flag.visible and flag.mouse_filter == Control.MOUSE_FILTER_IGNORE, "focus shows decorative pennant")
	check(cast.is_processing(), "city portrait runs before opening page")
	page("east6-1")
	await settle()
	check(not cast.is_processing() and not flag.is_processing(), "covered city decorations pause")
	main._dialog_layer.hide()
	await settle()
	check(cast.is_processing(), "visible city portrait resumes")


func weather_pages() -> void:
	var air = main._story_air
	var audio = main._audio
	var original: WorldState = main.state.duplicate_state()
	main.state.city = "kinsay"
	main._show_event(main.db.get_record("ev-kinsay-umbrellastall"))
	await settle()
	check(air.rain and "rain" in audio.ambient_plan(), "umbrella stall in rain")
	main._dialog._choices.get_child(0).pressed.emit()
	await settle()
	check(main._dialog.is_result_page(), "real umbrella delivery")
	check(not air.rain and "rain" not in audio.ambient_plan(), "next day is sunny")
	main._on_event_dismissed()
	main.state.city = "paukin"
	main._show_event(main.db.get_record("ev-paukin-threadcover"))
	await settle()
	main._dialog._choices.get_child(1).pressed.emit()
	await settle()
	check(main._dialog.is_result_page() and air.rain and "rain" in audio.ambient_plan(), "second shower")
	var balance: int = main.state.coins
	check(main._load("auto"), "restore second shower from disk")
	await settle()
	check(main._dialog.is_result_page() and air.rain and "rain" in audio.ambient_plan(), "rain mix restored")
	check(main.state.coins == balance, "restoring weather did not replay a choice")
	if DisplayServer.get_name() != "headless":
		var audible := false
		for player: AudioStreamPlayer in audio._amb_players:
			if player.get_meta("ambient_name", "") == "rain":
				audible = player.playing and player.stream != null and not player.stream_paused
		check(audible, "rain recording is playing after reload")
	main._on_event_dismissed()
	check("rain" not in audio.ambient_plan(), "return to dry city")
	main.state.city = "lop"
	main._show_event(main.db.get_record("ev-lop-shrine"))
	await settle()
	check(not air.is_processing(), "no wind inside the cave")
	page("south2-4a")
	await settle()
	check(not air.is_processing(), "no swallows inside the warehouse")
	main.state.city = "samarcanda"
	main._show_event(main.db.get_record("ev-samarcanda-c-followup"))
	await settle()
	check(not air.rain, "before the shower")
	main._dialog._choices.get_child(0).pressed.emit()
	await settle()
	check(main._dialog.is_result_page() and air.rain and "rain" in audio.ambient_plan(), "shower starts in result")
	main._on_event_dismissed()
	main.state.city = "aden"
	main.state.active_journey = {"route":"rt-jeddah-aden", "origin":"jeddah"}
	main.state.pending_events.append("ev-coast-road-9")
	check(main._show_next_pending_event(), "coastal incident queued")
	await settle()
	check(air.rain and "rain" in audio.ambient_plan(), "rain aboard")
	main._dialog._choices.get_child(1).pressed.emit()
	await settle()
	check(main._dialog.is_result_page() and not air.rain and "rain" not in audio.ambient_plan(), "storm passes at sea")
	main.state = original
	main._refresh_hud()
	main._dialog_layer.hide()
	main._open_city()
	await settle()


func coastal_scenes() -> void:
	var original: WorldState = main.state.duplicate_state()
	for link in main.db.get_table("routes"):
		if link.kind != "coastal":
			continue
		for mode in link.modes:
			main.state.active_journey = {"route": link.id, "mode": mode}
			var expected := "sea" if mode == "ship" else "land"
			check(main._journey_scene().kind == expected, link.id + " " + mode)
	main.state.active_journey = {"route": "removed-route", "mode": "ship"}
	check(main._journey_scene().kind == "sea", "legacy voyage with missing route")
	var route: Dictionary = main.db.get_record("rt-aden-dufar")
	for mode in ["ship", "foot", "caravan"]:
		main.state = original.duplicate_state()
		main.state.city = "aden"
		main.state.coins = 100000
		main.state.revealed[route.id] = 1
		main._perform_depart(route, mode)
		var at_sea: bool = mode == "ship"
		check(main.state.active_journey.get("mode") == mode, "depart by " + mode)
		check(("waves" in main._audio.ambient_plan()) == at_sea, "departure mix " + mode)
		check((main._travel_air.plate == "load-seaship") == at_sea, "departure plate " + mode)
		main._hide_transit()
		main._show_event(main.db.get_record("ev-road-fadlan-30"))
		await settle()
		var plan: PackedStringArray = main._audio.ambient_plan()
		check((main._story_air.plate == "scene-voyage-sea") == at_sea, mode + " coastal scenery")
		check(("waves" in plan) == at_sea and ("horse_hooves" in plan) != at_sea, mode + " coastal sound")
		check("rain" in plan and main._story_air.rain, mode + " keeps weather")
		main._dialog_layer.hide()
	check(route.kind == "coastal", "presentation keeps the shared route untouched")
	main.state = original
	main._refresh_hud()
	main._open_city()
	await settle()


func asset_boundaries() -> void:
	var invalid := AtlasTexture.new()
	invalid.atlas = preload("res://assets/art/voyage-plates.png")
	check(Cast.index_for(null) == -1 and Cast.index_for(invalid) == -1, "no actor from empty crop")
	invalid.region = Rect2(-16, 0, 8, 8)
	check(Cast.index_for(invalid) == -1, "no actor from negative crop")
	invalid.region = Rect2(Vector2.ZERO, invalid.atlas.get_size())
	check(Cast.index_for(invalid) == -1, "whole sheet must stay intact")
	var flag := Flag.new()
	var bounds := Rect2(0, 0, 260, 170)
	flag.position = Vector2(150, 90)
	check(flag.fits(bounds, []) and not flag.fits(bounds, [Rect2(164, 57, 20, 20)]), "flag avoids controls")
	for pos in [Vector2(0, 60), Vector2(248, 60), Vector2(50, 10), Vector2(120, 175)]:
		flag.position = pos
		check(not flag.fits(bounds, []), "flag cropped at " + str(pos))
	flag.free()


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
	asset_boundaries()
	await city_overlays()
	await weather_pages()
	await coastal_scenes()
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
		var blocked := Rect2(pos + Vector2(10, -50), Vector2(12, 14))
		main._map.label_exclusions.append(blocked)
		main._map.queue_redraw()
		await settle()
		RenderingServer.force_draw()
		check(not flag.visible, "map control excludes flag")
		main._map.label_exclusions.pop_back()
		var old_pan: Vector2 = main._map.pan
		main._map.pan.x += main._map.projection.origin.x + main._map.projection.width - pos.x - 4
		main._map.queue_redraw()
		await settle()
		RenderingServer.force_draw()
		check(not flag.visible, "no partial flag past map edge")
		main._map.pan = old_pan
		main._map.queue_redraw()
		await settle()
	main._show_transit({"kind":"sea", "weather":"storm"}, "ship", "zayton", 7, true)
	check(main._travel_air.rain and not flag.is_processing(), "rain on voyage plate")
	main._hide_transit()
	check(not main._travel_air.is_processing(), "stop on skip")
	print("SCENE_MOTION checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
