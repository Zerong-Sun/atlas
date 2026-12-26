extends SceneTree
## Run with tools/test/run_isolated_godot.mjs. No real saves are touched.
const Stories = preload("res://core/city/kinsay_stories.gd")
var main
var walk
var street
var failures := 0
var checks := 0
var start := Time.get_ticks_msec()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec()-start > 90000:
		printerr("KINSAY: watchdog")
		quit(1)
	return false

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Run through tools/test/run_isolated_godot.mjs")
		quit(1)
		return
	await process_frame
	OS.set_environment("FQ_3D", "1")
	main = load("res://game/screens/main.tscn").instantiate()
	preload("res://tests/story_ui_driver.gd").unlocked_desk()
	root.add_child(main)
	await process_frame
	await process_frame
	main._desk.get_node("OpeningLeaf/BeginKinsayButton").pressed.emit()
	await process_frame
	preload("res://tests/story_ui_driver.gd").depart(main)
	await process_frame
	main._city_view._walk_btn.pressed.emit()
	await process_frame
	walk = main._walk
	street = walk.street
	_check(main.state.city == "kinsay" and main.clock.year()==1292 and walk.is_visible_in_tree(),
		"Direct cartographer opening enters the actual 3D district")
	_check(main.state.character.archetype_id == "cartographer" and main.state.coins==10000,
		"Uses the campaign's starting inventory")
	_check(not main._dialog_layer.visible and not main.state.once_fired.has("ev-kinsay-entry"),
		"Approaching the quay owns the entry event")
	_check(await _movement(), "Completed physical traversal")
	_check(await _stories(), "Completed conversation and persistence tests")
	_check(_branches(), "Completed alternate routes")
	_check(I18n.missing_keys().is_empty(),str(I18n.missing_keys()))
	print("KINSAY: %d checks, %d failures" % [checks,failures])
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code)
	_key(code,false)

func _movement() -> bool:
	street.restore({"x":1.15,"z":8.32,"yaw":0.0})
	for tick in 4: await physics_frame
	_check(street.nearest == "ming", "Check camera controls in interaction range")
	_key(KEY_E)
	for tick in 5: await physics_frame
	_key(KEY_E,false)
	var turned: float = street.yaw
	_check(turned < -.03 and not walk.dialogue.visible, "E turns right without starting dialogue")
	_key(KEY_Q)
	for tick in 5: await physics_frame
	_key(KEY_Q,false)
	_check(street.yaw > turned+.03, "Q turns left")
	_tap(KEY_M)
	await process_frame
	_check(walk.journal.visible and not street.can_move,"Map pauses walking")
	_tap(KEY_M)
	await process_frame
	_check(not walk.journal.visible,"Map closes")
	Engine.time_scale = 4
	for x in [1.,-17.,20.,8.]:
		street.restore({"x":x,"z":7.8,"yaw":0.})
		await physics_frame
		_key(KEY_W)
		var top := 0.0
		for tick in 300:
			await physics_frame
			top = maxf(top,street.body.position.y)
			if street.body.position.z < -6.5:
				break
		_key(KEY_W,false)
		var at: Vector3 = street.body.position
		if x == 8.:
			_check(at.z>=4.45 and at.z<5.4,"Quay stops player at water, got "+str(at))
		else:
			_check(at.z < -6.45 and top > .46,"Cross bridge at %s, got %s height %s"%[x,at,top])
	Engine.time_scale = 1
	return true

func _approach(id: String, offset: Vector3) -> void:
	var p: Vector3 = street.LOCATIONS[id]+offset
	street.restore({"x":p.x,"z":p.z})
	for tick in 4: await physics_frame
	_check(street.nearest==id,"Expected %s, got %s at %s"%[id,street.nearest,street.body.position])
	_tap(KEY_F)
	await process_frame
	_check(walk.dialogue.visible and street.talking==id,"Dialogue for "+id)

