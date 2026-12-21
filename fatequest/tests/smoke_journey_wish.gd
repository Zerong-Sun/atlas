extends "res://tests/smoke_p1_exploration.gd"

const View = preload("res://game/ui/journey_notebook.gd")


func count_rows(kind: String) -> int:
	return main.state.notebook.filter(func(row): return row.kind == kind).size()


func itinerary(lang: String, kind: String) -> bool:
	var role: Dictionary = main.db.get_record("cartographer").duplicate(true)
	role.goal = {"type":kind, "target":"zayton"}
	main._begin(role)
	await frames()
	main._open_notebook()
	await frames()
	main._bag.search.text = "终点" if lang == "zh" else "destination"
	main._bag.search.text_changed.emit(main._bag.search.text)
	var wish := button(main._bag.list, "wish", "zayton")
	if wish == null:
		return false
	check(main._bag.list.get_child(0) == wish and wish.text.contains(main._city_name("zayton")), "pinned destination")
	check(wish.text.contains(main._city_name("kinsay")) and wish.text.contains("1292-"), "departure recorded")
	wish.pressed.emit()
	await frames()
	var link := button(main._bag.list.get_child(1), "track_wish", "zayton")
	if link == null:
		return false
	link.pressed.emit()
	await frames()
	check(main.state.pursuit == {"kind":"wish","id":"zayton"}, "explicit tracking")
	main._show_roads()
	await frames()
	var ticket := button(main._panel, "route_id", "rt-kinsay-zayton")
	if ticket == null:
		return false
	ticket.pressed.emit()
	await frames()
	main._travel_confirm._confirm.pressed.emit()
	if not main.state.active_journey.is_empty():
		check(count_rows("achievement") == 0, "no award during travel")
	await drain()
	check(main.state.city == "zayton", "reached target")
	if kind == "network":
		check(count_rows("achievement") == 0 and View.award(main).is_empty(), "a visit is not a meeting")
		main._on_site_chosen("ev-thread-zayton")
		await frames()
		main._on_dialog_choice(0)
		await drain()
	await frames()
	check(count_rows("achievement") == 1 and not View.award(main).is_empty(), "one award")
	# The entry sequence takes two extra days after docking.
	var earned_on: int = main.state.journey_legs.back().arrival_jdn if kind == "reach" else main.state.jdn
	for note in main.state.notebook:
		if note.kind == "achievement":
			check(note.jdn == earned_on, "original achievement date")
	var award := main._city_view.get_node_or_null("WishAward") as Control
	check(award != null and award.is_visible_in_tree(), "visible achievement")
	if award:
		for area in [main._city_view._head, main._city_view._index, main._city_view._foot]:
			check(not award.get_global_rect().intersects(area.get_global_rect()), "clear of controls")
	if kind == "reach":
		await snapshot(lang + "-wish-award")
	main._open_notebook()
	await frames()
	var pinned := button(main._bag.list, "wish", "zayton")
	if pinned == null:
		return false
	pinned.pressed.emit()
	await frames()
	var panel := main._bag.list.get_child(1) as VBoxContainer
	check(panel.get_children().any(func(n): return n is Label and n.text == View.award(main)), "read completed goal")
	if kind == "network":
		await snapshot(lang + "-wish-note")
	main._bag.search.text = I18n.t("ui.notebook.achievement")
	main._bag.search.text_changed.emit(main._bag.search.text)
	await frames()
	var row := button(main._bag.list, "entry", kind)
	check(row != null and row.text.contains(main._city_name("zayton")), "achievement search")
	main._bag.layer.hide()
	check(main._load("auto"), "automatic save")
	await drain()
	main._refresh_hud()
	check(not main._city_view.has_node("WishAward"), "no stale award")
	check(count_rows("wish") == 1 and count_rows("achievement") == 1 and main._pending_award.is_empty(), "no repeat")
	# A save from before the notebook recorded goals has only the trip
	# and meeting records. Recover the date without replaying the reward.
	main.state.notebook = main.state.notebook.filter(func(row): return row.kind not in ["wish", "achievement"])
	main.state.flags.erase("wish." + kind + ".zayton")
	main.state.flags.erase("earned.wish." + kind + ".zayton")
	check(main._save("pre-wish") and main._load("pre-wish"), "load legacy trip")
	await drain()
	check(count_rows("wish") == 1 and count_rows("achievement") == 1, "restored achievement")
	check(not main._city_view.has_node("WishAward") and main._pending_award.is_empty(), "silent recovery")
	for note in main.state.notebook:
		if note.kind == "achievement":
			check(note.jdn == earned_on and note.city == "zayton", "legacy date and destination")
	main._open_ending()
	check(main._ending_ui.body.text.contains(View.award(main)), "ending lists award")
	return true


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960, 600)
	for lang in ["zh", "en"]:
		for kind in ["reach", "network"]:
			main = load("res://game/screens/main.tscn").instantiate()
			root.add_child(main)
			await frames()
			Motion.reduce_motion = true
			UiScale.step = UiScale.Size.LARGE
			I18n.load_lang(lang)
			main._restyle_all()
			check(await itinerary(lang, kind) == true, lang + " " + kind)
			check(I18n.missing_keys().is_empty(), str(I18n.missing_keys()))
			main.queue_free()
			await frames()
	print("WISH_UI languages=2 journeys=4 failures=", failures)
	quit(int(failures > 0))
