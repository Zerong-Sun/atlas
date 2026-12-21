extends "res://tests/smoke_exploration_junctions.gd"

const Case = preload("res://core/world/soundings.gd")
var crossings := 0


func read(text: String) -> bool:
	for child in main._bag.list.get_children():
		if child is Label and text in child.text:
			return true
	return false


func press_note(key: String) -> void:
	var b := button(main._bag.list, "sounding", key)
	if b == null:
		return
	check(b.is_visible_in_tree(), "visible " + key)
	b.pressed.emit()
	if key == "report" or key == "copy":
		var count: int = main.state.notebook.size()
		b.pressed.emit()
		check(main.state.notebook.size() == count, "no double delivery " + key)
	await frames()


func cross(dest: String) -> void:
	var offer := Case.passage(main.state, main.travel, main._care_work_days())
	check(offer.known and offer.destination == dest, "crossing destination")
	check(read(Panels.money(offer.cost)), "live quote in port")
	var before: int = main.state.coins
	if not offer.work.is_empty():
		check(read(I18n.t("ui.road_advice.short") % Panels.money(offer.cost - before)), "exact fare gap")
		check(read(Panels.money(offer.work.work.income)), "day work preview")
	await press_note("passage")
	check(not main._bag.layer.visible, "opened road panel")
	for attempt in 5:
		if offer.work.is_empty():
			break
		var key: String = "care" if offer.care else Case.ROUTE
		var work := button(main._panel, "day_work", key)
		if work == null:
			return
		print("SOFALA_WORK ", key, " days=", offer.work.days, " balance=", offer.work.balance)
		work.pressed.emit()
		await frames()
		check(main.state.coins == offer.work.balance, "earned quoted balance")
		before = main.state.coins
		offer = Case.passage(main.state, main.travel, main._care_work_days())
	var sail := button(main._panel,"route_id",Case.ROUTE)
	if sail == null:
		return
	check(sail.text.contains(Panels.money(offer.cost)), "ticket agrees")
	sail.pressed.emit()
	await frames()
	check(main._travel_confirm_layer.visible, "fare confirmation")
	main._travel_confirm._confirm.pressed.emit()
	check(main.state.coins == before - offer.cost, "fare deducted once")
	crossings += 1
	await frames()
	check(main._load("auto"), "load while under way")
	await drain()
	check(main.state.city == dest, "arrival " + dest)
	main._open_bag(true)
	await frames()
	print("SOFALA_RETURN ", crossings, " to=", dest, " fare=", offer.cost, " funds=", main.state.coins)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use node tools/test/run_isolated_godot.mjs tests/smoke_sofala_return.gd")
		quit(1)
		return
	Motion.reduce_motion = true
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	I18n.load_lang("zh")
	var merchant: Dictionary = main.CharacterGeneratorCore.regional_role(main.db.get_record("merchant"))
	merchant.start_date = main.db.get_record("era-1325").startDate
	main._begin(merchant)
	await drain()
	await choose("ev-voyage-coast8-1")
	for act in ["2a", "3a", "4a", "5aa"]:
		await next_leg()
		await choose("ev-voyage-coast8-" + act)
	check(main.state.once_fired.has("ev-voyage-coast8-5aa"), "original finale")
	main._open_bag(true)
	await frames()
	await press_note("local")
	await drain()
	check(main.state.once_fired.has("ev-thread-sofala-return"), "local sequel paid")
	# Exercise the empty-purse case separately from the natural story balance.
	main.executor.execute(main.state, [{"op":"coins", "value":-main.state.coins, "reason":"test-empty-purse"}])
	main._open_bag(true)
	await frames()
	check(read(I18n.t("ui.soundings.hook")), "recognise hook after original sequel")
	await press_note("ends")
	await press_note("hours")
	await press_note("keeper")
	await press_note("water")
	await press_note("message")
	check(not Case.seen(main.state,"copy"), "message without copy")
	await cross("kilwa")
	check(read(I18n.t("ui.soundings.delivered")), "message arrived")
	await press_note("copy")
	await press_note("tides")
	await press_note("knots")
	await press_note("checked")
	check(Case.seen(main.state,"reply") and Case.seen(main.state,"checked"), "first landing paid off")
	check(not main.state.once_fired.has(Case.LEAD), "no auto acceptance")
	check(button(main._bag.list, "sounding", "cargo") != null, "cargo follow-up directly reachable")
	await cross("sofala")
	check(read(I18n.t("ui.soundings.unchanged")), "dispute before report")
	await press_note("report")
	check(main._load("auto") and Case.seen(main.state,"report"), "report autosaved")
	I18n.load_lang("en")
	main._open_bag(true)
	await frames()
	await cross("kilwa")
	await press_note("lines")
	await cross("sofala")
	check(read(I18n.t("ui.soundings.marked")), "second landing has new tags")
	for key in ["report","checked","journey.soundings_reply","ev-voyage-coast8-5aa","ev-thread-sofala-return"]:
		check(main.state.notebook.filter(func(row): return row.id == key).size() == 1, "once " + key)
	check(crossings == 4 and I18n.missing_keys().is_empty(), "both loops")
	print("SOFALA_RETURN crossings=", crossings, " failures=", failures)
	quit(int(failures > 0))
