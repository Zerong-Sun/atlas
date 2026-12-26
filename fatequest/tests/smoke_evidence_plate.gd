extends "res://tests/smoke_scene_work.gd"


func _point(pos: Vector2, down: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.position = pos
	mb.global_position = pos
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	root.push_input(mb,true)


func _compare(line: String, arm: String, keyboard: bool) -> bool:
	var stem := "ev-voyage-"+line+"-"
	var id := stem+"3"+arm
	var key := Work.comparison_id(id)
	var state: WorldState = main.state
	for step in ["1","2"+arm]:
		var site: String = stem+step
		state.city = main.db.get_record(site).when.cities[0]
		if not main.events.choose(main.events.site(site,state),int(step=="1" and arm=="b"),state,main.rng).resolved:
			return false
	check(not Work.examine(main.db,state,main.executor,id,0),"wrong town")
	state.city = main.db.get_record(id).when.cities[0]
	var other := stem + ("3b" if arm == "a" else "3a")
	check(not Work.examine(main.db,state,main.executor,other,0),"opposite branch")
	var skipped := state.duplicate_state()
	check(main.events.choose(main.events.site(id,skipped),0,skipped,main.rng).resolved,"optional")
	check(not skipped.flags.has("field."+key),"no invented note")
	main._open_city()
	main._on_site_chosen(id)
	await frames()
	var panel = main._dialog.comparison
	if not panel.is_visible_in_tree():
		return false
	if panel.get_parent() == main._dialog._page:
		main._dialog._scroll.ensure_control_visible(panel)
		await frames()
	check(root.get_visible_rect().encloses(panel.board.get_global_rect()),"art inside window "+id)
	check(not panel.board.get_global_rect().intersects(main._dialog._choices.get_global_rect()),"choices clear")
	capture("detail-"+line+arm+"-"+I18n.lang())
	var before := state.jdn
	var first := 1 if keyboard or (line=="coast8" and arm=="b") else 0
	var start: Vector2 = panel.board.global_position+panel.point(first)
	var end: Vector2 = panel.board.global_position+panel.point(1-first)
	if keyboard:
		panel.board.grab_focus()
		for code in [KEY_RIGHT,KEY_LEFT]:
			var keypress := InputEventKey.new()
			keypress.keycode = code
			keypress.pressed = true
			root.push_input(keypress,true)
	else:
		_point(start,true)
		var partial: WorldState = SaveGame.deserialize(SaveGame.read("auto")).state
		check(partial.flags.has(key+str(first)) and not partial.flags.has("field."+key),"partial save")
		if line == "east5" and arm == "b":
			_point(start,false)
			main._on_event_dismissed()
			check(main._load("auto"),"load partial observation")
			await frames()
			state = main.state
			main._on_site_chosen(id)
			await frames()
			panel = main._dialog.comparison
			check(panel.seen[first] and not panel.done, "restore first detail only")
			start = panel.board.global_position+panel.point(first)
			end = panel.board.global_position+panel.point(1-first)
			_point(start,true)
		var move := InputEventMouseMotion.new()
		move.position = end
		move.global_position = end
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(move,true)
		await process_frame
		capture("move-"+line+arm)
		_point(end,false)
	await frames()
	check(panel.done and state.jdn==before and not EventMachine.played(state,id),"compared without advancing "+id)
	check(not Work.examine(main.db,state,main.executor,id,1),"ignore duplicate")
	_check_note(key)
	var record := preload("res://game/ui/journey_notebook.gd").field_text(key,"body")
	check(I18n.t(key+".0") in record and I18n.t(key+".1") in record, "both observations can be reread")
	check(panel.caption.text.contains(I18n.t("ui.field."+key+".body")), "response shown")
	if panel.get_parent() != main._dialog._page:
		check(root.get_visible_rect().encloses(panel.get_global_rect()), "caption inside window")
	elif panel.get_parent() == main._dialog._page:
		main._dialog._scroll.ensure_control_visible(panel.caption)
		await frames()
		check(main._dialog._scroll.get_global_rect().encloses(panel.caption.get_global_rect()), "caption reachable")
	capture("found-"+line+arm+"-"+I18n.lang())
	main._dialog._numbers[0].pressed.emit()
	await frames()
	check(not panel.visible and main._dialog.is_result_page(),"result closes comparison")
	main._on_event_dismissed()
	var fourth := stem+"4"+arm
	state.city = main.db.get_record(fourth).when.cities[0]
	main._show_event(main.events.site(fourth,state))
	await frames()
	check(I18n.t(key+".echo") in main._dialog._field_context.text,"earned echo")
	main._on_event_dismissed()
	return true


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	check(not Notebook.valid_field("compare.east5.c"),"no invented branch")
	for line in Four.STARTERS:
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await frames()
		main._begin(Four.candidate(main.db,Rng.new("comparison"),line))
		await drain()
		await frames()
		var source: WorldState = main.state.duplicate_state()
		for lang in ["zh","en"]:
			I18n.load_lang(lang)
			var keyboard: bool = lang=="en"
			Motion.reduce_motion = keyboard
			root.size = Vector2i(960,600) if keyboard else Vector2i(1280,720)
			root.content_scale_size = Vector2i(780,620) if keyboard and line=="coast1" else Vector2i(1280,720)
			UiScale.high_contrast = keyboard and line=="coast9"
			UiScale.step = UiScale.Size.LARGE if keyboard and line=="east5" else UiScale.Size.NORMAL
			await frames()
			for arm in ["a","b"]:
				main.state = source.duplicate_state()
				if not await _compare(line,arm,keyboard):
					check(false,"incomplete "+line+arm+lang)
		main.queue_free()
		await frames()
	print("EVIDENCE failures ",failures)
	quit(1 if failures else 0)
