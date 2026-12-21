extends RefCounted

const Port = preload("res://core/world/port_inquiry.gd")


static func available(state: WorldState) -> bool:
	return Port.available(state)


static func context_key(state: WorldState, event_id: String, result: bool) -> String:
	return Port.context_key(state, event_id, result)


static func _button(main, list: VBoxContainer, action: String) -> void:
	var state: WorldState = main.state
	if not Port.can(state, action):
		return
	var label := I18n.t("ui.port.action." + action)
	if action == "pay":
		label = label % [Panels.money(Port.FEE), Panels.money(state.coins - Port.FEE)]
	if action in ["wait", "workshop"]:
		var date := GameDate.new(state.jdn + (2 if action == "wait" else 1)).to_gregorian()
		label = label % [date.year, date.month, date.day]
	var button: Button = main._action(list, label, func():
		if not list.is_visible_in_tree() or main.state != state or main._bag.get("section") != "port":
			return
		if Port.act(state, main.executor, action):
			main._field_changed("port"))
	button.set_meta("port_action", action)


static func _fact(main, list: VBoxContainer, key: String) -> void:
	if Port.seen(main.state, key):
		main._note(list, I18n.t("ui.field.port." + key + ".body"))


static func _fold(main, list: VBoxContainer, label: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.hide()
	main._action(list, I18n.t("ui.port." + label), func(): group.visible = not group.visible)
	list.add_child(group)
	return group


static func add(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if not available(state):
		return
	main._note(list, I18n.t("ui.port.title"))
	if state.city == "fuju":
		_letter(main, list)
		return
	if state.city == "kilwa":
		main._note(list, I18n.t("ui.port.far"))
		_fact(main, list, "island")
		_button(main, list, "island")
		return
	if not Port.seen(state, "mark"):
		main._note(list, I18n.t("ui.port.question"))
		_fact(main, list, "crate")
		_button(main, list, "mark")
		return
	var reviewed := Port.seen(state, "review")
	if reviewed:
		_fact(main, list, "review")
		_letter(main, list)
	var evidence := _fold(main, list, "sources") if reviewed else list
	_fact(main, evidence, "mark")
	_fact(main, evidence, "mat")
	_button(main, evidence, "mat")
	_porter(main, evidence)
	_fact(main, evidence, "seller")
	_button(main, evidence, "seller")
	var ready := Port.seen(state, "seller") and Port.seen(state, "porter") and Port.seen(state, "mat")
	if ready:
		main._note(evidence, I18n.t("ui.port.conflict"))
	_worksheet(main, list, ready)
	_button(main, list, "review")
	for key in ["workshop", "song", "yuan", "memory"]:
		_fact(main, list, key)
		_button(main, list, key)
	_fact(main, list, "date_receipt")
	if Port.can(state, "date_office"):
		main._note(list, I18n.t("ui.port.order"))
		_button(main, list, "date_receipt")
		_button(main, list, "date_office")
	_fact(main, list, "date_office")


static func _porter(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	for omen in Port.OMENS:
		_fact(main, list, omen)
	if Port.seen(state, "porter"):
		var method := Port.choice(state, Port.METHODS)
		if not method.is_empty():
			main._note(list, I18n.t("ui.port.method." + method))
		_fact(main, list, "porter")
		return
	main._note(list, I18n.t("ui.port.shift"))
	_button(main, list, "cups")
	for method in Port.METHODS:
		if method == "pay" and state.coins < Port.FEE:
			main._note(list, I18n.t("ui.port.short") % Panels.money(Port.FEE - state.coins))
		else:
			_button(main, list, method)


static func _worksheet(main, list: VBoxContainer, ready: bool) -> void:
	var origin := Port.choice(main.state, Port.ORIGINS)
	var loading := Port.choice(main.state, Port.LOADINGS)
	main._note(list, I18n.t("ui.port.draft") % [
		I18n.t("ui.port.place." + ("empty" if origin.is_empty() else origin)),
		I18n.t("ui.port.place." + ("empty" if loading.is_empty() else loading))])
	if ready and not origin.is_empty() and not loading.is_empty():
		var key := "uncertain" if origin != "unknown" else "unloaded" if loading != "zayton" else "matched"
		main._note(list, I18n.t("ui.port." + key))
	var edits := list if origin.is_empty() or loading.is_empty() else _fold(main, list, "edit")
	for option in Port.ORIGINS + Port.LOADINGS:
		_button(main, edits, option)


static func _letter(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if Port.seen(state, "decline") or Port.seen(state, "reunion"):
		for key in ["decline", "reunion"]:
			_fact(main, list, key)
		return
	if not Port.seen(state, "post"):
		main._note(list, I18n.t("ui.port.offer"))
		_button(main, list, "post")
		_button(main, list, "decline")
		return
	if Port.replied(state):
		for key in ["answer", "late"]:
			_fact(main, list, key)
		_button(main, list, "reunion")
		return
	_fact(main, list, "post")
	var age := Port.letter_age(state)
	if age < 0:
		main._note(list, I18n.t("ui.port.undated"))
		_button(main, list, "repost")
	elif age < Port.LETTER_DAYS:
		main._note(list, I18n.t("ui.port.enroute") % (Port.LETTER_DAYS - age))
	else:
		main._note(list, I18n.t("ui.port.arrived" if age <= Port.LATE_DAYS else "ui.port.overdue"))
	if state.city == "fuju":
		for key in ["names", "wrong", "answer", "late"]:
			_fact(main, list, key)
			_button(main, list, key)
