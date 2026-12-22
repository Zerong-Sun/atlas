extends "res://tests/smoke_exploration.gd"

const Book = preload("res://core/world/notebook.gd")
const View = preload("res://game/ui/journey_notebook.gd")


func search(query: String) -> void:
	main._bag.search.text = query
	main._bag.search.text_changed.emit(query)


func visible_ids() -> Array:
	var ids := []
	for child in main._bag.list.get_children():
		if child.has_meta("entry"):
			ids.append(child.get_meta("entry"))
	return ids


func _run() -> void:
	root.size = Vector2i(960, 600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang("zh")
	main._begin(main.db.get_record("cartographer"))
	await frames()
	check(View.brief(main, "event", "ev-caffa-entry") == "喀法初见", "arrival summary")
	check(View.brief(main, "event", "ev-thread-caffa-view") == "喀法街谈", "street summary")
	main._city_view.guide_button.pressed.emit()
	main._on_dialog_choice(0)
	await frames()
	I18n.load_lang("en")
	main._restyle_all()
	check(main._dialog._receipt.text == View.notice(main, "event", FIRST, 0), "receipt switches language")
	main._dialog.request_dismiss()
	await drain()
	main._open_notebook()
	await frames()
	for query in ["1292/4/11", "1292-04-11", "1292.4.11", "1292年4月11日"]:
		search(query)
		check(visible_ids() == [FIRST], "match date " + query)
	search("1292")
	UiScale.step = UiScale.Size.LARGE
	main._restyle_all()
	await frames()
	check(main._bag.search.text == "1292" and visible_ids() == [FIRST], "resizing preserves query")
	main._bag.layer.hide()
	var jdn: int = main.state.notebook[0].jdn
	main.state.legacy = {"generation":3, "volumes": [
		{"last_city":"kinsay", "notebook":[Book.entry("event", FIRST, "kinsay", jdn-10, 1)]},
		{"last_city":"zayton", "notebook":[Book.entry("event", "ev-zayton-entry", "zayton", jdn-5, 0)]}]}
	check(main._save("three-volumes") and main._load("three-volumes"), "load two earlier generations from disk")
	await drain()
	var snap := SaveGame.serialize(main.state, main.clock)
	main._open_notebook()
	check(visible_ids() == [FIRST, "ev-zayton-entry", FIRST], "recent volumes before earlier ones")
	var inherited := 0
	for child in main._bag.list.get_children():
		if child.has_meta("entry"):
			child.pressed.emit()
			var details: Node = main._bag.list.get_child(child.get_index()+1)
			for city in ["kinsay", "zayton"]:
				if child.text.begins_with(I18n.t("ui.track.inherited") % main._city_name(city)):
					inherited += 1
					check(not details.get_children().any(func(n): return n is Button), "no tracking for inherited notes")
	check(inherited == 2, "read both inherited volumes")
	check(SaveGame.serialize(main.state, main.clock) == snap, "archive read-only")
	main._bag.layer.hide()
	for day in 17:
		main.state.notebook.append(Book.entry("event", "ev-road-22", "zayton", jdn+day, 0, "rt-kinsay-zayton"))
	main._open_notebook()
	check(visible_ids().size() == View.PAGE_SIZE, "long notebook paginates")
	check(button(main._bag.list, "entry", "ev-road-22").text.contains(main._city_name("kinsay") + " → " + main._city_name("zayton")), "road direction")
	main._bag.list.get_child(-1).pressed.emit()
	check(visible_ids().size() == 5, "last page")
	main._bag.list.get_child(0).pressed.emit()
	check(visible_ids().size() == View.PAGE_SIZE, "previous page")
	search("no matching city here")
	check(visible_ids().is_empty(), "zero matches")
	search("")
	check(visible_ids().size() == View.PAGE_SIZE, "search cleared")
	main._bag.layer.hide()
	# Three local voyages and a neighbouring one intersect in Cambaluc.
	# None may disappear simply because two other entries display first.
	main.state.city = "cambaluc"
	main.state.pursuit = {"kind":"free", "id":""}
	main.state.once_fired.clear()
	main.state.flags.clear()
	main.state.leads.clear()
	main.state.notebook.clear()
	main.state.revealed["rt-cambaluc-kinsay"] = 1
	main._open_bag(true)
	var shown := 0
	var more: Button
	for child in main._bag.list.get_children():
		if child.has_meta("more_leads"):
			more = child
		if child.has_meta("investigate"):
			shown += 1
	check(shown == 4 and more != null, "only two openings and two sources per opening")
	if more:
		more.pressed.emit()
		var extra: Control = main._bag.list.get_child(more.get_index()+1)
		var ask := button(extra, "investigate", FIRST + "/person")
		if ask:
			check(ask.is_visible_in_tree(), "overflow shows neighbouring leads")
			ask.pressed.emit()
			check(main.state.leads.get(FIRST, {}).get("cambaluc") == "person", "overflow investigation resolves")
			check(main.state.pursuit.kind == "free", "investigation preserves free travel")
			check(main._load("auto") and main.state.leads.get(FIRST, {}).get("cambaluc") == "person", "lead saved after expanding")
	var step := {"kind":"blocked", "target":"zayton", "reasons":["travel.needs_item:it-paiza"]}
	var advice: String = main._journey_guide_text(main.db.get_record("cambaluc"), false, step)
	check(advice.contains(I18n.t("item.it-paiza")), "guide names the missing permit")
	main._bag.layer.hide()
	main.state.city = "aden"
	main.state.coins = 15000
	var price: int = main._market.sell_price(main.db.get_record("pepper"), main.db.get_record("aden"), main.state.jdn, main.state.seed)
	var amount := Market.Silver.text(price)
	main._show_event(main.db.get_record("ev-aden-a"))
	await frames()
	var choice: Button = main._dialog._numbers[1]
	var ask: int = main._market.buy_price(main.db.get_record("pepper"), main.db.get_record("aden"), main.state.jdn, main.state.seed)
	check(choice.text.contains(I18n.t("ui.market.story_bid") % amount), "local resale on choice")
	check(choice.text.contains(I18n.t("ui.market.story_ask") % Market.Silver.text(ask)), "local retail on choice")
	check(choice.get_children().any(func(n): return n is Label and n.text.contains(amount + " silver")), "quote on choice")
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("/tmp/fq-trade-preview.png")
	main._on_dialog_choice(1)
	await frames()
	check(main.state.coins == 15000 - price and main._dialog._receipt.text.contains("You paid %s silver" % amount), "pepper price on receipt")
	I18n.load_lang("zh")
	main._restyle_all()
	check(main._dialog._receipt.text.contains("付出 %s 银" % amount), "payment switches language")
	check(main._load("auto") and main.state.coins == 15000 - price, "load without paying twice")
	var payment_notes: Array = main.state.notebook.filter(func(n): return n.id == "ev-aden-a")
	check(payment_notes.size() == 1, "one stored transaction")
	if not payment_notes.is_empty():
		var detail := VBoxContainer.new()
		View._read(main, detail, payment_notes[0])
		check(detail.get_children().any(func(n): return n is Label and n.text == "付出 %s 银" % amount), "saved price in notebook")
		detail.free()
	check(I18n.missing_keys().is_empty(), "no untranslated notes")
	print("NOTEBOOK UI failures=",failures)
	quit(int(failures > 0))
