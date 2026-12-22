extends "res://tests/smoke_exploration.gd"

## Run with --gui to save the real play area for each supported activity.
const Trial = preload("res://core/minigames/city_trial.gd")
const Art = preload("res://game/ui/lesson_art.gd")
var count := 0
var proof := Image.create(1300, 7*151, false, Image.FORMAT_RGB8)


func audit(label: String, layer: Control, board: Control, expected: Texture2D) -> void:
	await frames()
	var room := layer.get_node("RoomPainting") as TextureRect
	var surface := board.get_node("PaintedGround") as TextureRect
	check(room.is_visible_in_tree() and room.texture != null, label + " painted room")
	check(surface.is_visible_in_tree() and surface.texture != null, label + " painted board")
	check(room.texture == expected and surface.texture == expected, label + " location and board match")
	check(room.size.is_equal_approx(layer.size) and surface.size.is_equal_approx(board.size), label + " full coverage")
	check(room.mouse_filter == Control.MOUSE_FILTER_IGNORE and surface.mouse_filter == Control.MOUSE_FILTER_IGNORE, label + " pass input")
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		var image := root.get_texture().get_image()
		image.save_png("/tmp/fq-surface-"+label+".png")
		image.convert(Image.FORMAT_RGB8)
		image.resize(258,149)
		proof.blit_rect(image,Rect2i(0,0,258,149),Vector2i(count%5*260,count/5*151))
	count += 1


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(1280,740)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	main._begin(main.db.get_record("merchant"))
	await drain()
	Motion.reduce_motion = true
	I18n.load_lang("zh")
	var table = main._city_table
	for city in ["venice","zayton","ormus","kinsay"] + Trial.JOBS.keys():
		main.state.city = city
		main._open_city()
		main._city_view._game_btn.pressed.emit()
		var job := count >= 4
		if job:
			table._job_menu()
			table._job_begin(0)
		elif city == "kinsay":
			table._quay()
		else:
			table._start("practice")
		var path := "res://assets/art/city-%s-entry.webp" % city
		if city in table.PLATES:
			path = "res://assets/art/scene-%s.webp" % table.PLATES[city]
		await audit(("job-" if job else "game-")+city,table,table.board,load(path))
		table.reset_session()
	for method in main.divination_catalog.methods():
		main._practice_annex_method(method)
		var lesson = main._lesson_ui._challenge_view
		await audit(method,main._lesson_layer,lesson._board,Art.scene(lesson.engine.config))
	if DisplayServer.get_name() != "headless":
		proof.save_jpg("/tmp/fq-surfaces.jpg")
	check(count == 34, "coverage")
	print("SURFACES ", count, " failures ", failures)
	quit(1 if failures else 0)
