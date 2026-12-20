extends SceneTree
var main

func frame(label: String) -> void:
	await create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png("res://build/steam-test/screens/" + label + ".png")
	print(label, " ", img.get_size(), " ", err)

func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	await process_frame
	root.size = Vector2i(1920,1080)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin_kinsay()
	main._open_walk()
	await frame("01-hangzhou")
	main._show_city_menu()
	await frame("02-streets")
	main._on_site_chosen("ev-voyage-east6-1")
	await frame("03-choice")
	main._on_dialog_choice(0)
	await frame("04-lead")
	main._on_event_dismissed()
	await process_frame
	main._open_market()
	await frame("05-market")
	main._market_layer.visible = false
	main._close_city()
	await frame("06-road")
	main.queue_free()
	await process_frame
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin_zayton()
	await frame("07-arrival")
	main._on_dialog_choice(3)
	await process_frame
	main._on_event_dismissed()
	await frame("08-painter")
	main._on_dialog_choice(0)
	await process_frame
	main._on_event_dismissed()
	await frame("09-port")
	main._city_view._chart_btn.pressed.emit()
	await frame("10-docks")
	quit()
