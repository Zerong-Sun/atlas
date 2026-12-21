extends RefCounted

const Case = preload("res://core/world/handoff_inquiry.gd")


static func available(state: WorldState) -> bool:
	return not Case.local(state).is_empty()


static func add(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	var offered := {}
	for line in Case.local(state):
		var key := "ui.handoff.%s." % line
		var note := "ui.field.handoff.%s." % line
		var heading := Panels.heading(I18n.t(key + "title"))
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(heading)
		var way := Case.choice(state, line)
		if way.is_empty():
			main._note(list, I18n.t(key + Case.ending(state, line)))
		for fact in ["ask", "look", "a", "b", "verify_a", "verify_b", "return_a", "return_b"]:
			if Case.seen(state, line, fact):
				main._note(list, I18n.t(note + fact + ".body"))
		for action in Case.actions(state, line):
			var label: String
			if action in ["a", "b"]:
				label = I18n.t("ui.handoff.commit") % [I18n.t(key + action), main._city_name(Case.stop(line, action))]
			elif action in ["ask", "look"]:
				label = I18n.t(key + action)
			else:
				label = I18n.t("ui.handoff.verify" if action.begins_with("verify_") else "ui.handoff.return") % I18n.t(key + "title")
			_button(main, list, label, line + "." + action, _act.bind(main, list, line, action))
		if not way.is_empty() and not Case.seen(state, line, "return_" + way):
			var verified := Case.seen(state, line, "verify_" + way)
			var dest: String = Case.STOPS[line][0] if verified else Case.stop(line, way)
			if not offered.has(dest) and JourneyGuide.valid(state, main.db, "city", dest):
				offered[dest] = true
				_button(main, list, I18n.t("ui.handoff.back" if verified else "ui.handoff.go") % main._city_name(dest),
					"city." + dest, main._track.bind("city", dest))
		# The original invitation never requires taking the optional errand.
		for next in Case.Log.HANDOFFS[line]:
			var opening := "ev-voyage-%s-1" % next
			if offered.has(opening) or not Case.ending(state, next).is_empty():
				continue
			var kind := "voyage" if state.once_fired.get(opening, false) else "lead"
			if JourneyGuide.valid(state, main.db, kind, opening):
				offered[opening] = true
				_button(main, list, I18n.t("ui.handoff." + kind) % I18n.t(main.db.get_record(opening).title),
					kind + "." + next, main._track.bind(kind, opening))


static func _button(main, list: VBoxContainer, label: String, id: String, action: Callable) -> void:
	var state: WorldState = main.state
	var button: Button = main._action(list, label, func():
		if list.is_visible_in_tree() and main.state == state and main._bag.get("section") == "handoff":
			action.call())
	button.set_meta("handoff", id)


static func _act(main, list: VBoxContainer, line: String, action: String) -> void:
	var focus := list.get_viewport().gui_get_focus_owner()
	if not Case.act(main.state, main.executor, line, action):
		return
	var keep_focus := focus != null and focus.get_parent() == list
	main._field_changed("handoff")
	if keep_focus:
		for button in list.get_children():
			if button is Button and str(button.get_meta("handoff", "")).begins_with(line + "."):
				button.grab_focus.call_deferred()
				return
