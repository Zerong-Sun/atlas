extends SceneTree

var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		printerr("FAIL ", msg)
		failures += 1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin(main.db.get_record("merchant"))
	await process_frame
	# Resolve the opening page before moving the test fixture to Hangzhou.
	for i in 10:
		if not main._dialog_layer.visible:
			break
		if main._dialog.is_result_page():
			main._on_event_dismissed()
		else:
			main._on_dialog_choice(0)
		await process_frame
	check(main._reading_checkpoint.is_empty() and main.state.active_event == "", "opening complete")
	var prefix := "ev-voyage-east6-"
	for step in ["1","2a","3a","4a","5ac"]:
		var scene: Dictionary = main.db.get_record(prefix + step)
		main.state.city = scene.when.cities[0]
		if step == "3a":
			# This test follows the direct route. The optional inquiry has its own smoke test.
			main.state.flags["east.skip"] = true
		main._open_city()
		if main.state.city == "kinsay":
			check(main._city_view._figures.is_visible_in_tree(), "voyage available on arrival")
		await process_frame
		var found := false
		for card in main._city_view._figures.get_children():
			if card.get_meta("event_id", "") == scene.id:
				found = true
				card.pressed.emit()
				break
		check(found and main._current_event.id == scene.id, "open " + step)
		if not found or main._current_event.id != scene.id:
			quit(1)
			return
		main._on_dialog_choice(0)
		await process_frame
		main._on_event_dismissed()
		await process_frame
		main._open_bag()
		await process_frame
		await process_frame
		var lines := ""
		for child in main._bag.list.get_children():
			if child is Label:
				lines += child.text
		check(lines.contains(I18n.t(main.db.get_record(prefix+"1").title)), "log " + step)
		if step == "1":
			check(lines.contains(I18n.t(main.db.get_record(prefix+"2a").title)), "destination")
			check(lines.contains(I18n.t("ui.track.task.east6.2a")), "show the task after the chosen branch")
			check(not lines.contains(I18n.t("ui.track.task.east6.2b")), "do not expose the other branch")
		if step == "5ac":
			check(lines.contains(I18n.t(scene.choices[0].resultText)), "finale")
			check(not lines.contains(I18n.t("ui.track.task.east6.5ac")), "retire the finished task")
		main._bag.layer.visible = false
	print("VOYAGE LOG failures=", failures)
	quit(1 if failures else 0)
