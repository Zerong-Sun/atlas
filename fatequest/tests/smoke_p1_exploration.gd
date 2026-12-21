extends "res://tests/smoke_exploration.gd"

const Plan = preload("res://core/city/passage_plan.gd")
const Port = preload("res://core/world/port_inquiry.gd")
const Desk = preload("res://game/ui/field_desk.gd")


func snapshot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await create_timer(0.35).timeout
	RenderingServer.force_draw()
	var path := ProjectSettings.globalize_path("res://build/v4-p1/")
	DirAccess.make_dir_recursive_absolute(path)
	check(root.get_texture().get_image().save_png(path + id + ".png") == OK, "save image")


func press(key: String, id: String) -> void:
	await frames()
	var b := button(main._bag.list, key, id)
	if b == null:
		return
	b.grab_focus()
	await frames()
	check(b.has_focus() and b.is_visible_in_tree(), "focus " + id)
	check(main._bag.list.get_parent().get_global_rect().grow(2).encloses(b.get_global_rect()), "readable " + id)
	b.pressed.emit()
	await frames()


func reading() -> void:
	main._begin_zayton()
	await frames()
	var dialog = main._dialog
	var gist := button(dialog._tools.get_child(0), "interpret", "gist")
	var original: int = main.state.jdn
	var balance: int = main.state.coins
	gist.pressed.emit()
	check(dialog._tools.get_child(1).visible and balance == main.state.coins and original == main.state.jdn, "free interpretation")
	var choice: Dictionary = main._current_event.choices[0]
	var join := dialog._tools.get_child(-1) as CheckBox
	join.button_pressed = true
	main._on_dialog_choice(0)
	await frames()
	check(main.state.active_event == "ev-zayton-ledger-consequence" and dialog._field_context.text.contains(I18n.t(choice.resultText)), "answer with consequence")
	check(main._load("auto") and main.state.jdn == original + 2, "joined save did not double cost")
	check(dialog._field_context.text.contains(I18n.t(choice.resultText)), "joined context survives reload")
	await snapshot(I18n.lang() + "-reading")
	await drain()


func port_visit(lang: String) -> void:
	Motion.reduce_motion = true
	AudioServer.set_bus_mute(0, true)
	UiScale.step = UiScale.Size.LARGE
	I18n.load_lang(lang)
	main._restyle_all()
	await frames()
	main._open_city()
	await frames()
	var city_action: Button = main._city_view.inquiry_button
	check(city_action.is_visible_in_tree() and root.get_visible_rect().encloses(city_action.get_global_rect()), "investigate in town")
	city_action.pressed.emit()
	await frames()
	check(main._bag.section == "port", "first view")
	await snapshot(lang + "-port")
	await press("port_action", "mark")
	await press("port_action", "mat")
	var then: int = main.state.jdn
	await press("port_action", "wait")
	check(main.clock.date.jdn == then + 2 and main.state.jdn == main.clock.date.jdn, "paid in days")
	await press("port_action", "seller")
	await press("port_action", "shop")
	await press("port_action", "unknown")
	await press("port_action", "zayton")
	await press("port_action", "review")
	await press("port_action", "post")
	check(Port.seen(main.state, "revised"), "revised")
	await snapshot(lang + "-letter")
	main._bag.switch_view.pressed.emit()
	await frames()
	main._bag.search.text = I18n.t("ui.field.port.post.body").left(12)
	await frames()
	var entry := button(main._bag.list, "entry", "port.post")
	if entry:
		check(entry.text.contains(main._city_name("zayton")) and entry.text.contains(str(main.clock.year())), "dated and located")
		entry.pressed.emit()
		await frames()
		await snapshot(lang + "-notebook")
	main._bag.layer.hide()
	check(main._load("auto") and Port.seen(main.state, "post"), "letter saved")
	main.state.city = "fuju"
	main._open_city()
	main._open_field("port")
	await frames()
	await press("port_action", "names")
	check(not Port.can(main.state, "answer"), "no early answer")
	var plan := Plan.quote(main.state, main.db, 40, true)
	check(plan.days == 12 and Plan.commit(main.state, main.db, main.executor, plan), "wait pauses on delivery")
	main._field_changed("port")
	await press("port_action", "answer")
	main._bag.layer.hide()
	main.state.city = "zayton"
	main._open_city()
	main._open_field("port")
	var rep: int = main.state.reputation("city", "zayton")
	await press("port_action", "reunion")
	main._bag.layer.hide()
	check(main._load("auto") and main.state.reputation("city", "zayton") == rep + 1 and not Port.can(main.state, "reunion"), "reunion only once")
	var ending := Desk.epilogue(main)
	check(ending.contains(I18n.t("ui.field.port.reunion.body")) and ending.contains(I18n.t("ui.field.port.review.body")), "port only life")
	check(not ending.contains(I18n.t("ui.field.east.solved_a.body")), "no unearned ending")


