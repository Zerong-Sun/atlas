extends SceneTree
## Run through tools/test/run_isolated_godot.mjs. --gui also saves review stills.
const Port = preload("res://game/zayton/port.gd")
var failures := 0
var main

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func capture(label: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await create_timer(.9).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/zayton/game-" + label + ".png")

func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(2)
		return
	await process_frame
	main = load("res://game/screens/main.tscn").instantiate()
	preload("res://tests/story_ui_driver.gd").unlocked_desk()
	root.add_child(main)
	await process_frame
	for key in Port.PLACES:
		check(Port.shot("ev-zayton-" + key) != null, "render for " + key)
	check(Port.shot("ev-tauris-a") == null, "no port art outside Zayton")
	await capture("desk")
	main._desk.get_node("OpeningLeaf/BeginZaytonButton").pressed.emit()
	preload("res://tests/story_ui_driver.gd").depart(main)
	check(main.state.city == "zayton" and main.clock.year() == 1292, "direct opening")
	await capture("soup")
	check(main._port_shot.texture.resource_path.ends_with("/soup.png"), "arrival at soup stall")
	var help: Button
	for item in main._dialog._choices.get_children():
		if item is Button and item.get_meta("choice_index", -1) == 3:
			help = item
	check(help != null and not help.disabled, "helping Ahe is available")
	if help == null:
		quit(1)
		return
	help.pressed.emit()
	await process_frame
	check(main._result_then_chain, "invitation result precedes the search")
	main._on_event_dismissed()
	await capture("studio")
	check(main._current_event.id == "ev-zayton-battuta-a", "painter visit")
	check(main._port_shot.texture.resource_path.ends_with("/studio.png"), "portrait wall")
	main._on_dialog_choice(0)
	await process_frame
	main._on_event_dismissed()
	await capture("quay")
	var city = main._city_view
	check(city.visible, "back to port")
	city._chart_btn.pressed.emit()
	await capture("chart")
	check(city._chart.visible, "chart open")
	var clicked := false
	for pin: Button in city._chart.get_children():
		var site: Button = city._figures.get_child(pin.get_index())
		check(pin.disabled == site.disabled, "same eligibility")
		check(Rect2(Vector2.ZERO, city._chart.size).encloses(pin.get_rect()), "pin within map")
		if site.get_meta("event_id") == "ev-zayton-fanfang" and not pin.disabled:
			pin.pressed.emit()
			clicked = true
	await process_frame
	check(clicked and main._current_event.id == "ev-zayton-fanfang", "map opens silk shop")
	main._on_event_dismissed()
	await process_frame
	check(city._chart.visible, "return to map")
	main.state.city = "tauris"
	main._open_city()
	await process_frame
	check(not city._chart_btn.visible and city._chart == null, "no chart in other cities")
	print("ZAYTON PORT failures=", failures)
	quit(1 if failures else 0)
