extends "res://tests/play_endings.gd"

# These are desk menu positions, voyage ids and the four onward legs.
const COASTS := {
	"end-coast-europe": [0, 1, "milan genoa pisa florence"],
	"end-coast-maghreb": [3, 5, "fez marrakesh sijilmasa tlemcen"],
	"end-coast-eastafrica": [2, 8, "mombasa zanzibar kilwa sofala"],
	"end-coast-ocean": [1, 9, "honnavar mangalore kannur cranganore"],
}

func _targets() -> Array:
	return COASTS.keys()

func _play(target: String) -> bool:
	var plan: Array = COASTS[target]
	main._draw_rng = Rng.new("ports-" + target)
	var menu: MenuButton = main._desk.get_node("OpeningLeaf/RegionalDepartures")
	if DisplayServer.get_name() != "headless" and target == "end-coast-europe":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/region-desk.png")
	menu.get_popup().index_pressed.emit(plan[0])
	if main.state == null or not await _resolve():
		return false
	var saved := SaveGame.deserialize(SaveGame.read("auto"))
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
	return await _finish(target)
