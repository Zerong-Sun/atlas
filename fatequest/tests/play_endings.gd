extends SceneTree

## Play through the live scene. No saved games, state patches or effect injection.
## node tools/test/run_isolated_godot.mjs [--gui] tests/play_endings.gd
const Life = preload("res://core/city/city_life.gd")
const EAST := "chandu cacanfu chinangli linju sinjumatu siju paukin coiganju tiju caiju chinginju kinsay"
const COAST := " suju tanpiju zayton fuju"
const WEST := " kinsay chinginju chinghianfu nanghin sinju tiju coigangiu sinjumatu saianfu sindafu kenjanfu cachanfu egrigaia"
const PLANS := {
	"end-returned-to-venice": EAST + " cambaluc",
	"end-stayed-in-the-east": EAST + COAST,
	"end-cartographer": EAST + COAST + WEST,
}
var main
var elapsed := 0.0

func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 155:
		printerr("PLAY_ENDINGS watchdog")
		quit(1)
	return false

func _init() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		printerr("Use tools/test/run_isolated_godot.mjs to isolate autosaves.")
		quit(1)
		return
	await process_frame
	for ending in _targets():
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		print("PLAN ", ending)
		if not await _play(ending):
			printerr("PLAY_ENDINGS failed ", ending)
			quit(1)
			return
		main.queue_free()
		await process_frame
	# Let the renderer drain deferred texture frees after the last scene.
	if DisplayServer.get_name() != "headless":
		for frame in 3:
			await RenderingServer.frame_post_draw
	print("PLAY_ENDINGS OK")
	quit(0)

func _targets() -> Array:
	return PLANS.keys()

func _play(target: String) -> bool:
	# Equivalent to --seed= at the desk. No changes to the journey RNG.
	main._draw_rng = Rng.new("book-" + target)
	for draw in 40:
		var draw_button: Button = main._desk.get_node("OpeningLeaf/BeginNewJourneyButton") \
			if draw == 0 else main._draw_card.get_node("CharacterDrawActions").get_child(0)
		draw_button.pressed.emit()
		await process_frame
		for i in main._draw_candidates.size():
			var person: Dictionary = main._draw_candidates[i]
			if person.id != "scribe":
				continue
			var cards = main._draw_card.get_node("CharacterCandidates")
			var accept: Button = cards.get_child(i).find_child("AcceptCharacterButton", true, false)
			print("DRAW ", draw + 1, " card ", i + 1, " ", person.candidate_id)
			accept.pressed.emit()
			break
		if main.state != null:
			break
	if main.state == null or not await _resolve():
		return false
	for city in PLANS[target].split(" "):
		if not await _go(city):
			return false
	if not main.state.flags.has("fl-reached-cambaluc"):
		return false
	return await _finish(target)

func _finish(target: String) -> bool:
	var s = main.state
	var e: Dictionary = main._ending.best(s)
	print("FINISH ", e.id, " ", s.start_city, " -> ", s.city, " visited=", s.visited.size(),
		" roads=", _roads(), " days=", s.days_elapsed, " coins=", s.coins, " flags=", s.flags.has("fl-reached-cambaluc"))
	if e.id != target or e.sticker in s.stickers:
		return false
	main._open_ending()
	var ui: Dictionary = main._ending_ui
	var title := I18n.t(e.name)
	if not ui.body.text.contains("[b]" + title + "[/b]") or not ui.confirm.is_visible_in_tree():
		return false
	var before: Dictionary = SaveGame.serialize(s, main.clock).state
	ui.confirm.pressed.emit()
	var back := SaveGame.deserialize(SaveGame.read("auto"))
	if back.is_empty() or back.state.stickers.count(e.sticker) != 1:
		printerr("Missing or duplicate sticker on disk ", e.sticker)
		return false
	var snapshot: Dictionary = SaveGame.serialize(back.state, main.clock).state
	for key in before:
		if key != "stickers" and JSON.stringify(before[key]) != JSON.stringify(snapshot[key]):
			printerr("Unexpected change on autosave ", key)
			return false
	var icons := 0
	for child in ui.box.get_children():
		if child is TextureRect and child.is_visible_in_tree():
			icons += 1
	print("AUTOSAVE ", e.sticker, " icons=", icons)
	if icons != 1:
		return false
	print("EPILOGUE ", ui.title.text, " ", ui.body.text, " ", s.stickers)
	if ui.title.text != title or ui.body.text.contains("{") or e.sticker not in s.stickers:
		return false
	if target == "end-cartographer":
		var direction: String = main._city_name("saianfu") + " → " + main._city_name("sindafu")
		if not ui.body.text.contains(direction):
			printerr("Expected longest road ", direction)
			return false
	# Free promptly on headless runs to exercise active HUD delta timers.
	if DisplayServer.get_name() != "headless":
		await create_timer(0.85).timeout
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("/tmp/" + target + ".png") != OK:
			return false
	return true

