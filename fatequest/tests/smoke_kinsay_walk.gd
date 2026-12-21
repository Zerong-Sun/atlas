extends SceneTree
## Run with tools/test/run_isolated_godot.mjs. No real saves are touched.
const Stories = preload("res://core/city/kinsay_stories.gd")
var main
var walk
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
	main = load("res://game/screens/main.tscn").instantiate()
	preload("res://tests/story_ui_driver.gd").unlocked_desk()
	root.add_child(main)
	await process_frame
	await process_frame
	main._desk.get_node("OpeningLeaf/BeginKinsayButton").pressed.emit()
	preload("res://tests/story_ui_driver.gd").depart(main)
	await process_frame
	_check(main._city_view._figures.is_visible_in_tree(), "City stories come first")
	main._city_view._walk_btn.pressed.emit()
	await process_frame
	walk = main._walk
	_check(main.state.city == "kinsay" and main.clock.year()==1292 and walk.is_visible_in_tree(),
		"Direct cartographer opening opens the illustrated notes")
	_check(main.state.character.archetype_id == "cartographer" and main.state.coins==10000,
		"Uses the campaign's starting inventory")
	_check(not main._dialog_layer.visible and not main.state.once_fired.has("ev-kinsay-entry"),
		"Xiu offers the entry event")
	_check(walk.stops.get_child_count()==12 and walk.backdrop.texture!=null,"All stops and backdrop")
	walk.notes.get_child(2).pressed.emit()
	_check(walk.talking=="ming","Click a lead")
	_tap(KEY_ESCAPE)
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

func _approach(id: String) -> void:
	walk.stops.get_node(id).pressed.emit()
	await process_frame
	_check(walk.dialogue.visible and walk.talking==id,"Dialogue for "+id)

func _step(id: String, choice := 1) -> void:
	await _approach(id)
	_tap(KEY_1+choice-1)
	await process_frame
	var doc := SaveGame.read(main._active_slot)
	_check(not doc.is_empty() and doc.state.flags == main.state.flags and not walk.notice.visible,
		"Autosave includes this exact choice at "+id)
	_check(walk.dialogue.visible and walk.buttons.size()==1,"One result page at "+id)
	_tap(KEY_ESCAPE)
	await process_frame
	_check(not walk.dialogue.visible,"Dismissed "+id)

func _stories() -> bool:
	await _step("ming")
	_check(Stories.stage(main.state,"bridge")==1,"Bridge clue recorded")
	await _step("rope")
	_check(main._save(main._active_slot),"Manual save")
	await _step("ming")
	_check(main.state.revealed.has("rt-kinsay-suju"),
		"Carved tide mark unlocks road")
	_check(SaveGame.restore_backup(main._active_slot) and main._load(main._active_slot),"Restore previous clue")
	await process_frame
	main._city_view._walk_btn.pressed.emit()
	_check(Stories.stage(main.state,"bridge")==2,"Uncommitted branch restored")
	await _step("ming",2)
	_check(main.state.coins==10300 and not main.state.revealed.has("rt-kinsay-suju"),"Paid repair replaces road")
	_check(Stories.resolve(main.state,"ming","smooth").is_empty(),"No double payment")
	await _step("qiao")
	await _step("mat")
	_check(main.state.flags.has("kinsay.sort"),"The pepper was removed")
	await _step("qiao")
	_check(main.state.reputation("city","kinsay")==1,"Sorted bags earn a local reputation")
	await _step("lan")
	await _step("bell")
	await _step("lan")
	_check(main.state.flags.has("kinsay.lit") and Stories.stage(main.state,"song")==3,"Dusk and music unlocked")
	_check(main._load(main._active_slot),"Load automatic save")
	await process_frame
	_check(main.state.flags.has("kinsay.lit") and main.state.flags.has("kinsay.family"),"Lake lights persist")
	main._city_view._walk_btn.pressed.emit()
	await process_frame
	walk.notes.get_child(-2).pressed.emit()
	_check(not main.state.flags.has("kinsay.lit"),"Return to daylight")
	_check(not SaveGame.read(main._active_slot).state.flags.has("kinsay.lit"),"Lighting preference saved")
	await _approach("potter")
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
	_check(walk.visible,"Reopen field notes")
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
