extends RefCounted

const Visit = preload("res://core/city/story_visit.gd")

## Only dated, perishable prices are quoted. Directional reports never turn
## into a price merely by opening a page or selecting another language.
static func category(row: Dictionary) -> String:
	match row.kind:
		"quote":
			if row.medium in Market.GUESSES:
				return "guess"
			if row.medium in Market.REPORTS or row.medium == "letter":
				return "heard"
			return row.medium
		"lead":
			return "heard"
		"route":
			return "seen"
		"event":
			return "heard" if row.id.begins_with("ev-mail:") else "seen"
		"soundings":
			return "verified" if row.id == "checked" else "seen"
		"field":
			return "seen"
	return ""


static func report(row: Dictionary) -> String:
	if row.medium == "request":
		return I18n.t("ui.intel.wait")
	var key := "price" if row.medium in Market.PRICED else str(row.medium)
	var text := I18n.t("ui.intel." + key) % Panels.money(row.choice)
	if row.medium == "letter":
		text = I18n.t("ui.intel.letter") + " · " + text
	return text


static func _note(parent: Control, text: String) -> void:
	var line := Panels.label(text, UiScale.ui(), Palette.ink_soft())
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)


static func _button(view, parent: Control, label: String, action: String, city: String, good: String) -> Button:
	var b := Panels.styled_button(I18n.t("ui.intel." + label), Callable())
	b.set_meta("report", action + "/" + city)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func():
		if not b.disabled and b.is_visible_in_tree():
			view.record_report(action, city, good))
	parent.add_child(b)
	return b


static func show(view) -> void:
	var list: VBoxContainer = view._reports
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var state: WorldState = view.state
	var market: Market = view.market
	var db: ContentDb = view.db
	var stock := market.stock(view._city)
	for row in state.notebook:
		if row.kind == "quote" and row.source == state.city:
			var item := db.get_record(row.id)
			if item.has("base") and item not in stock:
				stock.append(item)
	if stock.is_empty():
		return
	var picker := OptionButton.new()
	Panels.style_button(picker)
	picker.name = "PriceGood"
	picker.accessibility_name = I18n.t("ui.intel.tab")
	for item in stock:
		picker.add_item(I18n.t(item.name))
		picker.set_item_metadata(picker.item_count - 1, item.id)
		if item.id == view._price_good:
			picker.select(picker.item_count - 1)
	list.add_child(picker)
	picker.item_selected.connect(func(index: int):
		if index >= 0 and index < picker.item_count and picker.is_visible_in_tree():
			view._price_good = picker.get_item_metadata(index)
			show(view)
			list.get_child(0).grab_focus())
	var good: Dictionary = stock[picker.selected]
	view._price_good = good.id
	_note(list, I18n.t("ui.intel.guide"))
	_note(list, I18n.t("ui.intel.local") % Panels.money(market.sell_price(good, view._city, state.jdn, state.seed)))
	var old := Market.latest(state, state.city, good.id, ["seen", "verified"])
	if old.is_empty() or not Market.fresh(old, state.jdn):
		var earlier := Market.latest(state, state.city, good.id, Market.GUESSES + Market.REPORTS + ["letter"])
		_button(view, list, "record" if earlier.is_empty() else "check", "inspect", state.city, good.id)
	else:
		_note(list, I18n.t("ui.intel.confirmed"))
	if good not in market.stock(view._city):
		return
	_note(list, I18n.t("ui.intel.cost") % Panels.money(market.buy_price(good, view._city, state.jdn, state.seed)))
	var others := market.correspondents(state)
	if others.is_empty():
		_note(list, I18n.t("ui.intel.empty"))
	for target in others:
		list.add_child(Panels.rule())
		_note(list, I18n.t(db.get_record(target).name))
		var exact := Market.latest(state, target, good.id, Market.PRICED)
		if not exact.is_empty() and Market.fresh(exact, state.jdn):
			_note(list, report(exact) + " · " + preload("res://game/ui/road_advice.gd").date(exact.jdn))
			var margin := market.comparison(state,good,exact)
			if not margin.is_empty():
				_note(list,I18n.t("depth.margin") % [Panels.money(margin.extra),Panels.money(margin.dedicated),Panels.money(margin.fare)])
			if target == "genoa" and exact.medium == "letter" and state.city == "milan" \
					and Visit.here(state) == "coast1" \
					and Visit.fitting_due(state) > state.jdn \
					and Visit.outcome(state,"coast1").is_empty():
				_note(list,I18n.t("depth.tip"))
			continue
		if not exact.is_empty():
			_note(list, I18n.t("ui.intel.expired"))
		var guess := Market.latest(state, target, good.id, Market.GUESSES)
		if guess.is_empty() or not Market.fresh(guess, state.jdn):
			_button(view, list, "forecast_high", "guess_high", target, good.id)
			_button(view, list, "forecast_low", "guess_low", target, good.id)
		else:
			_note(list, report(guess))
		var heard := Market.latest(state, target, good.id, Market.REPORTS)
		if heard.is_empty() or not Market.fresh(heard, state.jdn):
			_button(view, list, "ask", "ask", target, good.id)
		else:
			_note(list, report(heard))
		var post := Market.latest(state, target, good.id, ["request", "letter"])
		if post.get("medium") == "request":
			_note(list, report(post))
		else:
			_button(view, list, "write", "request", target, good.id).disabled = state.coins < Market.POSTAGE


static func read(main, parent: VBoxContainer, row: Dictionary) -> void:
	var state: WorldState = main.state
	if row.medium == "request" and not row.has("archive"):
		var reply := Market.latest(state, row.source, row.id, ["letter"])
		if not reply.is_empty() and reply.jdn >= row.jdn:
			main._note(parent, I18n.t("ui.intel.received"))
			return
	main._note(parent, report(row))
	if row.has("archive") or row.medium == "request":
		return
	if row.medium == "verified":
		for i in range(state.notebook.size() - 1, -1, -1):
			var earlier: Dictionary = state.notebook[i]
			if earlier.kind != "quote" or earlier.id != row.id or earlier.source != row.source or earlier.jdn > row.jdn:
				continue
			if earlier.medium not in Market.REPORTS + Market.GUESSES + ["letter"]:
				continue
			main._note(parent, I18n.t("ui.intel.previous") % report(earlier))
			var delta := int(row.choice) - int(earlier.choice)
			var difference := I18n.t("ui.intel.same") if delta == 0 else I18n.t("ui.intel.up" if delta > 0 else "ui.intel.down") % Panels.money(absi(delta))
			main._note(parent, difference)
			break
	if row.medium in Market.REPORTS + Market.GUESSES + ["letter"]:
		var evidence := Market.latest(state, row.source, row.id, ["verified"])
		if not evidence.is_empty() and evidence.jdn >= row.jdn:
			main._note(parent, I18n.t("ui.intel.confirmed"))
		elif row.source == state.city and main._reading_checkpoint.is_empty() and CityLife.blocked_reason(state).is_empty():
			var verify: Button = main._action(parent, I18n.t("ui.intel.check"), func():
				if parent.is_visible_in_tree() and main._market.inquire(main.state, row.source, row.id, "inspect"):
					main._autosave()
					main._open_notebook(true))
			verify.set_meta("verify", row.id)
		else:
			main._note(parent, I18n.t("ui.intel.verify_there") % main._city_name(row.source))
