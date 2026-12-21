extends SceneTree

const Guide = preload("res://core/world/journey_guide.gd")
const Stay = preload("res://core/city/city_life.gd")
var failures := 0
var checks := 0
var main


func _init() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ", message)
		failures += 1


func frames() -> void:
	for i in 4:
		await process_frame


func fresh(city: String, role: String) -> WorldState:
	var s := WorldState.new()
	s.city = city
	s.visited.append(city)
	s.seed = "departure"
	s.character = {"archetype_id": role}
	s.jdn = GameDate.from_gregorian(1291, 12, 31).jdn
	return s


func relationships() -> void:
	var total := 0
	for role in main.db.get_table("archetypes"):
		var goal: Dictionary = role.goal
		if goal.type != "network":
			continue
		total += 1
		var target := String(goal.target)
		var s := fresh(target, role.id)
		var event := "ev-thread-" + target
		s.flags["trade.network"] = true
		s.once_fired["ev-trade:%s:share:elsewhere" % role.id] = true
		check(not Guide.achieved(s, goal), "arrival or unrelated trade " + role.id)
		var tip := Guide.next_step(s, main.db.get_record(target), main.db, main.conditions,
			main.travel, {}, WorldClock.new(s.jdn).month())
		check(tip.get("site") == event, "meeting suggested " + role.id)
		for stage in ["cash", "share"]:
			var trade := s.duplicate_state()
			trade.once_fired["ev-trade:%s:%s:%s" % [role.id, stage, target]] = true
			check(Guide.achieved(trade, goal), "local favour " + role.id)
		var old := SaveGame.serialize(s, WorldClock.new(s.jdn))
		old.state.erase("city_life")
		old.state.once_fired[event] = true
		var restored: WorldState = SaveGame.deserialize(SaveGame._seal(old)).state
		check(Guide.achieved(restored, goal) and restored.city_life.has("ending"), "old meeting " + target)
		check(Guide._goal_distances(main.db, restored).is_empty(), "stop routing to completed goal")
		var recruit = main.executor.execute(s, [{"op":"recruit", "value":"guide", "reason":"test"},
			{"op":"dismiss", "value":"guide", "reason":"test"}])
		check(recruit.applied.size() == 2 and Guide.achieved(s, goal), "parting keeps meeting")
		s.character.goal = {"target":"tauris", "type":"reach"}
		check(Guide.goal_for(s, main.db) == s.character.goal, "itinerary takes precedence")
	check(total == 4, "network roles")


func shift(s: WorldState, offer: Dictionary) -> bool:
	return not main.executor.execute(s, [{"op":"day_work", "value":offer, "reason":"test"}]).applied.is_empty()


func limits() -> void:
	var s := fresh("accon", "merchant")
	var road: Dictionary = main.db.get_record("rt-accon-damascus")
	check(main.travel.preparation_days(road, s) == 0, "no suggestion for unknown route")
	s.revealed[road.id] = 1
	check(main.travel.preparation_days(road, s) == 92, "leap-year opening")
	var quote := Stay.day_quote(s, 92)
	var altered := quote.duplicate()
	altered.income += 100
	check(not shift(s, altered) and s.coins == 0, "forged pay")
	s.pending_events.append("ev-thread-accon")
	check(not shift(s, quote), "pending event blocks work")
	s.pending_events.clear()
	check(shift(s, quote) and not shift(s, quote), "one settlement per quote")
	check(s.coins == 11650 and s.days_elapsed == 92 and s.reputation("city", s.city) == 0, "prorated pay")
	check(main.travel.preparation_days(road, s) == 0, "no work needed")
	for invalid in [-1,0,367]:
		check(Stay.day_quote(s, invalid).is_empty(), "invalid duration")
	for archetype in main.db.get_table("archetypes"):
		s.character.archetype_id = archetype.id
		for amount in [1, 100, 1200, 2300, 4699]:
			var days := Stay.days_to_earn(s, amount)
			check(Stay.day_quote(s, days).income >= amount and (days == 1 or
				Stay.day_quote(s, days-1).income < amount), "minimal whole days " + archetype.id)


func press_shift(key: String) -> void:
	for child in main._panel.get_children():
		if child is Button and child.get_meta("day_work", "") == key:
			check(child.is_visible_in_tree() and not child.disabled, "available shift " + key)
			var date: int = main.state.jdn
			main._panel_scroll.ensure_control_visible(child)
			await frames()
			check(main._panel_scroll.get_global_rect().intersects(child.get_global_rect()), "scroll to shift")
			if key == "care":
				child.grab_focus()
				await frames()
				check(child.has_focus(), "keyboard focus")
				for down in [true, false]:
					var enter := InputEventKey.new()
					enter.keycode = KEY_ENTER
					enter.pressed = down
					root.push_input(enter, true)
			else:
				var point: Vector2 = child.get_global_rect().intersection(main._panel_scroll.get_global_rect()).get_center()
				var motion := InputEventMouseMotion.new()
				motion.position = point
				root.push_input(motion, true)
				for down in [true, false]:
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = down
					click.position = point
					root.push_input(click, true)
			check(main.state.jdn > date, "input dispatched " + key + " " + I18n.t("ui.back_to_city"))
			var balance: int = main.state.coins
			child.pressed.emit()
			check(main.state.jdn > date and main.state.coins == balance, "single activation " + key)
			return
	check(false, "missing button " + key)


