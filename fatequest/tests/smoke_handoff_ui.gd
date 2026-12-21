extends "res://tests/smoke_p1_exploration.gd"

const Case = preload("res://core/world/handoff_inquiry.gd")


func visit(city: String) -> void:
	# Place the fixture at a known scene. The matrix buys the actual tickets.
	main._bag.layer.hide()
	main.state.city = city
	main._open_city()
	await frames()


func notebook_link() -> void:
	main._open_notebook()
	await frames()
	var entry := button(main._bag.list, "entry", "handoff.east5.a")
	if entry == null:
		return
	check(entry.text.contains(main._city_name("kinsay")) and entry.text.contains(str(main.clock.year())), "place and year")
	entry.pressed.emit()
	await frames()
	var details: VBoxContainer = main._bag.list.get_child(entry.get_index() + 1)
	var link := button(details, "follow_up", "east5")
	if link:
		link.grab_focus()
		await frames()
		check(link.is_visible_in_tree() and link.has_focus(), "keyboard notebook link")
		link.pressed.emit()
		await frames()


func story(lang: String) -> void:
	main._begin(main.db.get_record("cartographer"))
	await frames()
	main.state.once_fired["ev-voyage-east5-5ac"] = true
	main.state.pursuit = {"kind":"free", "id":""}
	await visit("kinsay")
	check(Desk.context(main.state, "ev-voyage-east5-5ac", true).find(I18n.t("ui.handoff.east5.5ac")) == -1, "intact farewell")
	main._open_field("handoff")
	await press("handoff", "later")
	check(not main._bag.layer.visible and main.state.pursuit.kind == "free", "decline without cost")
	main._open_field("handoff")
	await press("handoff", "site.east6")
	check(main._current_event.id == FIRST and main._dialog_layer.visible, "start locally without errand")
	main._on_event_dismissed()
	await frames()
	main._open_field("handoff")
	await frames()
	var stale := button(main._bag.list, "handoff", "site.east6")
	var ask := button(main._bag.list, "handoff", "east5.ask")
	ask.pressed.emit()
	stale.pressed.emit()
	await frames()
	check(not main._dialog_layer.visible and Case.seen(main.state, "east5", "ask"), "stale button discarded")
	await snapshot(lang + "-handoff")
	await press("handoff", "east5.a")
	check(main._load("auto") and Case.destination(main.state, "east5") == "tanpiju", "restore decision")
	await visit("zayton")
	await notebook_link()
	check(main.state.pursuit == {"kind":"city", "id":"tanpiju"} and main.state.city == "zayton", "explicit bookmark after detour")
	await visit("tanpiju")
	main._city_view.inquiry_button.pressed.emit()
	await frames()
	check(main._bag.section == "handoff", "proof takes precedence")
	await press("handoff", "east5.verify_a")
	await visit("zayton")
	main._open_bag()
	await press("follow_up", "east5")
	check(main.state.pursuit.id == "kinsay", "return after detour")
	await visit("kinsay")
	await notebook_link()
	await press("handoff", "east5.return_a")
	check(main._load("auto") and Case.destination(main.state, "east5").is_empty(), "settled after load")
	main.state.once_fired["ev-voyage-east6-5bd"] = true
	main._field_site(FIRST)
	check(not main._dialog_layer.visible and not main.state.once_fired.has(FIRST), "legacy ending blocks replay")
	main._open_bag()
	for child in main._bag.list.get_children():
		check(not child.has_meta("follow_up"), "remove settled bookmark")


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960, 600)
	for lang in ["zh", "en"]:
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await frames()
		I18n.load_lang(lang)
		Motion.reduce_motion = true
		UiScale.step = UiScale.Size.LARGE
		AudioServer.set_bus_mute(0, true)
		main._restyle_all()
		await story(lang)
		check(I18n.missing_keys().is_empty(), str(I18n.missing_keys()))
		main.queue_free()
		await frames()
	print("HANDOFF_UI languages=2 failures=", failures)
	quit(int(failures > 0))
