extends RefCounted

const Case = preload("res://core/world/soundings.gd")


static func add(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if state.city not in ["sofala", "kilwa"] or not CityLife.blocked_reason(state).is_empty():
		return
	var heading := Panels.heading(I18n.t("ui.soundings.title"))
	heading.name = "SoundingsTitle"
	list.add_child(heading)
	if state.city == "kilwa" and not Case.seen(state, "copy"):
		if Case.available(state, "copy"):
			main._note(list, I18n.t("ui.soundings.spare"))
			_button(main, list, "copy")
		main._note(list, I18n.t("ui.soundings.early"))
		_fact(main, list, "trace")
		return
	main._note(list, I18n.t("ui.soundings.question"))
	if state.city == "sofala":
		_sofala(main, list)
	else:
		_kilwa(main, list)
	var current := Case.guess(state)
	if not current.is_empty():
		main._note(list, I18n.t("ui.soundings.guess") % I18n.t("ui.soundings." + current))
	for key in ["water", "knots", "withdraw"]:
		_button(main, list, key)


static func _sofala(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if Case.seen(state, "checked"):
		if not Case.seen(state, "report"):
			main._note(list, I18n.t("ui.soundings.returned"))
		_fact(main, list, "report")
		return
	var prior := state.once_fired.get("ev-thread-sofala-return", false) as bool
	main._note(list, I18n.t("ui.soundings.familiar" if prior else "ui.track.rope"))
	for key in Case.INSPECTIONS:
		_fact(main, list, key)
	_fact(main, list, "copy")
	_fact(main, list, "message")
	var destination: String = main._city_name("kilwa")
	if Case.seen(state, "copy"):
		main._action(list, I18n.t("ui.track.track") % destination, main._track.bind("city", "kilwa"))
	main._action(list, I18n.t("ui.soundings.passage") % destination, func():
		main._bag.layer.hide()
		main._close_city())


static func _kilwa(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	var started := Case.seen(state, "lines") or Case.seen(state, "tides")
	main._note(list, I18n.t("ui.soundings.revisit" if started else "ui.soundings.first"))
	if Case.seen(state, "trace"):
		main._note(list, I18n.t("ui.soundings.traced"))
	for key in Case.PROOFS:
		_fact(main, list, key)
	_fact(main, list, "checked")
	if Case.seen(state, "checked") and not state.once_fired.get(Case.LEAD, false):
		main._note(list, I18n.t("ui.soundings.cargo"))


static func _fact(main, list: VBoxContainer, key: String) -> void:
	if Case.seen(main.state, key):
		main._note(list, I18n.t("ui.soundings." + key + ".result"))
	else:
		_button(main, list, key)


static func _button(main, list: VBoxContainer, key: String) -> void:
	if not Case.available(main.state, key):
		return
	var label := "borrow" if main.state.city == "kilwa" and key == "copy" else key
	var button: Button = main._action(list, I18n.t("ui.soundings." + label), func():
		var count: int = main.state.notebook.size()
		if not list.is_visible_in_tree() or not Case.act(main.state, main.executor, key):
			return
		main._refresh_hud()
		main._autosave()
		main._open_bag(true)
		var title := list.get_node("SoundingsTitle")
		for i in range(count, main.state.notebook.size()):
			var row: Dictionary = main.state.notebook[i]
			main._note(list, preload("res://game/ui/journey_notebook.gd").notice(main, row.kind, row.id))
			list.move_child(list.get_child(-1), title.get_index() + 1)
		var scroll := list.get_parent() as ScrollContainer
		if scroll:
			scroll.ensure_control_visible.call_deferred(list.get_node("SoundingsTitle")))
	button.set_meta("sounding", key)
