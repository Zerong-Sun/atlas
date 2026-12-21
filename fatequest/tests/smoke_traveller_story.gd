extends "res://tests/smoke_p1_exploration.gd"

const Story = preload("res://core/life/traveller_story.gd")


func hit(id: String) -> bool:
	for node in main._bag.list.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.get_meta("family", "") == id and not node.disabled:
			node.grab_focus()
			node.pressed.emit()
			return true
	return false


func play(lang: String) -> bool:
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang(lang)
	main._begin(main.db.get_record("cartographer"))
	await frames()
	main._open_bag()
	await frames()
	check(not hit("open") and not hit("send"), "sealed opening")
	main._bag.layer.hide()
	for i in 2:
		var shift := CityLife.day_quote(main.state, 1)
		main.executor.execute(main.state, [{"op":"day_work", "value":shift, "reason":"short-shift"}])
	main._refresh_hud()
	main._open_bag()
	await frames()
	check(hit("open"), "open personal journal")
	await frames()
	(main._bag.list.get_parent() as ScrollContainer).scroll_vertical = 0
	await snapshot(lang + "-family")
	var before: int = main.state.coins
	check(hit("send"), "send a letter")
	await frames()
	check(main.state.coins == before - 50 and Story.decision(main.state) == "send", "postage paid once")
	main._bag.layer.hide()
	check(main._load("auto"), "automatic checkpoint")
	await frames()
	check(Story.decision(main.state) == "send", "letter restored")
	main.executor.execute(main.state, [{"op":"days", "value":14, "reason":"wait"}])
	main._refresh_hud()
	main._open_bag()
	await frames()
	check(hit("open") and hit("reply"), "received reply")
	await frames()
	main._open_notebook()
	await frames()
	check(main.state.notebook.any(func(row): return row.id == "journey.family.reply"), "reply in notebook")
	check(I18n.missing_keys().is_empty(), "translated pages " + str(I18n.missing_keys()))
	main.queue_free()
	await frames()
	return true


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	for lang in ["zh", "en"]:
		check(await play(lang), "family life " + lang)
	print("TRAVELLER_UI failures=", failures)
	quit(int(failures > 0))
