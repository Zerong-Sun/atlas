extends SceneTree

var main
var failures := 0
var elapsed := 0.0
const FIRST := "ev-voyage-east6-1"
const FIRST_NOTE := "ui.notebook.brief.ev-voyage-east6-1.0"
const SECOND := "ev-voyage-south1-1"


func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 100:
		printerr("EXPLORATION watchdog")
		quit(1)
	return false


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func _init() -> void:
	call_deferred("_run")


func frames() -> void:
	for i in 5:
		await process_frame


func drain() -> void:
	for i in 40:
		await process_frame
		if main._dialog_layer.visible:
			if main._dialog.is_result_page():
				main._on_event_dismissed()
			else:
				print("page ",main._current_event.id)
				for btn in main._dialog._numbers:
					if not btn.disabled:
						main._on_dialog_choice(btn.get_meta("choice_index"))
						break
		elif not main.state.active_journey.is_empty():
			main._skip_transit_countdown()
		elif main._city_view.visible:
			return
	check(false,"failed to reach town")


func button(parent: Node, key: String, value: Variant) -> Button:
	for b in parent.get_children():
		if b is Button and not b.disabled and not b.is_queued_for_deletion() and b.has_meta(key) and b.get_meta(key) == value:
			return b
	check(false,"missing button " + key + " " + str(value))
	return null


func ride(id: String, mode: String) -> void:
	main._show_roads()
	await frames()
	var btn: Button
	for b in main._panel.get_children():
		if b is Button and not b.disabled and b.get_meta("route_id","") == id and b.get_meta("mode","") == mode:
			btn = b
	if not btn:
		var work := button(main._panel,"day_work",id)
		if work == null:
			return
		print("work ",work.text)
		work.pressed.emit()
		await frames()
		btn = button(main._panel,"route_id",id)
	if btn == null:
		return
	print("buy ",btn.text)
	btn.pressed.emit()
	await frames()
	check(main._travel_confirm_layer.visible,"confirmation")
	main._travel_confirm._confirm.pressed.emit()
	await frames()
	check(main._load("auto"),"reload passage")
	await drain()


func check_summaries() -> void:
	const View = preload("res://game/ui/journey_notebook.gd")
	var checked := 0
	for event in main.db.get_table("events"):
		for i in event.choices.size():
			var note := View.brief(main, "event", event.id, i)
			check(note.length() in range(1, 11) and not note.contains("《"), "summary " + event.id + " " + note)
			checked += 1
		if event.id.begins_with("ev-voyage-"):
			check(I18n.has("ui.notebook.brief." + event.id), "missing scene note " + event.id)
			if event.id.ends_with("-1"):
				var lead := View.brief(main, "lead", event.id)
				check(lead.length() in range(1, 11) and not lead.contains("《"), "lead " + event.id)
	for key in View.Notebook.SOUNDINGS:
		var fact := View.brief(main, "soundings", key)
		check(fact.length() in range(1, 11) and not fact.contains("《"), "fact " + key)
	print("Chinese event summaries checked ", checked)


