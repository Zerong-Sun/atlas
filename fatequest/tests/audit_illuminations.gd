extends "res://tests/smoke_folio.gd"

## Set FATEQUEST_RECORD_FRAMES=1 for a 30 Hz, in-engine sequence with --fixed-fps 30.
var serial := 0


func frames(count: int) -> void:
	var folder := evidence.path_join("frames")
	var record := OS.get_environment("FATEQUEST_RECORD_FRAMES") == "1" and DisplayServer.get_name() != "headless"
	if record:
		DirAccess.make_dir_recursive_absolute(folder)
	for i in count:
		await process_frame
		if record:
			await RenderingServer.frame_post_draw
			var path := folder.path_join("%04d.jpg" % serial)
			check(root.get_texture().get_image().save_jpg(path, 0.96) == OK, path)
			serial += 1


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	phase = "regions"
	root.size = Vector2i(1280, 720)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	Motion.reduce_motion = false
	await frames(22)
	main._draw_character()
	await frames(38)
	await page("candidates", main.get_node("BootCenter/BootScroll"))
	main._return_to_opening()
	await frames(16)
	Motion.reduce_motion = true
	main._begin(main.db.get_record("merchant"))
	await settle()
	clear_modals()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.coins = 7930
	var cultures := {}
	for city in main.db.get_table("cities"):
		var id := str(city.culture)
		check(Panels.Art.REGIONS.has(id), str(city.id) + " regional art")
		cultures[id] = true
	check(cultures.size() == 6, "all six regions present")
	for name in ["kinsay", "cascar", "venice", "constantinopolis", "cail", "tauris"]:
		main.state.city = name
		main._refresh_hud()
		main._open_city()
		await settle()
		var emblem := main._city_view.find_child("RegionalEmblem", true, false) as Control
		var region := Panels.Art.region(emblem)
		check(region == main.db.get_record(name).culture and cultures.has(region), name + " follows the city")
		cultures.erase(region)
		check(emblem.size.y > 24 and emblem.mouse_filter == Control.MOUSE_FILTER_IGNORE, "passive art")
		await page(name, main._city_view)
	Motion.reduce_motion = false
	await frames(18)
	main._open_market()
	var fx = main._market_layer.get_node("FolioMotion")
	if DisplayServer.get_name() != "headless":
		check(fx.amount < 1.0, "folded start")
	await frames(34)
	check(fx.amount == 1.0 and not fx.aperture.clip_contents, "paper lies flat")
	check(main._market_view.scale == Vector2.ONE, "type remains full size")
	main._market_view._close.pressed.emit()
	await frames(20)
	check(not main._market_layer.visible, "button closes after fold")
	main._open_party()
	await frames(35)
	key(KEY_ESCAPE)
	await frames(22)
	check(not main._party.layer.visible, "Escape closes after fold")
	main._open_market()
	await frames(2)
	key(KEY_ESCAPE)
	await frames(12)
	check(not main._market_layer.visible, "rapid reversal")
	main._open_market()
	await frames(14)
	check(main._market_layer.visible and fx.amount == 1.0, "reopening remains stable")
	Motion.reduce_motion = true
	key(KEY_ESCAPE)
	check(not main._market_layer.visible, "reduced motion closes immediately")
	print("ILLUMINATION failures=", failures)
	quit(1 if failures else 0)