func voluntary_detour() -> void:
	var s: WorldState = main.state
	s.city = "kinsay"
	s.revealed["tanpiju"] = 1
	s.revealed["rt-kinsay-tanpiju"] = 1
	s.revealed["rt-kinsay-zayton"] = 1
	s.coins = 6000
	main._track("city", "tanpiju")
	await frames()
	main._open_field("crew")
	await press("crew", "port.crate")
	check(Port.seen(s, "crate"), "warehouse alternative")
	main._bag.layer.hide()
	check(main._step().get("destination", "") == "tanpiju", "chosen first stop")
	await ride("rt-kinsay-zayton", "caravan")
	check(main.state.flags.has("field.journey.detour") and Desk.epilogue(main).contains(main._city_name("zayton")), "detour in epilogue")
	check(main.state.pursuit.get("id") == "tanpiju", "no forced change")


func road_choices() -> void:
	var s: WorldState = main.state
	s.jdn = GameDate.from_gregorian(1291, 12, 31).jdn
	s.coins = 0
	s.city_life.erase("work_credit")
	s.city = "accon"
	s.character.archetype_id = ""
	var road := "rt-accon-damascus"
	s.revealed[road] = 1
	main.clock = WorldClock.new(s.jdn)
	main._show_roads()
	await frames()
	var initial := s.jdn
	var shift := button(main._panel, "day_work", road)
	check(shift != null and "1292-04-01" in shift.text, "opening date visible")
	var options: VBoxContainer
	for node in main._panel.get_children():
		if node is VBoxContainer and node.get_child_count() > 0 and node.get_child(0).get_meta("stay_option", "") == road:
			options = node
			main._panel.get_child(node.get_index() - 1).pressed.emit()
			break
	if options == null:
		check(false, "route alternatives")
		return
	var wait := button(options, "offer", "ui.road_advice.wait")
	check(wait.visible and "1292-04-01" in wait.text, "wait through leap day")
	wait.pressed.emit()
	wait.pressed.emit()
	await frames()
	check(s.jdn == initial + 92 and s.coins == 0, "no wages or double wait")
	var earn := button(main._panel, "day_work", road)
	earn.pressed.emit()
	earn.pressed.emit()
	await frames()
	check(s.coins == 100 and s.jdn == initial + 94, "two days paid once")
	# Exercise the reduced-motion arrival without a random event replacing
	# the transit plate. Other cases run the natural queue and restore path.
	for i in 30:
		main.rng = Rng.new("p1-landing-" + str(i))
		if main.travel.encounter_ids(main.db.get_record(road), s, "foot", main.rng, s.jdn).is_empty():
			break
	var ticket := button(main._panel, "route_id", road)
	ticket.pressed.emit()
	main._travel_confirm.cancelled.emit()
	await frames()
	check(s.coins == 100 and s.jdn == initial + 94, "cancel without debit")
	ticket.pressed.emit()
	main._travel_confirm._confirm.pressed.emit()
	main._travel_confirm._confirm.pressed.emit()
	check(s.city == "damascus" and s.coins == 0, "one fare")
	await frames()
	check(s.active_journey.is_empty(), "no unskippable tail with motion disabled")
	await drain()
	check(main._log.text.contains("1292-04-"), "arrival ledger")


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
		await reading()
		await port_visit(lang)
		await voluntary_detour()
		await road_choices()
		check(I18n.missing_keys().is_empty(), str(I18n.missing_keys()))
		main.queue_free()
		await frames()
	print("P1_EXPLORATION languages=2 failures=", failures)
	quit(int(failures > 0))
