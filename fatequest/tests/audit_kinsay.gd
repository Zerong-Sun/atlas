extends SceneTree
## Launch with node tools/test/run_isolated_godot.mjs --gui tests/audit_kinsay.gd
const DEST := "res://build/kinsay/"
var main
var walk
var start := Time.get_ticks_msec()
var errors := 0

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec()-start > 145000:
		quit(1)
	return false

func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit") or DisplayServer.get_name()=="headless":
		quit(1)
		return
	await process_frame
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await shot("desk")
	main._desk.get_node("OpeningLeaf/BeginKinsayButton").pressed.emit()
	await process_frame
	walk = main._walk
	await benchmark("day")
	await shot("start")
	walk._map()
	await shot("map")
	walk._close_panels()
	walk.street.restore({"x":1.15,"z":8.32,"yaw":.77})
	await physics_frame
	await process_frame
	walk._interact()
	await create_timer(.55).timeout
	await shot("meet")
	walk._close_panels()
	walk.street.restore({"x":5.15,"z":8.48,"yaw":.24})
	for i in 4: await physics_frame
	walk._interact()
	await create_timer(.72).timeout
	await shot("potter")
	walk._close_panels()
	walk.street.restore({"x":1,"y":1.51,"z":0,"yaw":.12})
	await shot("bridge")
	await step(-22.35,-8.2,"take_song")
	await step(-21.8,11,"hear")
	await step(-22.35,-8.2,"family")
	await create_timer(2.8).timeout
	walk.street.restore({"x":-21.4,"z":-9.62,"yaw":1.95,"pitch":.137})
	await shot("lake")
	walk.street.restore({"x":-3,"z":7.3,"yaw":-.94,"pitch":.161,"distance":4.85})
	await shot("dusk")
	await benchmark("dusk")
	walk.city_requested.emit()
	await shot("city")
	I18n.load_lang("en")
	root.content_scale_size = Vector2i(960,640)
	root.size = root.content_scale_size
	main._restyle_all()
	main._open_walk()
	walk._map()
	await shot("english")
	quit(1 if errors else 0)

func step(x: float,z: float,action: String) -> void:
	walk.street.restore({"x":x,"z":z})
	for i in 4: await physics_frame
	walk._interact()
	walk._choose(action)
	walk._close_panels()

func benchmark(period: String) -> void:
	for i in 36: await process_frame
	var begin := Time.get_ticks_msec()
	var start_yaw: float = walk.street.yaw
	for i in 96:
		walk.street.yaw = start_yaw+.35*sin(i*TAU/96)
		await process_frame
	walk.street.yaw = start_yaw
	print("KINSAY ",period," orbit: %.1f fps" % (96000.0/(Time.get_ticks_msec()-begin)))

func shot(id: String) -> void:
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(DEST)
	DirAccess.make_dir_recursive_absolute(path)
	var err := root.get_texture().get_image().save_png(path.path_join(id+".png"))
	if err != OK:
		errors += 1
	print("KINSAY capture ",id," ",err)
	await process_frame