func _step(id: String, offset: Vector3, choice := 1) -> void:
	await _approach(id,offset)
	_tap(KEY_1+choice-1)
	await process_frame
	var doc := SaveGame.read(main._active_slot)
	_check(not doc.is_empty() and doc.state.flags == main.state.flags and walk.notice_left <= 0,
		"Autosave includes this exact choice at "+id)
	_check(walk.dialogue.visible and walk.buttons.size()==1,"One result page at "+id)
	_tap(KEY_ESCAPE)
	await process_frame
	_check(not walk.dialogue.visible,"Dismissed "+id)

func _stories() -> bool:
	await _step("ming",Vector3(1.3,0,.6))
	_check(Stories.stage(main.state,"bridge")==1,"Bridge clue recorded")
	await _step("rope",Vector3(0,0,1.4))
	var saved: Vector3 = street.body.position
	_check(main._save(main._active_slot),"Manual save")
	await _step("ming",Vector3(1.3,0,.6))
	_check(main.state.revealed.has("rt-kinsay-suju") and street.district.rail_marker.visible,
		"Carved tide mark unlocks road and changes the bridge")
	_check(SaveGame.restore_backup(main._active_slot) and main._load(main._active_slot),"Restore previous clue")
	await process_frame
	main._city_view._walk_btn.pressed.emit()
	await process_frame
	_check(street.body.position.distance_to(saved)<.1 and Stories.stage(main.state,"bridge")==2 and
		not street.district.rail_marker.visible,"Position and uncommitted branch restored")
	await _step("ming",Vector3(1.3,0,.6),2)
	_check(main.state.coins==10300 and not main.state.revealed.has("rt-kinsay-suju"),"Paid repair replaces road")
	_check(Stories.resolve(main.state,"ming","smooth").is_empty(),"No double payment")
	await _step("qiao",Vector3(0,0,1.31))
	await _step("mat",Vector3(1.9,0,0))
	_check(not street.district.drying.visible,"The pepper was removed")
	await _step("qiao",Vector3(0,0,1.31))
	_check(main.state.reputation("city","kinsay")==1,"Sorted bags earn a local reputation")
	await _step("lan",Vector3(1.35,0,-.81))
	await _step("bell",Vector3(1.2,0,0))
	await _step("lan",Vector3(1.35,0,-.81))
	_check(street.district.evening and Stories.stage(main.state,"song")==3,"Dusk and music unlocked")
	_check(main._load(main._active_slot),"Load automatic save")
	await process_frame
	main._city_view._walk_btn.pressed.emit()
	await process_frame
	_check(street.district.evening and main.state.flags.has("kinsay.family"),"Lake lights persist")
	_tap(KEY_M)
	await process_frame
	walk.notes.get_child(-1).pressed.emit()
	_check(not street.district.evening and not walk.journal.visible,"Return to daylight")
	_check(not SaveGame.read(main._active_slot).state.flags.has("kinsay.lit"),"Lighting preference saved")
	await _approach("potter",Vector3(1.35,0,1.2))
	_tap(KEY_1)
	await process_frame
	_check(main._dialog_layer.visible and main._current_event.id=="ev-kinsay-entry","Native event accessible")
	main._on_event_dismissed()
	await process_frame
	if walk.visible:
		_tap(KEY_ESCAPE)
	await process_frame
	_check(not walk.visible and main._city_view.visible,"Escape returns to city services")
	main._city_view._walk_btn.pressed.emit()
	await process_frame
	_check(walk.visible,"Re-enter on foot")
	main._close_city()
	await process_frame
	_check(not walk.is_visible_in_tree() and main._map.visible,"Return to route map")
	return true

func _branches() -> bool:
	var world := WorldState.new()
	world.city="kinsay"
	var exec := EffectExecutor.new()
	_check(Stories.resolve(world,"bell","hear").is_empty(),"Cannot skip a lead")
	for pair in [["qiao","take_pepper"],["mat","weigh"],["qiao","confirm"],
			["lan","take_song"],["bell","hear"],["lan","boats"]]:
		var result := Stories.resolve(world,pair[0],pair[1])
		_check(not result.is_empty(),pair[1])
		exec.execute(world,result.effects)
	_check(world.coins==200 and world.flags.has("kinsay.boats"),"Alternate trade and music outcomes")
	return true
