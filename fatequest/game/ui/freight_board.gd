extends RefCounted

const Road = preload("res://game/ui/road_advice.gd")


static func summary(db: ContentDb, order: Dictionary) -> String:
	var text := I18n.t("ui.freight.summary") % [I18n.t(db.get_record(order.id).name),
		I18n.t(db.get_record(order.origin).name), I18n.t(db.get_record(order.target).name),
		Road.date(order.issued), Road.date(order.due), Panels.money(order.net)]
	if order.has("fitting_due"):
		text += "\n"+I18n.t("depth.signed") % [Road.date(order.fitting_due),Panels.money(order.net+Market.Freight.FITTING)]
	return text


static func passage(db: ContentDb, state: WorldState, order: Dictionary, quote: Dictionary) -> String:
	var name := I18n.t(db.get_record(order.id).name)
	var days := int(order.due) - state.jdn - int(quote.days)
	if days < 0:
		return I18n.t("ui.freight.too_late") % [name, -days]
	if order.target != quote.destination:
		var detour := I18n.t("ui.freight.detour") % [name, I18n.t(db.get_record(order.target).name), days]
		if order.has("fitting_due"):
			detour += "\n"+I18n.t("depth.detour") % Road.date(order.fitting_due)
		return detour
	var basis: Dictionary = state.purchases[order.id]
	var arrival: int = state.jdn + quote.days
	var balance := Market.Freight.guaranteed(order,arrival) - int(basis.unit) - int(quote.cost)
	if order.has("fitting_due"):
		return I18n.t("depth.trip") % [Road.date(order.fitting_due),I18n.t("depth.yes" if arrival <= order.fitting_due else "depth.no"),Panels.money(balance)]
	return I18n.t("ui.freight.passage") % [name, days, Panels.money(balance)]


static func _line(parent: Control, text: String, strong := false) -> void:
	var label := Panels.label(text, UiScale.body() if strong else UiScale.ui(),
		Palette.ink() if strong else Palette.ink_soft())
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


static func _button(view, row: Dictionary, action: String, label: String) -> void:
	var btn := Panels.styled_button(label, Callable())
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.set_meta("trade_action", action)
	btn.set_meta("good_id", row.id)
	btn.pressed.connect(func():
		if btn.is_visible_in_tree():
			view.freight_action(row, action))
	view._freight.add_child(btn)


static func show(view) -> void:
	var board: VBoxContainer = view._freight
	for child in board.get_children():
		board.remove_child(child)
		child.queue_free()
	var db: ContentDb = view.db
	var state: WorldState = view.state
	var order := Market.Freight.active(state)
	if not order.is_empty():
		_line(board, summary(db, order), true)
		_line(board, I18n.t("ui.freight.remaining") % (int(order.due) - state.jdn))
		if state.city == order.target:
			var sale: Dictionary = view.market.sale_quote(db.get_record(order.id), view._city,
				state.jdn, state.seed, state.purchases[order.id])
			_line(board, I18n.t("ui.freight.breakdown") % [Panels.money(int(sale.net) - int(sale.top_up)),
				Panels.money(sale.top_up)])
			_button(view, order, "deliver", I18n.t("ui.freight.deliver") % Panels.money(sale.net))
		_line(board, I18n.t("ui.freight.rules"))
		_button(view, order, "cancel", I18n.t("ui.freight.cancel"))
		return
	var rows := Market.Freight.offers(view.market, state)
	if rows.is_empty():
		_line(board, I18n.t("ui.freight.empty"))
		return
	_line(board, I18n.t("ui.freight.rules"))
	_line(board, I18n.t("ui.freight.mail") % Panels.money(Market.Freight.LETTER_PREMIUM))
	for row in rows:
		var good := db.get_record(row.id)
		var card := PanelContainer.new()
		Panels.apply_card(card, "notice")
		board.add_child(card)
		var content := VBoxContainer.new()
		card.add_child(content)
		_line(content, I18n.t("ui.freight.route") % [I18n.t(good.name), I18n.t(db.get_record(row.target).name),
			Panels.money(row.margin)], true)
		_line(content, I18n.t("ui.freight.trip") % [I18n.t(db.get_record(row.mode).name), row.days,
			Road.danger(row.risk), Road.date(row.due)])
		_line(content, I18n.t("ui.freight.price") % [Panels.money(row.cost), Panels.money(row.fare),
			Panels.money(row.net), good.bulk])
		if row.letter:
			_line(content, I18n.t("ui.freight.premium") % Panels.money(Market.Freight.LETTER_PREMIUM))
		var action := I18n.t("ui.freight.held") if row.held else I18n.t("ui.freight.buy") % Panels.money(row.cost)
		_button(view, row, "sign", action)
		var urgent := Market.Freight.express(row)
		_button(view, row, "express", I18n.t("ui.freight.express") % [action, Road.date(urgent.due),
			Panels.money(urgent.net), Panels.money(urgent.margin)])
