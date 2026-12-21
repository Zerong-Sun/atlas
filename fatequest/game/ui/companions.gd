extends RefCounted

const Rules = preload("res://core/retainer/companions.gd")
const Stay = preload("res://core/city/city_life.gd")
const Advice = preload("res://game/ui/road_advice.gd")


static func member(main, list: VBoxContainer, companion: Dictionary) -> void:
	var rid: String = companion.id
	var rec: Dictionary = main.db.get_record(rid)
	var pair := Rules.errand(rec)
	if pair.is_empty():
		return
	var stage := Rules.status(main.state, rid)
	var dest: String = main._city_name(pair[0])
	match stage:
		"offered":
			if main.state.city == pair[0]:
				return
			main._note(list, I18n.t("ui.company.ask." + pair[1]) % dest)
			var actions := HFlowContainer.new()
			list.add_child(actions)
			for agree in [true, false]:
				var label := I18n.t("ui.company.promise" if agree else "ui.company.refuse")
				var btn := Panels.styled_button(label, _answer.bind(main, list, actions, rid, agree))
				btn.set_meta("promise" if agree else "refuse", rid)
				btn.disabled = not Stay.blocked_reason(main.state).is_empty() \
					or (agree and not Rules.within_reach(main.travel, main.state.city, pair[0]))
				actions.add_child(btn)
		"done":
			main._note(list, I18n.t("ui.company.secret." + pair[1]))
		_:
			main._note(list, I18n.t("ui.company." + stage) % dest)


static func _answer(main, list: Control, actions: Control, rid: String, agree: bool) -> void:
	if not list.is_visible_in_tree() or actions.is_queued_for_deletion():
		return
	if Rules.answer(main.state, main.executor, main._roster, main.travel, rid, agree):
		main._refresh_hud()
		main._autosave()
		main._open_party()


static func history(main, list: VBoxContainer) -> void:
	for rec in main.db.get_table("retainers"):
		if main._roster.has(main.state, rec.id):
			continue
		if main.state.flags.has("party.out." + rec.id):
			var reason := Rules.leaving_reason(main.state, rec.id)
			if not reason.is_empty():
				main._note(list, I18n.t(rec.name) + " · " + I18n.t("ui.company." + reason))
		if Rules.status(main.state, rec.id) == "done" and not Rules.errand(rec).is_empty():
			main._note(list, I18n.t(rec.name) + " · " + I18n.t("ui.company.secret." + Rules.errand(rec)[1]))


static func arrive(main) -> void:
	for event in Rules.arrive(main.state, main.executor, main._roster):
		var rec: Dictionary = main.db.get_record(event.id)
		var message := I18n.t("ui.company." + event.kind)
		if event.kind == "warned":
			message = message % main._city_name(Rules.errand(rec)[0])
		main._say(I18n.t(rec.name) + " · " + message)


static func preparation(main, panel: VBoxContainer, route: Dictionary, origin: int) -> void:
	if not Stay.blocked_reason(main.state).is_empty():
		return
	var details := VBoxContainer.new()
	var prepared := PackedStringArray()
	for action in Rules.PRICES:
		if Rules.ready(main.state, route, action):
			prepared.append(I18n.t("ui.company.ready." + action))
	var caption := I18n.t("ui.company.prepare")
	if not prepared.is_empty():
		caption += " · " + I18n.list(prepared)
	var toggle: Button = main._action(panel, caption, func(): details.visible = not details.visible)
	toggle.set_meta("prepare", route.id)
	panel.add_child(details)
	details.hide()
	main._note(details, I18n.t("ui.company.terms"))
	if Rules.ready(main.state, route, "ask"):
		for hazard in route.get("hazards", []):
			main._note(details, I18n.t("ui.company.report." + str(hazard)))
		for mode in route.modes:
			var quote: Dictionary = main.travel.availability(route, main.state, main.clock.month(), mode)
			if quote.ok:
				main._note(details, I18n.t("transport.%s.name" % mode) + " · " + Advice.danger(quote.risk))
	for action in Rules.PRICES:
		if Rules.ready(main.state, route, action):
			continue
		var text := I18n.t("ui.company.prepare." + action) % Panels.money(Rules.PRICES[action])
		var btn: Button = main._action(details, text, _prepare.bind(main, route, action, origin, details, toggle))
		btn.set_meta(action, route.id)
		btn.disabled = not Rules.can_prepare(main.state, main.travel, route, action)


static func _prepare(main, route: Dictionary, action: String, origin: int, details: Control, toggle: Button) -> void:
	if not details.is_visible_in_tree() or details.is_queued_for_deletion() or not toggle.is_inside_tree():
		return
	if not Rules.prepare(main.state, main.executor, main.travel, route, action):
		return
	main._refresh_hud()
	main._sync_city_status()
	main._autosave()
	main._show_roads(origin)
	for btn in main._panel.get_children():
		if btn.get_meta("prepare", "") == route.id and not btn.is_queued_for_deletion():
			btn.pressed.emit()
			btn.call_deferred("grab_focus")
			break
