extends RefCounted

const Story = preload("res://core/life/traveller_story.gd")


static func discover(main) -> void:
	var state: WorldState = main.state
	if not is_instance_valid(main._log) or not CityLife.blocked_reason(state).is_empty():
		return
	var unread := Story.unread(state)
	var reply := "reply" in Story.choices(state)
	if unread.is_empty() and not reply:
		return
	var key := [state.seed, unread.back() if not unread.is_empty() else "", reply]
	if main.get_meta("traveller_notice", []) != key:
		main.set_meta("traveller_notice", key)
		main._say(I18n.t("ui.family.post" if reply else "ui.family.notice"))


static func epilogue(main) -> String:
	var id := Story.decision(main.state)
	if id.is_empty():
		return ""
	if main.state.flags.has(Story.FLAG + "reply"):
		id = "reply"
	return I18n.gap() + _outcome(main.state, id) + "\n"


static func _body(id: String) -> String:
	return I18n.t("ui.field." + Story.PREFIX + id + ".body")


static func _outcome(state: WorldState, id: String) -> String:
	var work := Story.craft(state)
	if id in ["apprentice", "hire", "teach"] and state.flags.has(Story.FLAG + work):
		return _body(work) + "\n" + _body(id)
	return _body(id)


static func add_to_bag(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if Story.stage(state) == 0:
		return
	var box := VBoxContainer.new()
	box.hide()
	var key := "ui.family.open"
	if "reply" in Story.choices(state):
		key = "ui.family.post"
	elif not Story.unread(state).is_empty():
		key = "ui.family.new"
	var toggle: Button = main._action(list, I18n.t(key), func():
		if not box.is_inside_tree() or not main._bag.layer.visible or main.state != state:
			return
		box.visible = not box.visible
		if box.visible:
			_render(main, box, true))
	toggle.set_meta("family", "open")
	list.add_child(box)


static func _render(main, box: VBoxContainer, opening := false) -> void:
	var state: WorldState = main.state
	for node in box.get_children():
		box.remove_child(node)
		node.queue_free()
	var readable: bool = main._reading_checkpoint.is_empty() and CityLife.blocked_reason(state).is_empty()
	if opening and readable and Story.resolve(state, main.executor, "read"):
		main._autosave()
		main._note(box, I18n.t("ui.family.saved"))
	for id in Story.discoveries(state):
		main._note(box, _body(id))
	var chosen := Story.decision(state)
	if not chosen.is_empty():
		main._note(box, _outcome(state, chosen))
		if state.flags.has(Story.FLAG + "reply"):
			main._note(box, _body("reply"))
		elif chosen == "send":
			var days := 14 + int(state.memory_days.get(Story.FLAG + "send", 0)) - state.days_elapsed
			if days > 0:
				main._note(box, I18n.t("ui.family.wait") % days)
	var choices := Story.choices(state)
	if not readable or choices.is_empty():
		return
	if chosen.is_empty():
		main._note(box, I18n.t("ui.family.trade." + state.character.archetype_id))
		main._note(box, I18n.t("ui.family.age." + Story.profession(state)))
	for id in choices:
		var button: Button = main._action(box, I18n.t("ui.family.act." + id), _choose.bind(main, box, state, id))
		button.set_meta("family", id)
		button.disabled = id == "send" and state.coins < 50


static func _choose(main, box: VBoxContainer, state: WorldState, id: String) -> void:
	if not box.is_visible_in_tree() or main.state != state or not main._reading_checkpoint.is_empty():
		return
	if not Story.resolve(state, main.executor, id):
		return
	main._refresh_hud()
	main._sync_city_status()
	main._autosave()
	main._open_bag(false, _outcome(state, id) + "\n" + I18n.t("ui.family.saved"))
