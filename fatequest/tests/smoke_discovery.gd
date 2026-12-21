extends "res://tests/smoke_p1_exploration.gd"

const Letters = preload("res://core/narrative/letters.gd")


func _visit(lang: String) -> void:
	main._begin(main.db.get_record("cartographer"))
	await frames()
	main._on_site_chosen("ev-thread-kinsay")
	await frames()
	var choice := button(main._dialog._choices, "choice_index", 0)
	if choice == null:
		return
	check(not choice.text.contains("+1"), "no standing forecast")
	main._on_dialog_choice(0)
	await drain()
	main._show_roads()
	await frames()
	var ticket := button(main._panel, "route_id", "rt-kinsay-zayton")
	if ticket == null:
		return
	ticket.pressed.emit()
	await frames()
	var confirm = main._travel_confirm
	check(not confirm._intro.text.contains(I18n.t(main.db.get_record("ev-zayton-entry").body)), "entry hidden")
	check(not confirm._facts.text.contains("%") and not ticket.text.contains("%"), "no numeric probability")
	await snapshot(lang + "-discovery-ticket")
	confirm._confirm.pressed.emit()
	await drain()
	await frames()
	var offer := Letters.offer(main.state)
	check(offer.get("id") == "ev-mail:chorus", "letter reaches another city")
	var card := button(main._city_view._figures, "event_id", "ev-mail:chorus")
	if card == null:
		return
	card.pressed.emit()
	await frames()
	check(main._dialog_layer.visible and main._dialog._body.text.contains(I18n.t(offer.body)), "read mail")
	await snapshot(lang + "-discovery-letter")
	var day: int = main.state.jdn
	main._on_dialog_choice(0)
	await frames()
	check(main._dialog.is_result_page() and main.state.jdn == day + 1, "one day")
	check(main._load("auto"), "reload auto")
	await frames()
	check(main._dialog.is_result_page() and main._dialog._result_key == "letter.copy.result", "restore receipt")
	check(main.state.jdn == day + 1 and main.state.once_fired.has(offer.id), "no duplicate cost")
	await drain()
	main._open_notebook()
	await frames()
	main._bag.search.text = I18n.t(offer.title)
	main._bag.search.text_changed.emit(main._bag.search.text)
	await frames()
	var note := button(main._bag.list, "entry", offer.id)
	check(note != null and note.text.contains(main._city_name("zayton")), "search mail and location")


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960, 640)
	for lang in ["zh", "en"]:
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await frames()
		I18n.load_lang(lang)
		Motion.reduce_motion = true
		await _visit(lang)
		check(I18n.missing_keys().is_empty(), str(I18n.missing_keys()))
		main.queue_free()
		await frames()
	print("DISCOVERY languages=2 failures=", failures)
	quit(int(failures > 0))
