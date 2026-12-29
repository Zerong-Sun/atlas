extends "res://tests/smoke_exploration.gd"

func capture(id: String) -> void:
	await frames()
	if DisplayServer.get_name() != "headless":
		await create_timer(.65).timeout
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/melibar"))
		root.get_texture().get_image().save_png("res://build/melibar/"+id+".png")

func tap(code: Key) -> void:
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await frames()
	e.pressed=false
	Input.parse_input_event(e)
	await frames()

func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(2)
		return
	main=load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion=true
	I18n.load_lang("zh")
	var traveller: Dictionary=main.db.get_record("cartographer").duplicate(true)
	traveller.start="melibar"
	main._begin(traveller)
	await drain()
	await capture("city")
	var button: Button=main._city_view._walk_btn
	check(button.is_visible_in_tree(),"walk entry")
	button.pressed.emit()
	await frames()
	var walk=main._melibar
	if not is_instance_valid(walk) or not is_instance_valid(walk.port):
		printerr("No port")
		quit(1)
		return
	var port=walk.port
	print("TASKS ",walk.tasks)
	for i in 140:
		await process_frame
		if port.pending.is_empty():break
	port.test_roads()
	await capture("street")
	var x=port.pos.x
	var key=InputEventKey.new()
	key.physical_keycode=KEY_W
	key.pressed=true
	Input.parse_input_event(key)
	for i in 12:await process_frame
	key.pressed=false
	Input.parse_input_event(key)
	check(port.pos.x<x,"player moves")
	await tap(KEY_2)
	check(port.mode==1,"first person")
	await tap(KEY_M)
	check(port.menu.visible,"map open")
	await tap(KEY_ESCAPE)
	check(not port.menu.visible,"map closed")
	await tap(KEY_J)
	check(walk.list.visible,"story list")
	await capture("stories")
	check(walk.tasks.has("ev-melibar-a"),"quay unlocked")
	check(not walk.tasks.has("ev-voyage-south3-2b"),"later voyage locked")
	var choice = walk.list.get_child(0).get_child(1)
	var mouse = InputEventMouseButton.new()
	mouse.position = choice.get_global_rect().get_center() * walk.size / Vector2(1280,800) + walk.global_position
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	await frames()
	mouse.pressed = false
	root.push_input(mouse,true)
	await frames()
	check(not walk.list.visible, "click mapped story")
	await capture("quay")
	check(walk.distance("ev-melibar-a")<1,"at quay")
	if not walk.list.visible:
		await tap(KEY_SPACE)
	else:
		quit(1)
		return
	await capture("story")
	check(main._dialog_layer.visible and main._current_event.id=="ev-melibar-a","real story")
	await drain()
	await frames()
	check(main._city_view.visible,"back to city")
	button.pressed.emit()
	await frames()
	walk=main._melibar
	check(not walk.tasks.has("ev-melibar-a"),"completed story stays finished")
	walk.track("market")
	walk.activate()
	await frames()
	check(main._market_layer.visible,"market")
	print("MELIBAR FAILURES ",failures)
	quit(1 if failures else 0)
