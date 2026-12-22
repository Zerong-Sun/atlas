extends "res://tests/smoke_story_visit.gd"

const Links = preload("res://core/city/story_links.gd")


func walk() -> bool:
	main._open_city()
	await frames()
	click_at(main._city_view.street_button.get_global_rect().get_center())
	await frames()
	return main._street.visible


func read_case(id: String, answer: String, take: bool) -> bool:
	var panel = main._street
	_press(panel.controls,"link_"+id)
	await frames()
	if panel.pins.size() != 2:
		return false
	capture(id+"-notes")
	click_at(panel.pins[1].get_global_rect().get_center())
	await frames()
	panel.back.pressed.emit()
	if not main._load("auto") or not Links.seen(main.state,id,"right") or not await walk():
		return false
	_press(panel.controls,"link_"+id)
	_press(panel.controls,"link_left")
	await frames()
	capture(id+"-test")
	_press(panel.controls,"link_one")
	check(I18n.t("link."+id+".retry") in panel.speech.text,"tailored correction")
	_press(panel.controls,"link_"+answer)
	_press(panel.controls,"link_keep")
	_press(panel.controls,"rethink")
	check(not Links.done(main.state,id),"reconsider")
	_press(panel.controls,"link_carry" if take else "link_keep")
	var b := button(panel.controls,"work_action","link_confirm")
	if not b:
		return false
	b.pressed.emit()
	b.pressed.emit()
	await frames()
	_check_note("link."+id+(".carry" if take else ".keep"))
	capture(id+"-result")
	panel.back.pressed.emit()
	return main._load("auto")


func route() -> bool:
	if not await _story("east5") or not await walk():
		return false
	var panel = main._street
	_press(panel.controls,"place1")
	await frames()
	if not await read_case("basket","two",true):
		return false
	var row: Dictionary = main.state.notebook.back()
	var target: String = main._city_name("chinghianfu")
	for archive in [false,true]:
		var page := VBoxContainer.new()
		var item := row.duplicate()
		if archive:
			item.archive = true
		Journal._read(main,page,item)
		var link := page.get_children().any(func(n): return n is Button and target in n.text)
		check(link != archive,"only live notes track the pattern")
		page.free()
	await ride(ROADS.east5,"ship")
	if Links.phase(main.state,"basket") != "arrive" or not await walk():
		return false
	_press(panel.controls,"link_basket")
	_press(panel.controls,"link_arrive")
	_check_note("link.basket.arrive")
	panel.back.pressed.emit()
	if not main._load("auto") or not Links.done(main.state,"basket"):
		return false
	var hint := VBoxContainer.new()
	Journal._read(main,hint,main.state.notebook.back())
	var city: String = main._city_name("venice")
	check(hint.get_children().any(func(n): return n is Button and city in n.text),"next investigation in Venice")
	hint.free()
	# A distant second investigation is supplied as a fixture for the joint UI.
	main.state.flags["field.work.coast1.proof"] = true
	main.state.once_fired["ev-voyage-coast1-2b"] = true
	main.state.flags["visit.coast1.proved"] = true
	main.state.flags["field.visit.coast1.evidence_b"] = true
	main.state.flags["field.visit.coast1.sell"] = true
	if not await walk() or not await read_case("smudge","three",false):
		return false
	return Links.done(main.state,"smudge") and Links.available(main.state).is_empty()


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960,600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	I18n.load_lang("en" if alternate else "zh")
	Motion.reduce_motion = true
	check(await route(),"home, pattern delivery and distant encounter")
	check(I18n.missing_keys().is_empty(),"link translations")
	main.queue_free()
	await frames()
	print("LINK UI failures=",failures)
	quit(int(failures>0))
