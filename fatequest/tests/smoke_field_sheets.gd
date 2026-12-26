extends "res://tests/smoke_evidence_plate.gd"

func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	main._begin(Four.candidate(main.db,Rng.new("sheets"),"east5"))
	await drain()
	await frames()
	var source: WorldState = main.state.duplicate_state()
	root.size = Vector2i(1280,720)
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		Motion.reduce_motion = lang=="en"
		for name in ["inner7b","inner1b","west4a","coast11b","south4a","east3a","coast2b","inner5a"]:
			main.state = source.duplicate_state()
			if not await _compare(name.left(-1),name.right(1),lang=="en"):
				check(false,"incomplete "+name+lang)
	I18n.load_lang("zh")
	Motion.reduce_motion = false
	main.state = source.duplicate_state()
	for id in ["ev-thread-caiju","ev-thread-caiju-return"]:
		main._show_event(main.events.site(id,main.state))
		await frames()
		if id.ends_with("return"):
			var panel = main._dialog.comparison
			check(panel.visible,"rice")
			capture("rice")
			_point(panel.board.global_position+panel.point(0),true)
			_point(panel.board.global_position+panel.point(1),false)
			await create_timer(.42).timeout
			check(panel.done,"rice move")
			capture("rice-after")
		main._dialog._numbers[0].pressed.emit()
		await frames()
		main._on_event_dismissed()
	main.state = source.duplicate_state()
	main.events.choose(main.events.site(Four.opening("east5"),main.state),1,main.state,main.rng)
	main.state.city = "chinghianfu"
	main._show_event(main.events.site(Four.DOCK,main.state))
	await frames()
	capture("ferry")
	var replay := button(main._dialog._work_box,"scene_work",Four.DOCK)
	check(replay!=null,"can repeat locally")
	if replay:
		replay.pressed.emit()
		await frames()
		var bench = main._scene_work
		check(bench.visible and bench.sketch.visible,"local bench")
		_press(bench.frame,"pick2")
		await frames()
		check(main.state.flags.get("field.work.east5.local",false),"local source")
		capture("local")
		bench.close()
	main._dialog_layer.hide()
	for town in ["caiju","kinsay","cacanfu"]:
		main.state = source.duplicate_state()
		main.state.city = town
		main._open_city()
		await frames()
		var street_id := "ev-thread-"+str(town)+"-view"
		var card := button(main._city_view._figures,"event_id",street_id)
		check(card != null and card.toggle_mode,"street "+town)
		if not card:
			continue
		var before: String = main._city_view.preferred
		for expand in [true,false,true]:
			card.button_pressed = expand
			await frames()
		check(card.accessibility_name.contains(I18n.t(main.db.get_record(street_id).body)),"read "+town)
		check(not main._dialog_layer.visible and main._city_view.preferred == before,"stay "+town)
		check(main.state.notebook.filter(func(row): return row.kind == "event" and row.id == street_id).size() == 1,"record once "+town)
		capture("street-"+town)
	main.state = source.duplicate_state()
	main.state.city = "goa"
	main.state.active_event = "ev-road-13"
	main._show_event(main.db.get_record("ev-road-13"))
	await frames()
	var tide = main._dialog.comparison
	capture("stones")
	_point(tide.board.global_position+tide.point(0),true)
	_point(tide.board.global_position+tide.point(1),false)
	await create_timer(2.1).timeout
	check(tide.done, "stone tide")
	capture("stones-after")
	main.state = source.duplicate_state()
	var mail := preload("res://core/narrative/letters.gd").page("ev-mail:private:hawk")
	main._show_event(mail)
	await frames()
	capture("mail")
	main._present_result(mail.choices[1].resultText,mail,1)
	await frames()
	capture("mail-give")
	main.queue_free()
	await frames()
	print("NEW WINDOWS failures ",failures)
	quit(int(failures>0))
