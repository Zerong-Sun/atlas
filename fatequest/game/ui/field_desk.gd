extends RefCounted

const Games = preload("res://core/minigames/city_games.gd")
const East = preload("res://core/world/east_inquiry.gd")
const Port = preload("res://core/world/port_inquiry.gd")
const Handoff = preload("res://core/world/handoff_inquiry.gd")
const VIEWS := {
	"east":preload("res://game/ui/east_inquiry.gd"),
	"port":preload("res://game/ui/port_inquiry.gd"),
	"handoff":preload("res://game/ui/handoff_inquiry.gd"),
}


static func sections(state: WorldState) -> Array[String]:
	var out: Array[String] = []
	for id in VIEWS:
		if VIEWS[id].available(state):
			out.append(id)
	if state.city in Games.Dice.LIMITS or state.city == "kinsay":
		if CityLife.blocked_reason(state).is_empty():
			out.append("crew")
	if state.city == "zayton" and not East.examining(state) and "port" in out:
		out.erase("port")
		out.push_front("port")
	if "handoff" in out:
		for line in Handoff.local(state):
			if Handoff.destination(state, line) == state.city:
				out.erase("handoff")
				out.push_front("handoff")
				break
	return out


static func context(state: WorldState, id: String, result: bool) -> String:
	var parts := PackedStringArray()
	for source in [East, Port, Handoff]:
		# Leave the farewell intact. The next invitation waits on the quay.
		if source == Handoff and result:
			continue
		var key: String = source.context_key(state, id, result)
		if not key.is_empty():
			parts.append(I18n.t(key))
	return "\n".join(parts)


static func show_section(main, section: String, refresh: bool) -> void:
	var available := sections(main.state)
	if available.is_empty() or not main._reading_checkpoint.is_empty():
		return
	if section not in available:
		section = available.front()
	var bag: Dictionary = main._bag
	var list: VBoxContainer = bag.list
	var scroll := list.get_parent() as ScrollContainer
	var offset := scroll.scroll_vertical if refresh else 0
	var focus := list.get_viewport().gui_get_focus_owner()
	var index := focus.get_index() if refresh and focus != null and focus.get_parent() == list else -1
	var receipts := PackedStringArray()
	if refresh:
		for i in range(bag.get("read_count", 0), main.state.notebook.size()):
			var row: Dictionary = main.state.notebook[i]
			if row.kind in ["field", "lead"]:
				receipts.append(main.NotebookView.notice(main, row.kind, row.id))
	bag["read_count"] = main.state.notebook.size()
	bag["section"] = section
	bag.title.text = I18n.t("ui.field.desk") + I18n.gap() + main._city_name(main.state.city)
	bag.switch_view.text = I18n.t("ui.notebook.title")
	bag.search.hide()
	bag.purse.visible = not receipts.is_empty()
	bag.purse.text = "\n".join(receipts)
	bag.erase("entries")
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if available.size() > 1:
		var tabs := HFlowContainer.new()
		list.add_child(tabs)
		for id in available:
			var button := Panels.styled_button(I18n.t("ui.field.tab." + id), main._open_field.bind(id))
			button.disabled = id == section
			tabs.add_child(button)
	if section == "crew":
		_crew(main, list)
	else:
		VIEWS[section].add(main, list)
	if not bag.layer.visible:
		main.FolioMotion.present(bag.layer)
	scroll.set_deferred("scroll_vertical", offset)
	if section in ["port", "crew"] and index >= 0:
		var next: Button
		for child in list.get_children():
			if child is Button and (next == null or absi(child.get_index() - index) < absi(next.get_index() - index)):
				next = child
		if next != null:
			next.grab_focus.call_deferred()
	# Focus changes during layout can precede the scroll range update.
	var adjust := _keep_visible.bind(scroll)
	if not main.get_tree().process_frame.is_connected(adjust):
		main.get_tree().process_frame.connect(adjust, CONNECT_ONE_SHOT)


static func _keep_visible(scroll: ScrollContainer) -> void:
	if not is_instance_valid(scroll) or not scroll.is_visible_in_tree():
		return
	var target := scroll.get_viewport().gui_get_focus_owner()
	if target != null and scroll.is_ancestor_of(target):
		scroll.ensure_control_visible(target)


