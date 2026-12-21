extends "res://tests/play_endings.gd"

const JournalView = preload("res://game/ui/journey_notebook.gd")
const Four = preload("res://core/character/first_four.gd")
const Driver = preload("res://tests/story_ui_driver.gd")
const PATHS := {
	"east5": ["caiju", "chinghianfu", "suju", "chinginju", "kinsay"],
	"coast1": ["venice", "milan", "genoa", "pisa", "florence"],
	"coast9": ["goa", "honnavar", "mangalore", "kannur", "cranganore"],
	"coast8": ["malindi", "mombasa", "zanzibar", "kilwa", "sofala"],
}


var completed_slot := ""


func _targets() -> Array:
	return PATHS.keys() + ["restore", "more"]


func _play(line: String) -> bool:
	var leaf: Control = main._desk.get_node("OpeningLeaf")
	if line == "more":
		var menu := leaf.get_node_or_null("OtherTravellers") as MenuButton
		if not Four.unlocked() or menu == null or menu.get_popup().item_count != 16:
			return false
		var names := {}
		for i in 16:
			menu.get_popup().index_pressed.emit(i)
			if main._draw_candidates.size() != 1:
				return false
			names[main._draw_candidates[0].person_name] = true
			main._return_to_opening()
		return names.size() == 16 and leaf.get_node("ChooseOrigin").visible
	# Each run starts without a profile, including one that imports just
	# a finished slot. The parent runner requires an isolated user directory.
	if Four.unlocked() or leaf.get_node("ChooseOrigin").visible or leaf.has_node("OtherTravellers"):
		return false
	if line == "restore":
		return main._begin_loaded(completed_slot) and Four.unlocked() and Four.finished(main.state)
	if line == "east5":
		leaf.get_node("ChooseOrigin").pressed.emit()
		leaf.get_node("BeginKinsayButton").pressed.emit()
		leaf.get_node("BeginZaytonButton").pressed.emit()
		main._begin_region("polo")
		if Four.unlocked() or not main._draw_candidates.is_empty() or leaf.has_node("OtherTravellers"):
			return false
	Motion.reduce_motion = true
	I18n.load_lang("en" if line in ["coast1", "coast8"] else "zh")
	main._draw_rng = Rng.new("first-four")
	main._draw_character()
	if main._draw_candidates.size() != 4 or not Driver.depart(main, PATHS.keys().find(line)):
		return false
	if not await _resolve() or Four.line_of(main.state.character) != line:
		return false
	var slot: String = main._active_slot
	for i in 5:
		if i > 0 and not await _go(PATHS[line][i]):
			printerr("Cannot reach ", PATHS[line][i])
			return false
		main._open_city()
		await process_frame
		var step: Dictionary = main._step()
		print("STORY ", line, " ", i, " ", step.get("site", step.kind))
		if not str(step.get("site", "")).begins_with("ev-voyage-" + line + "-" + str(i+1)):
			return false
		if Four.finished(main.state) or Four.unlocked():
			return false
		var task := Four.task_key(step.site)
		if not I18n.has(task) or not main._journey_guide_text(main.db.get_record(main.state.city), true, step).contains(I18n.t(task)):
			return false
		var details := VBoxContainer.new()
		JournalView._read(main, details, {"kind":"wish", "id":"wish", "source":PATHS[line][-1], "city":PATHS[line][0]})
		var expected: String = main._city_name(main.state.city) + " · " + I18n.t(task)
		var found := details.get_children().any(func(node): return node is Label and node.text == expected)
		details.free()
		if not found:
			printerr("Missing journal task ", expected)
			return false
		if i == 4:
			main._open_bag()
			var controls: Array = main._bag.list.get_children()
			if not controls.any(func(node): return node is Button and node.text == I18n.t("ui.track.wish")):
				printerr("Wish lost on arrival before completing ", line)
				return false
			if line == "coast1" and not controls.any(func(node): return node is Label and node.text.contains(I18n.t("first.coast1.role"))):
				printerr("Wrong role in bag after loading")
				return false
			main._bag.layer.hide()
		main._city_view.guide_button.pressed.emit()
		await process_frame
		if not main._dialog_layer.visible or main._current_event.id != step.site:
			return false
		if i == 0 and not main._dialog._body.text.contains(I18n.t("first." + line + ".intro")):
			return false
		if line == "coast9" and i == 0 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			for button in main._dialog._numbers:
				if not main._dialog.get_global_rect().encloses(button.get_global_rect()):
					return false
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/first-four"))
			root.get_texture().get_image().save_png("res://build/first-four/handprint.png")
		var choice := 1 if i in [1,2] else 0
		if main._dialog._numbers.size() <= choice:
			return false
		main._dialog._numbers[choice].pressed.emit()
		await process_frame
		if not main._dialog.is_result_page():
			return false
		if Four.unlocked() != (i == 4):
			printerr("Unexpected unlock before reloading ", line, " at ", i)
			return false
		if i in [1,4]:
			var day: int = main.state.jdn
			var key: String = main._dialog._result_key
			if not main._load(slot) or not main._dialog.is_result_page() or main._dialog._result_key != key or main.state.jdn != day:
				return false
		if not await _resolve():
			return false
	if not Four.finished(main.state) or not Four.unlocked() or not I18n.missing_keys().is_empty():
		printerr("finish ", Four.finished(main.state), " missing ", I18n.missing_keys())
		return false
	main._open_bag()
	var ending := I18n.t("first." + line + ".end2")
	if not main._bag.list.get_children().any(func(node): return node is Label and node.text.contains(ending)):
		printerr("Missing personal ending ", line)
		return false
	completed_slot = slot
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(Four.BOOK)) == OK