func play(lang: String) -> void:
	I18n.load_lang(lang)
	main._restyle_all()
	main.state = fresh("accon", "merchant")
	var s: WorldState = main.state
	main.clock = WorldClock.new(s.jdn)
	var road := "rt-accon-damascus"
	s.revealed[road] = 1
	s.life.stage = "strained"
	s.life.vitality = 55
	main._show_roads()
	await frames()
	await press_shift("care")
	await frames()
	check(s.days_elapsed == 10 and s.coins == 1250, "exact medical shortfall")
	for child in main._panel.get_children():
		if child is Button and child.text == I18n.t("ui.life.seek_care") % [12, 5]:
			child.pressed.emit()
			break
	await frames()
	check(s.life.stage == "stable" and s.coins == 50, "treatment applied")
	await press_shift(road)
	await frames()
	check(main.clock.month() == 4 and s.days_elapsed == 92, "first open day")
	check(main._load("auto"), "load after work")
	await frames()
	check(main.state.coins == s.coins and Stay.work_history(main.state).size() == 2, "wages persisted")
	check(main.travel.availability(main.db.get_record(road), main.state, main.clock.month(), "foot").ok, "can depart")
	main.state = fresh("zayton", "merchant")
	main.clock = WorldClock.new(main.state.jdn)
	main._open_city()
	await frames()
	main._on_site_chosen("ev-thread-zayton")
	await frames()
	main._dialog._choices.get_child(0).pressed.emit()
	await frames()
	check(main._load("auto") and main._dialog.is_result_page(), "meeting result restored")
	main._on_event_dismissed()
	await frames()
	var line := I18n.t("ui.guide.goal_connected") % main._city_name("zayton")
	check(main._city_view._guide.text.contains(line), "completed in city " + lang)
	main._open_bag()
	await frames()
	var goal_label := main._bag.list.get_node_or_null("TravelGoal") as Label
	check(goal_label != null and goal_label.text == line, "completed in bag " + lang)
	main._bag.layer.hide()


# Produced with the P1 serializer at d298763, after the Zayton meeting
# and the second option in Malindi. No altered fields or regenerated seal.
func upgrade() -> void:
	var old := SaveGame._read_path("res://tests/fixtures/save_p1.json")
	check(main._restore_document(old), "load real P1 document")
	await frames()
	var s: WorldState = main.state
	check(s.coins == 16250 and s.city == "malindi" and main._dialog.is_result_page(), "P1 checkpoint")
	check(Guide.achieved(s, Guide.goal_for(s, main.db)), "prior relationship kept")
	check(main._dialog._result_key == old.extra.reading.result, "P1 result")
	main._on_event_dismissed()
	await frames()
	var next: Dictionary = main.db.get_record("ev-voyage-coast8-2b")
	var destination: String = next.when.cities[0]
	var moved := false
	for route in main.travel.routes_from(s.city):
		if main.travel.other_end(route, s.city) != destination:
			continue
		for mode in route.modes:
			if main.travel.availability(route, s, main.clock.month(), mode).ok:
				var trip: Dictionary = main.travel.depart(route, mode, s, main.rng)
				moved = trip.ok
				break
		if moved:
			break
	check(moved and s.city == destination, "depart on saved branch")
	if not moved:
		return
	main.clock = WorldClock.new(s.jdn)
	var gold := s.coins
	check(main._save("auto") and main._load("auto"), "reopen new save mid-journey")
	await frames()
	check(main.state.coins == gold and main.state.city == destination, "no duplicate fare")
	check(main.conditions.evaluate(next.when, main.state, main._ctx()), "correct second scene after migration")


func run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit") and not OS.get_user_data_dir().get_file().begins_with("fatequest-playtest-user-"):
		printerr("Run through the isolated playtest runner")
		quit(2)
		return
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	var prior := "res://tests/fixtures/save_p1.json"
	var source := FileAccess.get_file_as_string(prior)
	check(not SaveGame.import_previous_auto("res://tests/fixtures/save_v1.json"), "reject unsupported source")
	check(SaveGame.import_previous_auto(prior), "copy valid P1 to an empty profile")
	check(not SaveGame.import_previous_auto(prior), "existing P2 slot protected")
	check(SaveGame.read("auto").extra.reading.event == "ev-voyage-coast8-1", "checkpoint copied")
	check(source == FileAccess.get_file_as_string(prior), "P1 untouched")
	main._begin(main.db.get_record("merchant"))
	# We switch directly to Acre below. Cancel the opening city animation,
	# which owns Enter until dismissed and must never mutate the test city.
	main._hide_transit()
	await frames()
	main._dialog_layer.hide()
	main._dialog.hide()
	main._reading_checkpoint = {}
	relationships()
	limits()
	root.content_scale_size = Vector2i(960, 640)
	root.size = root.content_scale_size
	UiScale.step = UiScale.Size.LARGE
	Motion.reduce_motion = true
	for lang in ["zh", "en"]:
		await play(lang)
	await upgrade()
	print("P2 checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