static func _crew(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	var facts := ["port.crate"] if state.city == "kinsay" else ["journey.sailing"]
	if state.city == "zayton":
		facts.append("journey.echo")
	for id in facts:
		if state.flags.get("field." + id, false):
			main._note(list, I18n.t("ui.field." + id + ".body"))
		else:
			var action: Button = main._action(list, I18n.t("ui.field." + id.get_slice(".", 1)), func():
				if not list.is_visible_in_tree() or state != main.state or main._bag.get("section") != "crew":
					return
				var effect := {"op":"field_note", "id":id, "reason":"ask-the-crew"}
				if main.executor.execute(state, [effect]).rejected.is_empty():
					main._field_changed("crew"))
			action.set_meta("crew", id)


static func epilogue(main) -> String:
	var lines := PackedStringArray()
	var changed := ""
	var person := ""
	var revision := false
	for row in main.state.notebook:
		if row.kind != "field":
			continue
		if row.id == "journey.detour":
			lines.append(I18n.t("ui.field.detour") % main._city_name(row.city))
		if row.id == "port.revised":
			revision = true
		if row.id in ["port.review", "east.solved_a", "east.solved_b"]:
			changed = row.id
		if row.id in ["port.reunion", "east.home_a", "east.home_b"] or ".return_" in row.id:
			person = row.id
	if revision:
		lines.append(I18n.t("ui.field.port.revised.body"))
	for id in [changed, person]:
		if not id.is_empty() and I18n.has("ui.field." + id + ".body"):
			lines.append(I18n.t("ui.field." + id + ".body"))
	return "" if lines.is_empty() else "\n\n" + "\n".join(lines)


## Only join a result to its own authored successor. The source decision
## remains in the notebook and can be read again without running effects.
static func joined_result(main, next_id: String) -> String:
	if not main.state.flags.get("reading.join", false):
		return ""
	for i in range(main.state.notebook.size() - 1, -1, -1):
		var row: Dictionary = main.state.notebook[i]
		if row.kind != "event":
			continue
		var source: Dictionary = main.db.get_record(row.id)
		if row.choice < 0 or row.choice >= source.get("choices", []).size():
			return ""
		var choice: Dictionary = source.choices[row.choice]
		var key: String = choice.get("resultText", "")
		if key.is_empty() or not I18n.has(key):
			return ""
		for effect in choice.get("effects", []):
			if effect.op == "queue_event" and effect.value == next_id:
				var lines := [I18n.t(key)]
				if not choice.get("next", "").is_empty():
					lines.append(I18n.t(choice.next))
				lines.append(main.NotebookView.receipt(main, row.id, row.choice))
				return "\n".join(lines)
		return ""
	return ""


## The first purchase and the follow-up can concern different goods.
## Check the actual queued action, never infer it from current cargo.
static func town_source(db: ContentDb, state: WorldState, id: String) -> Dictionary:
	if id != "ev-" + state.city + "-a-followup":
		return {}
	var prior := id.trim_suffix("-followup")
	for i in range(state.notebook.size()-1,-1,-1):
		var row: Dictionary = state.notebook[i]
		if row.kind != "event" or row.id != prior or row.city != state.city:
			continue
		var choices: Array = db.get_record(prior).get("choices", [])
		var index: int = row.get("choice",-1)
		if index < 0 or index >= choices.size():
			return {}
		var action: Dictionary = choices[index]
		for effect in action.get("effects",[]):
			if effect.op == "queue_event" and effect.value == id:
				return action
		break
	return {}


static func prepare_reading(main, ev: Dictionary) -> void:
	var dialog = main._dialog
	dialog.field_context = context(main.state, ev.id, false)
	dialog.comparison.open(ev.id, main.state.flags)
	if ev.has("sender"):
		var origin: String = "mail."+str(ev.sender)+"."+ev.id.get_slice(":",1)
		if I18n.has(origin):
			dialog.field_context = (dialog.field_context+"\n"+I18n.t(origin)).strip_edges()
	var earlier := preload("res://core/narrative/scene_work.gd").comparison_id(ev.id, "4")
	if not earlier.is_empty() and main.state.flags.get("field."+earlier, false):
		dialog.field_context = (dialog.field_context + "\n" + I18n.t(earlier+".echo")).strip_edges()
	if ev.id == main.state.active_event:
		var joined := joined_result(main, ev.id)
		if not joined.is_empty():
			dialog.field_context = joined + "\n" + dialog.field_context
	dialog.companion_present = main.state.retainers.any(func(person): return person.get("present", true))
	dialog.join_results = main.state.flags.get("reading.join", false)
