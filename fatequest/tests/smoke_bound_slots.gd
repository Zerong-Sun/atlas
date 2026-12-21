extends "res://tests/smoke_p1_exploration.gd"

const Driver = preload("res://tests/story_ui_driver.gd")


func desk() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true


func load_button(slot: String) -> Button:
	for b in main._save_manager.find_children("*", "Button", true, false):
		if b.get_meta("load", "") == slot:
			return b
	return null


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960, 640)
	await desk()
	main._draw_character()
	var slate: Array = main._draw_candidates.duplicate(true)
	var depart := main._draw_card.get_node("CharacterDrawActions/Depart") as Button
	check(depart.disabled, "no implicit choice")
	main._confirm_character_draw()
	check(main.state == null and SaveGame.list_slots().is_empty(), "preview leaves no save")
	main._return_to_opening()
	main._draw_character()
	check(main._draw_candidates == slate, "same slate on return")
	check(Driver.depart(main, 1, "manual-3"), "named traveller starts")
	main._confirm_character_draw()
	await frames()
	var first := SaveGame.read("manual-3")
	check(first.state.character.person_name == slate[1].person_name and first.header.person_name == slate[1].person_name,
		"first checkpoint contains the selected traveller")
	check(not SaveGame.exists("auto") and SaveGame.list_slots().size() == 1, "one physical save")
	check(not main._save("manual-4") and not SaveGame.exists("manual-4"), "cannot copy into empty slot")
	var detached: WorldState = main.state.duplicate_state()
	detached.character.erase("first_line")
	check(not SaveGame.write("manual-3", detached, main.clock), "cannot detach a named story from its save")
	main.state.coins += 50
	main._autosave()
	check(SaveGame.read("manual-3").state.coins == main.state.coins, "automatic save stays in place")
	check(SaveGame.read_backup("manual-3").state.coins == first.state.coins, "initial checkpoint retained")
	var first_text := FileAccess.get_file_as_string(SaveGame.slot_path("manual-3"))

	Driver.unlocked_desk()
	await desk()
	main._desk.get_node("OpeningLeaf/ChooseOrigin").pressed.emit()
	main._desk.get_node("OpeningLeaf/BeginKinsayButton").pressed.emit()
	check(main.state == null and main._draw_candidates.size() == 1, "fixed opening requires a save")
	var slots := main._draw_card.get_node("CharacterDrawActions/JourneySlot") as OptionButton
	check(slots.is_item_disabled(3), "occupied slot disabled")
	slots.item_selected.emit(3)
	main._confirm_character_draw()
	check(main.state == null, "stale occupied selection rejected")
	check(Driver.depart(main, 0, "manual-1"), "fixed opening can start elsewhere")
	await frames()
	check(main.state.city == "kinsay", "entered Hangzhou")
	check(not main._save("manual-3"), "cross-save refused")
	check(not SaveGame.write("manual-3", main.state, main.clock), "low-level overwrite refused")
	main._on_manual_save("manual-3")
	check(FileAccess.get_file_as_string(SaveGame.slot_path("manual-3")) == first_text, "other save untouched")
	main._open_save_manager()
	await frames()
	var saves := []
	for b in main._save_manager.find_children("*", "Button", true, false):
		if b.has_meta("save"):
			saves.append(b.get_meta("save"))
	check(saves == ["manual-1"], "only the active slot is writable")
	var second := SaveGame.read("manual-1")
	await snapshot("journey-slots")
	load_button("manual-3").pressed.emit()
	await frames()
	check(main._active_slot == "manual-3" and main.state.seed == first.state.seed, "load switches the save destination")
	main._autosave()
	check(SaveGame.read("manual-1") == second, "loading does not redirect the other journey")

	await desk()
	main._desk.get_node("OpeningLeaf/ChooseSave").pressed.emit()
	await frames()
	load_button("manual-1").pressed.emit()
	await frames()
	check(main._active_slot == "manual-1" and main.state.seed == second.state.seed and main._desk == null,
		"desk resumes selected run")
	check(SaveGame.write("auto", main.state, main.clock), "legacy fixture")
	var original := SaveGame.read("auto")
	await desk()
	main._draw_character()
	# Slot 2 becomes occupied between drawing the menu and confirming.
	var old := SaveGame.deserialize(original)
	check(SaveGame.write("manual-2", old.state, old.clock), "another writer claimed slot")
	check(not Driver.depart(main, 0, "manual-2") and main.state == null, "recheck before first write")
	check(SaveGame.read("manual-2").state.seed == original.state.seed, "late save preserved")
	check(SaveGame.write("manual-4", old.state, old.clock), "legacy manual")
	var backup := SaveGame.backup_path("manual-5")
	check(DirAccess.copy_absolute(SaveGame.slot_path("manual-3"), backup) == OK, "backup-only fixture")
	check(SaveGame.list_slots().any(func(h): return h.slot == "manual-5" and h.status == "corrupt"), "backup-only listed")
	check(SaveGame.journey_slots().back() == "manual-6", "full desk has a new empty slot")
	main._return_to_opening()
	main._begin_region("polo")
	check(Driver.depart(main, 0, "manual-6"), "regional start in extra slot")
	check(SaveGame.read("auto") == original, "legacy auto untouched")
	check(not SaveGame.restore_backup("manual-1"), "no backup for an unrelated fresh slot")
	check(DirAccess.copy_absolute(backup, SaveGame.backup_path("manual-1")) == OK, "different traveller backup")
	check(not SaveGame.restore_backup("manual-1"), "mismatched backup denied")
	check(SaveGame.restore_backup("manual-5"), "backup-only slot recovered")
	await desk()
	check(main._begin_loaded("auto"), "legacy save still loads")
	main._autosave()
	check(SaveGame.read("auto").extra.journey_slot == "auto", "old slot adopted without moving it")
	print("BOUND_SLOTS failures=", failures)
	quit(int(failures > 0))
