extends "res://tests/smoke_scene_work.gd"

const Visit = preload("res://core/city/story_visit.gd")
const Journal = preload("res://game/ui/journey_notebook.gd")
const ROADS := {"east5":"rt-caiju-chinghianfu","coast1":"rt-venice-milan",
	"coast8":"rt-malindi-mombasa","coast9":"rt-goa-honnavar"}
const END := {"east5":"notice","coast1":"ship","coast9":"seal","coast8":"crew"}


var alternate := OS.get_environment("FQ_VISIT_ALT") == "1"


func _street() -> bool:
	main._open_city()
	await frames()
	var panel = main._street
	click_at(main._city_view.street_button.get_global_rect().get_center())
	await frames()
	var entry := button(panel.controls,"work_action","story_visit")
	if not entry or not panel.visible:
		return false
	click_at(entry.get_global_rect().get_center())
	await frames()
	return not panel._line_id.is_empty()


func _story(line: String) -> bool:
	main._begin(Four.candidate(main.db,Rng.new("street-visit"),line))
	await drain()
	var prefix := "ev-voyage-"+line+"-"
	var id := prefix+"1"
	var arm := "b" if line in ["coast8","coast1"] else "a"
	if alternate:
		arm = "a" if arm == "b" else "b"
	var mode := "ship" if line == "east5" else "foot"
	main._open_city()
	main._on_site_chosen(id)
	await frames()
	var start := button(main._dialog._work_box,"scene_work",id)
	if not start:
		return false
	start.pressed.emit()
	var w = main._scene_work
	w.pins[0].pressed.emit()
	w.pins[1].pressed.emit()
	_press(w.controls,"try")
	if line in ["coast1","coast8"]:
		_press(w.controls,"move")
	if line == "coast1":
		_press(w.controls,"flip")
		_press(w.controls,"pick0")
	else:
		_press(w.frame,{"east5":"pick2","coast8":"pick1","coast9":"pick3"}[line])
	w.back.pressed.emit()
	main._on_dialog_choice(0 if arm == "a" else 1)
	await drain()
	await ride(ROADS[line],mode)
	if main.state.city != Visit.TOWNS[line]:
		return false
	id = prefix+"2"+arm
	main._open_city()
	main._on_site_chosen(id)
	await frames()
	var use := button(main._dialog._work_box,"scene_work",id)
	if not use:
		return false
	use.pressed.emit()
	await frames()
	main._on_dialog_choice(0)
	await drain()
	if Visit.here(main.state) != line or not await _street():
		return false
	var panel = main._street
	capture(line+"-question")
	if line == "coast9":
		var job := "visit_keeper" if alternate else "visit_solo"
		_press(panel.controls,job)
		_press(panel.controls,job)
		_press(panel.controls,"continue")
		check(main.clock.date.jdn == main.state.jdn,"clock after watching the hatch")
	click_at(panel.pins[1].get_global_rect().get_center())
	await frames()
	panel.back.pressed.emit()
	if not main._load("auto") or not await _street():
		return false
	check(Visit.inspected(main.state,line,"far"),"evidence saved "+line)
	click_at(panel.pins[0].get_global_rect().get_center())
	await frames()
	capture(line+"-evidence")
	_press(panel.frame,"review")
	check(panel.title.text == I18n.t("ui.field.work."+line+".proof.title"),"review original evidence")
	_press(panel.controls,"resume")
	var wrong := "two" if Visit.answer(main.state,line) == "one" else "one"
	_press(panel.controls,"visit_"+wrong)
	check(Visit.phase(main.state,line) == "judge" and I18n.t("visit."+line+"."+arm+".wrong") in panel.speech.text,"tailored retry")
	for i in (3 if line == "coast8" else 1):
		_press(panel.controls,"visit_"+Visit.answer(main.state,line))
	await frames()
	capture(line+"-terms")
	var selected: String = {"east5":"copy","coast1":"sample","coast8":"pilot","coast9":"witness"}[line] if alternate else END[line]
	var action := "visit_"+selected
	_press(panel.controls,action)
	_press(panel.controls,"rethink")
	check(Visit.outcome(main.state,line).is_empty(),"no effect before confirmation")
	_press(panel.controls,action)
	var confirm := button(panel.controls,"work_action",action)
	if not confirm:
		return false
	confirm.pressed.emit()
	confirm.pressed.emit()
	await frames()
	capture(line+"-receipt")
	panel.back.pressed.emit()
	if not main._load("auto") or Visit.outcome(main.state,line) != selected:
		return false
	if selected == "sample":
		if not await _street():
			return false
		var day: int = main.state.jdn
		var coins: int = main.state.coins
		_press(panel.controls,"visit_wait")
		_press(panel.controls,"visit_wait")
		_press(panel.controls,"visit_paid")
		check(main.clock.date.jdn == day+2 and main.state.coins == coins+100,"sample paid after two days")
		panel.back.pressed.emit()
		if not main._load("auto"):
			return false
		selected = "paid"
	var page := VBoxContainer.new()
	var note := "visit."+line+"."+selected
	var notes: Array = main.state.notebook.filter(func(r): return r.id == note)
	if notes.size() != 1:
		page.free()
		return false
	Journal._read(main,page,notes[0])
	var target: String = main._city_name(Visit.destination(main.state,line))
	check(page.get_children().any(func(n): return n is Button and target in n.text),"return direction "+line)
	page.free()
	if selected == "ship":
		var deal := Market.Freight.active(main.state)
		if not deal.get("sample",false):
			return false
		await ride(deal.route,deal.mode)
		main._open_market()
		await frames()
		var hand := button(main._market_view._freight,"trade_action","deliver")
		if not hand:
			return false
		hand.pressed.emit()
		await frames()
		return main._load("auto") and Visit.outcome(main.state,line) == "delivered"
	await ride(ROADS[line],mode)
	if Visit.here(main.state) != line or not await _street():
		return false
	_press(panel.controls,"visit_home")
	await frames()
	capture(line+"-after")
	panel.back.pressed.emit()
	return main._load("auto") and Visit.destination(main.state,line).is_empty()


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960,600)
	for line in Four.STARTERS:
		elapsed = 0
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await frames()
		I18n.load_lang("en" if alternate else "zh")
		Motion.reduce_motion = true
		check(await _story(line),"street story "+line)
		main.queue_free()
		await frames()
	check(I18n.missing_keys().is_empty(),"story translations")
	print("STREET STORIES failures=",failures)
	quit(int(failures>0))