func _run() -> void:
	root.size = Vector2i(960, 600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang("zh")
	main._begin(main.db.get_record("cartographer"))
	await frames()
	check(main._city_view._figures.get_child(0).get_meta("event_id") == FIRST, "first local opening")
	check_summaries()
	main._city_view.guide_button.pressed.emit()
	check(main._current_event.id == FIRST, "guide opens visible scene")
	if DisplayServer.get_name() != "headless":
		await frames()
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("/tmp/fq-song-zh.png")
	main._on_dialog_choice(0)
	await frames()
	check(main._load("auto") and main._dialog.is_result_page(),"opening result")
	check(I18n.t(FIRST_NOTE) == "请两人各讲一件旧事", "first choice describes the two memories")
	check(main._dialog._receipt.text == I18n.t("ui.notebook.saved") % I18n.t(FIRST_NOTE), "receipt after reload")
	check(main._dialog._choices.get_child_count() == 1, "no redundant record decision")
	if DisplayServer.get_name() != "headless":
		await frames()
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("/tmp/fq-receipt-zh.png")
	main._dialog._choices.get_child(0).pressed.emit()
	await frames()
	check(main.state.pursuit.id == FIRST, "first pursuit")
	await ride("rt-kinsay-zayton","caravan")
	# Spend the real opening purse at local prices. No injected funds, items,
	# calendar changes or bypass of the market's cargo and affordability gates.
	var port: Dictionary = main.db.get_record("zayton")
	var road: Dictionary = main.db.get_record("rt-chamba-zayton")
	var fare: int = main.travel.total_cost(road, "ship")
	main._open_market()
	await frames()
	for i in 4:
		if main.state.coins < fare:
			break
		var best := {}
		var price := 0
		for gid in port.market.goods:
			var item: Dictionary = main.db.get_record(gid)
			var q: Dictionary = main._market.can_buy(item, port, main.state, main.state.jdn)
			if q.ok and q.price > price:
				best = item
				price = q.price
		if best.is_empty():
			break
		main._market_view._buy(best)
		await frames()
		print("purchase ",best.id," price=",price," left=",main.state.coins)
	main._leave_market()
	await frames()
	var reasons: Array = main.travel.availability(road, main.state, main.clock.month(), "ship").reasons
	check("travel.closed_season" in reasons and main.state.coins < fare,"closed AND short on fare")
	check(main._load("auto"), "reload purchase")
	await drain()
	await ride("rt-chamba-zayton","ship")
	check(main.state.city == "chamba", "arrived early")
	main._on_site_chosen("ev-chamba-a")
	main._on_dialog_choice(0)
	await drain()
	check(main._step().destination == "zayton" and main._step().target == "tanpiju", "return after grass")
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		UiScale.step = UiScale.Size.LARGE
		main._restyle_all()
		await frames()
		print("city ",main._city_view._guide.text)
		check(root.get_visible_rect().grow(2).encloses(main._city_view._foot.get_global_rect()), "navigation fits " + lang)
		check(main._city_view._guide.text.contains(main._city_name("tanpiju")), "target " + lang)
		check(main._city_view._guide.text.contains(main._city_name("zayton")), "first leg " + lang)
		if DisplayServer.get_name() != "headless":
			RenderingServer.force_draw()
			root.get_texture().get_image().save_png("/tmp/fq-exploration-" + lang + ".png")
		main._open_bag()
		await frames()
		check(root.get_visible_rect().grow(2).encloses(main._bag.panel.get_global_rect()), "bag fits " + lang)
		main._bag.switch_view.pressed.emit()
		await frames()
		var snap := SaveGame.serialize(main.state, main.clock)
		check(main._bag.search.is_visible_in_tree(), "bag to notebook")
		check(root.get_visible_rect().grow(2).encloses(main._bag.panel.get_global_rect()), "notebook fits " + lang)
		var place: String = main._city_name("kinsay")
		for query in [place, "1292", I18n.t(FIRST_NOTE), I18n.t("ev.voyage.east6_1.title").get_slice(" · ", 1)]:
			main._bag.search.text = query
			main._bag.search.text_changed.emit(query)
			var entry := button(main._bag.list, "entry", FIRST)
			if entry == null:
				continue
			check(entry.text.contains(place) and entry.text.contains("1292-"), "dated place " + lang)
			check(entry.text.ends_with(I18n.t(FIRST_NOTE)), "selected summary " + lang + " " + query)
			entry.pressed.emit()
			await frames()
			var details: Control = main._bag.list.get_child(entry.get_index() + 1)
			check(details.visible and details.get_child(0).text == I18n.t("ev.voyage.east6_1.body"), "original text")
			if lang == "zh":
				for lyric in ["船头游来花脚鸭", "歪着脑袋要比划", "你摇一桨它伸腰", "你摇两桨它理毛",
						"你摇三桨它上岸", "你摇四桨它孵蛋", "等你摇到芦苇滩", "小鸭排队来接船"]:
					check(details.get_child(0).text.contains(lyric), "song in notebook " + lyric)
			var chosen: Dictionary = main.db.get_record(FIRST).choices[0]
			check(details.get_child(1).text.contains(I18n.t(chosen.label)) and details.get_child(2).text == I18n.t(chosen.resultText), "decision and result " + lang)
		if DisplayServer.get_name() != "headless":
			RenderingServer.force_draw()
			root.get_texture().get_image().save_png("/tmp/fq-notebook-" + lang + ".png")
		check(SaveGame.serialize(main.state, main.clock) == snap,"reading never changes state")
		main._bag.switch_view.pressed.emit()
		check(not main._bag.search.visible, "notebook to bag")
		main._bag.layer.hide()
	await ride("rt-mien-chamba","foot")
	button(main._city_view._figures,"event_id",SECOND).pressed.emit()
	main._on_dialog_choice(0)
	await frames()
	main._dialog._choices.get_child(0).pressed.emit()
	await frames()
	check(main._load("auto"), "reload two promises")
	await drain()
	check(main.state.pursuit.id == FIRST, "keep initial pursuit")
	button(main._city_view._foot_row, "i18n_key", "ui.notebook.title").pressed.emit()
	var entry := button(main._bag.list, "entry", SECOND)
	entry.pressed.emit()
	button(main._bag.list.get_child(entry.get_index() + 1), "opening", SECOND).pressed.emit()
	await frames()
	check(main.state.pursuit.id == SECOND, "change to second")
	main._open_bag()
	button(main._bag.list, "opening",FIRST).pressed.emit()
	await frames()
	var before := SaveGame.serialize(main.state, main.clock)
	main._on_city_clicked(main.db.get_record("tanpiju"))
	await frames()
	check(main._city_detail_card._plans.get_child_count() >= 2,"three legs quoted")
	check(SaveGame.serialize(main.state, main.clock) == before, "preview is pure")
	main._city_detail_layer.hide()
	for i in 5:
		var step: Dictionary = main._step()
		if step.kind == "explore":
			break
		check(step.kind in ["depart", "prepare"] and step.target == "tanpiju", "stay on the return route")
		if not step.has("route"):
			break
		await ride(step.route, step.mode)
		check(main.state.city == step.destination, "actual return to " + step.destination)
	check(main.state.city == "tanpiju" and main._step().get("site") == "ev-voyage-east6-2a", "pick up the promise after returning")
	check(main._city_view._figures.get_child(0).get_meta("event_id", "") == "ev-voyage-east6-2a", "promise before jobs")
	main._track("free")
	check(main._load("auto") and main._step().kind == "free", "free persists")
	print("EXPLORATION UI failures=", failures)
	quit(int(failures > 0))
