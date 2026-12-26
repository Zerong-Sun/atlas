extends "res://tests/smoke_street.gd"

const Visit = preload("res://core/city/story_visit.gd")
const Trail = preload("res://core/city/wayside.gd")


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960,600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang("en" if OS.get_environment("FQ_DEPTH_EN")=="1" else "zh")
	main._begin(Four.candidate(main.db,Rng.new("depth"),"east5"))
	await drain()
	await _enter_town()
	await test_street()
	main._street.back.pressed.emit()
	check(main._load("auto") and Trail.has(main.state,"bequeath"),"autosave after page")
	await frames()
	await test_milan()
	main._street.back.pressed.emit()
	check(main._load("auto") and Market.Freight.active(main.state).has("fitting_due"),"autosaved quote")
	await frames()
	print("DEPTH UI failures=",failures)
	quit(int(failures>0))


func test_street() -> void:
	var panel = main._street
	_press(panel.controls,"trail_tracks")
	var b := button(panel.controls,"work_action","trail_do_walk")
	if not b:
		return
	b.pressed.emit()
	b.pressed.emit()
	await frames()
	check(Trail.has(main.state,"ruts") and panel.instruction.text.length()>0,"found ramp")
	if not Trail.low(main.state.jdn):
		_press(panel.controls,"trail_do_wait")
	check(main.clock.date.jdn==main.state.jdn,"clock after waiting")
	_press(panel.controls,"trail_do_tell")
	_press(panel.controls,"street")
	_press(panel.controls,"place1")
	_press(panel.controls,"place0")
	_press(panel.controls,"trail_scout")
	await frames()
	var option: Button = panel.controls.get_child(0)
	check(option.text.length()>0 and option.get_meta("work_action","").begins_with("trail_do_"),"road offers")
	option.pressed.emit()
	_press(panel.controls,"street")
	_press(panel.controls,"trail_pass_on")
	_press(panel.controls,"trail_do_bequeath")
	check(Trail.Help.question(main.state)=="caiju","chose home")
	check(panel.panel.get_global_rect().end.x <= panel.get_viewport_rect().end.x+1,"fits width")


func test_milan() -> void:
	var s: WorldState = main.state
	s.city = "milan"
	s.coins = 30000
	s.cargo_slots = 5
	s.revealed["rt-milan-genoa"] = 1
	s.flags["field.work.coast1.proof"] = true
	s.once_fired["ev-voyage-coast1-2a"] = true
	var panel = main._street
	panel.explore(main.db,s,main.executor,"")
	for key in ["story_visit","visit_near","visit_far","visit_one","trial","ink"]:
		_press(panel.controls,key)
	await frames()
	check(I18n.t("depth.retry") in panel.instruction.text,"retry")
	check(I18n.t("depth.yes") in panel.speech.text,"preview")
	var day := s.jdn
	for key in ["hand","rethink","trial","tailor"]:
		_press(panel.controls,key)
	check(s.jdn==day,"cancel leaves time unchanged")
	var confirm := button(panel.controls,"work_action","visit_fit")
	if confirm:
		confirm.pressed.emit()
		confirm.pressed.emit()
	check(s.jdn==day+1 and s.goods.get("glass-bead",0)==1,"one sleeve")
	check(panel.title.text == I18n.t("ui.field.visit.coast1.fitted.title"),"receipt")
