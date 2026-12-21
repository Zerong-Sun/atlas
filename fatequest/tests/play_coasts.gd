extends "res://tests/play_endings.gd"

# Each case identifies a role, voyage and four onward legs. Menu order can change.
const COASTS := {
	"end-coast-europe:lisbon": ["cartographer", 3, "seville granada valencia barcelona"],
	"end-coast-maghreb:algiers": ["pilgrim-scholar", 6, "bejaia tunis kairouan tripoli-libya"],
	"end-coast-ocean:bharuch": ["steppe", 10, "multan lahore delli varanasi"],
	"end-coast-ocean:satgaon": ["translator", 11, "chittagong galle colombo coilum"],
	"end-coast-europe": ["polo", 1, "milan genoa pisa florence"],
	"end-coast-maghreb": ["battuta", 5, "fez marrakesh sijilmasa tlemcen"],
	"end-coast-eastafrica": ["merchant", 8, "mombasa zanzibar kilwa sofala"],
	"end-coast-ocean": ["healer", 9, "honnavar mangalore kannur cranganore"],
}

func _targets() -> Array:
	preload("res://tests/story_ui_driver.gd").unlocked_desk()
	return COASTS.keys()

func _play(target: String) -> bool:
	var plan: Array = COASTS[target]
	main._draw_rng = Rng.new("ports-" + target)
	var menu: MenuButton = main._desk.get_node("OpeningLeaf/RegionalDepartures")
	if DisplayServer.get_name() != "headless" and target == "end-coast-europe":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/region-desk.png")
	var popup := menu.get_popup()
	var roles: Array[String] = []
	for index in popup.item_count:
		roles.append(String(popup.get_item_metadata(index)))
	if roles.size() != COASTS.size() or roles.count(plan[0]) != 1:
		printerr("Missing or duplicate departure ", plan[0], " in ", roles)
		return false
	popup.index_pressed.emit(roles.find(plan[0]))
	if not preload("res://tests/story_ui_driver.gd").depart(main):
		return false
	if main.state == null or not await _resolve():
		return false
	var saved := SaveGame.deserialize(SaveGame.read(main._active_slot))
	if main.state.character.archetype_id != plan[0]:
		return false
	if saved.is_empty() or saved.state.character.goal != main.state.character.goal:
		return false
	var path: PackedStringArray = plan[2].split(" ")
	if main.state.character.goal.target != path[-1]:
		return false
	for step in 5:
		if step > 0 and not await _go(path[step - 1]):
			return false
		main._open_city()
		await process_frame
		var found := false
		for button in main._city_view._figures.get_children():
			var id := String(button.get_meta("event_id", ""))
			if id.begins_with("ev-voyage-coast%d-%d" % [plan[1], step + 1]):
				button.pressed.emit()
				found = true
				break
		if not found or not await _resolve():
			printerr(target, " missing step ", step + 1)
			return false
	return await _finish(target.get_slice(":", 0))
