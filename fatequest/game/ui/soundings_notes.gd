extends RefCounted

const Case = preload("res://core/world/soundings.gd")
const Advice = preload("res://game/ui/road_advice.gd")
const Routes = preload("res://core/world/known_routes.gd")


static func add(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if state.city not in ["sofala", "kilwa"] or not CityLife.blocked_reason(state).is_empty():
		return
	var heading := Panels.heading(I18n.t("ui.soundings.title"))
	heading.name = "SoundingsTitle"
	list.add_child(heading)
	if state.city == "kilwa" and not Case.seen(state, "copy"):
		if Case.available(state, "copy"):
			var source := "spare"
			if Case.seen(state, "message"):
				source = "delivered"
			elif Case.seen(state, "memo"):
				source = "noted"
			main._note(list, I18n.t("ui.soundings." + source))
			_button(main, list, "copy")
		main._note(list, I18n.t("ui.soundings.early"))
		_fact(main, list, "trace")
		return
	if not Case.seen(state, "checked"):
		main._note(list, I18n.t("ui.soundings.question"))
	if state.city == "sofala":
		_passage(main, list)
		_sofala(main, list)
	else:
		_kilwa(main, list)
	var current := Case.guess(state)
	if not current.is_empty():
		main._note(list, I18n.t("ui.soundings.guess") % I18n.t("ui.soundings." + current))
		if Case.seen(state, "lines") or Case.seen(state, "tides"):
			main._note(list, I18n.t("ui.soundings.test_" + current))
	for key in ["water", "knots", "withdraw"]:
		_button(main, list, key)


static func _passage(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	var q := Case.passage(state, main.travel, main._care_work_days())
	if q.is_empty():
		return
	var place: String = main._city_name(q.destination)
	if q.known:
		var lines := PackedStringArray([I18n.t("ui.route_button_fmt") % [
			place, I18n.t("transport.ship.name"), q.days, Panels.money(q.cost)]])
		if q.opens == 0:
			lines.append(I18n.t("ui.soundings.open"))
		if q.ok:
			lines.append(I18n.t("ui.soundings.sailing") % [
				Advice.date(state.jdn), Advice.date(state.jdn + q.days), Advice.danger(q.risk)])
		for reason in q.reasons:
			lines.append(Advice.explain(reason, state, q.opens))
		if not q.work.is_empty():
			if q.work.days < q.work.requested:
				lines.append(I18n.t("ui.road_advice.stop"))
			var job := "ui.road_advice.work_care" if q.care else "ui.road_advice.work_fare"
			lines.append(I18n.t(job) % [
				I18n.t("ui.stay.job." + q.work.work.job), q.work.days, Panels.money(q.work.work.income)])
			lines.append(I18n.t("ui.road_advice.by") % [
				Advice.date(state.jdn + q.work.days), Panels.money(q.work.balance)])
		main._note(list, "\n".join(lines))
	var label := "passage" if q.known else "ask_passage"
	var button: Button = main._action(list, I18n.t("ui.soundings." + label) % place, func():
		if not _active(main, list, state):
			return
		if not q.known:
			if Routes.ask(main.travel, state, q.destination):
				main._refresh_hud()
				main._autosave()
				main._open_bag(true)
			return
		main._bag.layer.hide()
		main._close_city())
	button.set_meta("sounding", label)


static func _sofala(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if Case.seen(state, "checked"):
		main._note(list, I18n.t("ui.soundings.checked.result"))
		if Case.returned_again(state):
			main._note(list, I18n.t("ui.soundings.marked"))
		elif not Case.seen(state, "report"):
			main._note(list, I18n.t("ui.soundings.returned"))
			main._note(list, I18n.t("ui.soundings.unchanged"))
		_fact(main, list, "report")
		return
	if state.once_fired.get("ev-thread-sofala-return", false):
		main._note(list, I18n.t("ui.soundings.hook"))
	var tied := bool(state.flags.get("thread.choice.sofala.0", false))
	var probed := bool(state.flags.get("thread.choice.sofala.1", false))
	if tied != probed:
		main._note(list, I18n.t("ui.soundings.retied" if tied else "ui.soundings.probed"))
	main._note(list, I18n.t("ui.soundings.signed"))
	if not state.once_fired.get("ev-thread-sofala", false) and not state.once_fired.get("ev-thread-sofala-return", false):
		var local: Button = main._action(list, I18n.t("ui.soundings.local"), func():
			if _active(main, list, state) and not state.once_fired.get("ev-thread-sofala", false):
				main._on_site_chosen("ev-thread-sofala"))
		local.set_meta("sounding", "local")
	for key in Case.INSPECTIONS:
		_fact(main, list, key)
	_fact(main, list, "copy")
	_fact(main, list, "message")
	if not Case.seen(state, "copy") and not Case.seen(state, "message"):
		_fact(main, list, "memo")
	if JourneyGuide.valid(state, main.db, "city", "kilwa"):
		main._action(list, I18n.t("ui.track.track") % main._city_name("kilwa"), main._track.bind("city", "kilwa"))


static func _kilwa(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	var started := Case.seen(state, "lines") or Case.seen(state, "tides")
	main._note(list, I18n.t("ui.soundings.revisit" if started else "ui.soundings.first"))
	if Case.seen(state, "message"):
		main._note(list, I18n.t("ui.soundings.delivered"))
	if Case.seen(state, "trace"):
		main._note(list, I18n.t("ui.soundings.traced"))
	for key in Case.PROOFS:
		_fact(main, list, key)
	if started and not Case.seen(state, "checked"):
		main._note(list, I18n.t("ui.soundings.compare_lines" if Case.seen(state, "lines") else "ui.soundings.compare_water"))
	_fact(main, list, "checked")
	if Case.seen(state, "checked"):
		main._note(list, I18n.t("ui.soundings.compare_return"))
		if not Case.Logbook.started(state, Case.LEAD):
			main._note(list, I18n.t("ui.soundings.cargo"))
		var kind := "voyage" if Case.Logbook.started(state, Case.LEAD) else "lead"
		if JourneyGuide.valid(state, main.db, kind, Case.LEAD) and state.pursuit.get("id") != Case.LEAD:
			var title := I18n.t(main.db.get_record(Case.LEAD).title)
			var follow: Button = main._action(list, I18n.t("ui.handoff." + kind) % title,
				main._track.bind(kind, Case.LEAD))
			follow.set_meta("sounding", "cargo")
		if not Case.seen(state, "report") and JourneyGuide.valid(state, main.db, "city", "sofala"):
			main._action(list, I18n.t("ui.soundings.go_home"), main._track.bind("city", "sofala"))
		_passage(main, list)


static func _fact(main, list: VBoxContainer, key: String) -> void:
	if Case.seen(main.state, key):
		var note := "ui.field.journey.soundings_memo.body" if key == "memo" else "ui.soundings." + key + ".result"
		main._note(list, I18n.t(note))
	else:
		_button(main, list, key)


static func _active(main, list: VBoxContainer, state: WorldState) -> bool:
	return list.is_visible_in_tree() and main.state == state and main._reading_checkpoint.is_empty() \
		and list.has_node("SoundingsTitle") and CityLife.blocked_reason(state).is_empty()


static func _button(main, list: VBoxContainer, key: String) -> void:
	var state: WorldState = main.state
	if not Case.available(state, key):
		return
	var label := key
	if state.city == "kilwa" and key == "copy":
		label = "request" if Case.seen(state, "message") else "borrow"
	var button: Button = main._action(list, I18n.t("ui.soundings." + label), func():
		if not _active(main, list, state):
			return
		var count := state.notebook.size()
		if not Case.act(state, main.executor, key):
			return
		main._refresh_hud()
		main._autosave()
		main._open_bag(true)
		var title := list.get_node("SoundingsTitle")
		for i in range(count, state.notebook.size()):
			var row: Dictionary = state.notebook[i]
			main._note(list, preload("res://game/ui/journey_notebook.gd").notice(main, row.kind, row.id))
			list.move_child(list.get_child(-1), title.get_index() + 1)
		var scroll := list.get_parent() as ScrollContainer
		if scroll:
			scroll.ensure_control_visible.call_deferred(title))
	button.set_meta("sounding", key)