func _roads() -> int:
	var count := 0
	for key in main.state.revealed:
		if key.begins_with("rt-"):
			count += 1
	return count

func _resolve() -> bool:
	await process_frame
	for page in 40:
		if main.state.life.deceased:
			printerr("Died in ", main.state.city)
			return false
		if not main._dialog_layer.visible:
			break
		var next: Button = null
		for child in main._dialog._choices.get_children():
			if child is Button and child.is_visible_in_tree() and not child.disabled:
				next = child
				break
		if next == null:
			printerr("No available action ", main._current_event.id)
			return false
		if not main._dialog._result_key.is_empty():
			print(" RESULT ", main._dialog._result_key)
		elif next.has_meta("choice_index"):
			print(" CHOICE ", main._current_event.id, " #", int(next.get_meta("choice_index")) + 1)
		next.pressed.emit()
		await process_frame
	var s = main.state
	if not s.active_journey.is_empty() or not s.pending_events.is_empty() or not s.active_event.is_empty() or main._dialog_layer.visible:
		printerr("Unresolved ", s.active_journey, s.pending_events, s.active_event)
		return false
	if is_instance_valid(main._walk) and main._walk.visible:
		main._show_city_menu()
	if not main._city_view.visible:
		printerr("No city ", s.city)
		return false
	main._close_city()
	await process_frame
	return true

func _go(dest: String) -> bool:
	var s = main.state
	var route := {}
	for r in main.travel.routes_from(s.city):
		if main.travel.other_end(r, s.city) == dest and main.travel.is_route_known(r, s):
			route = r
			break
	if route.is_empty():
		printerr("Unknown ", s.city, " -> ", dest)
		return false
	for attempt in 20:
		var month: int = main.clock.month()
		var open: Array = route.season.open
		if s.coins < 4000 or (not open.is_empty() and month not in open):
			var months := 3 if s.coins < 4000 else 1
			var job := String(Life.jobs(s)[0].id)
			var quote := Life.work_quote(s, job, months)
			if not quote.ok:
				return false
			print(" WORK ", s.city, " ", job, " ", months)
			main._open_city_life()
			main._city_life_view.action_requested.emit("city_work", {"city":s.city,"job":job,"months":months})
			main._city_life_view.closed.emit()
			if is_instance_valid(main._walk) and main._walk.visible:
				main._show_city_menu()
			main._close_city()
			await process_frame
			continue
		if s.life.stage != "stable":
			print(" CARE ", s.city, " ", s.life.stage)
			main._seek_care()
			await process_frame
			continue
		var mode := "ship" if route.kind == "sea" else "foot"
		var av: Dictionary = main.travel.availability(route, s, month, mode)
		if not av.ok:
			printerr("Blocked ", route.id, av)
			return false
		print(" GO ", s.city, " -> ", dest, " ", mode, " month=", month, " coins=", s.coins)
		var depart: Button = null
		for child in main._panel.get_children():
			if not child is Button or child.disabled or not child.is_visible_in_tree():
				continue
			for connection in child.pressed.get_connections():
				var action: Callable = connection.callable
				if action.get_method() == &"_on_depart" and action.get_bound_arguments() == [route, mode]:
					depart = child
		if depart == null:
			printerr("Missing route button ", route.id)
			return false
		depart.pressed.emit()
		if not main._travel_confirm_layer.visible or main._travel_confirm._confirm.disabled:
			return false
		main._travel_confirm._confirm.pressed.emit()
		if s.pending_events.is_empty() and not s.active_journey.is_empty():
			main._skip_transit_countdown()
		return await _resolve() and s.city == dest
	return false
