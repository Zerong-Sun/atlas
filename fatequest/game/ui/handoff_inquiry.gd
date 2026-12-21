extends RefCounted

const Case = preload("res://core/world/handoff_inquiry.gd")


static func available(state: WorldState) -> bool:
	return not Case.local(state).is_empty()


static func add_pending(main, list: VBoxContainer) -> void:
	if not CityLife.blocked_reason(main.state).is_empty():
		return
	for line in Case.STOPS:
		follow(main, list, line)


static func follow(main, list: VBoxContainer, line: String) -> void:
	var state: WorldState = main.state
	var dest := Case.destination(state, line)
	if dest.is_empty() or not main._reading_checkpoint.is_empty() or not CityLife.blocked_reason(state).is_empty():
		return
	var label := I18n.t("ui.follow.return" if dest == Case.STOPS[line][0] else "ui.follow.check")
	if dest != state.city and not JourneyGuide.valid(state, main.db, "city", dest):
		return
	var button: Button = main._action(list, label % [I18n.t("ui.handoff." + line + ".title"), main._city_name(dest)], func():
		if main.state != state or Case.destination(state, line) != dest or not list.is_visible_in_tree():
			return
		if state.city == dest:
			main._open_field("handoff")
			for child in main._bag.list.get_children():
				if child is Button and str(child.get_meta("handoff", "")).begins_with(line + "."):
					child.grab_focus.call_deferred()
					break
		else:
			main._track("city", dest))
	button.set_meta("follow_up", line)


static func add(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	list.set_meta("handoff_generation", int(list.get_meta("handoff_generation", 0)) + 1)
	var offered := {}
	var kind := str(state.pursuit.get("kind", ""))
	var current := str(state.pursuit.get("id", ""))
	if kind in ["voyage", "lead"] and JourneyGuide.valid(state, main.db, kind, current):
		_button(main, list, I18n.t("ui.follow.resume") % I18n.t(main.db.get_record(current).title),
			kind + "." + current.get_slice("-", 2), main._track.bind(kind, current))
		offered[current] = true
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
		var dest := Case.destination(state, line)
		if not dest.is_empty():
			var verified: bool = dest == Case.STOPS[line][0]
			if not offered.has(dest) and JourneyGuide.valid(state, main.db, "city", dest):
				offered[dest] = true
				_button(main, list, I18n.t("ui.handoff.back" if verified else "ui.handoff.go") % main._city_name(dest),
					"city." + dest, main._track.bind("city", dest))
		# The original invitation never requires taking the optional errand.
		for next in Case.Log.HANDOFFS[line]:
			var opening := "ev-voyage-%s-1" % next
			if Case.Log.completed(state, opening):
				continue
			var event := main.db.get_record(opening) as Dictionary
			var target := "voyage" if Case.Log.started(state, opening) else "lead"
			if target == "lead" and state.city in event.when.cities:
				if offered.has("site." + next):
					continue
				offered["site." + next] = true
				_button(main, list, I18n.t("ui.follow.meet") % I18n.t(event.title),
					"site." + next, func(): main._field_site(opening))
			elif not offered.has(opening) and JourneyGuide.valid(state, main.db, target, opening):
				offered[opening] = true
				_button(main, list, I18n.t("ui.handoff." + target) % I18n.t(event.title),
					target + "." + next, main._track.bind(target, opening))
	_button(main, list, I18n.t("ui.follow.later"), "later", func(): main._bag.layer.hide())


static func _button(main, list: VBoxContainer, label: String, id: String, action: Callable) -> void:
	var state: WorldState = main.state
	var city := state.city
	var generation := int(list.get_meta("handoff_generation"))
	var button: Button = main._action(list, label, func():
		if not list.is_visible_in_tree() or main.state != state or state.city != city or main._bag.get("section") != "handoff":
			return
		if list.get_meta("handoff_generation") != generation or not CityLife.blocked_reason(state).is_empty():
			return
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
