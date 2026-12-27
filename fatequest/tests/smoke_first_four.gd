extends "res://tests/play_endings.gd"

const JournalView = preload("res://game/ui/journey_notebook.gd")
const Four = preload("res://core/character/first_four.gd")
const Driver = preload("res://tests/story_ui_driver.gd")
const PATHS := {
	"east5": ["caiju", "chinghianfu", "suju", "chinginju", "kinsay"],
	"coast1": ["venice", "milan", "genoa", "pisa", "florence"],
	"coast9": ["goa", "honnavar", "mangalore", "kannur", "cranganore"],
	"coast8": ["malindi", "mombasa", "zanzibar", "kilwa", "sofala"],
	"coast2": ["london", "bruges", "paris", "milan", "venice"],
	"coast4": ["ragusa", "messina", "naples", "rome", "marseille"],
	"inner6": ["lop", "sachiu", "campichu", "etzina", "caracoron"],
	"west3": ["tripolis", "tarsus", "edessa", "berrhoea", "trapezus"],
	"inner7": ["caracoron", "camul", "sachiu", "chandu", "cambaluc"],
	"coast7": ["aden", "zeila", "berbera", "mogadishu", "malindi"],
	"south3": ["coilum", "melibar", "tana", "semenat", "cambaet"],
	"east6": ["kinsay", "tanpiju", "zayton", "fuju", "chamba"],
	"east2": ["sindafu", "kenjanfu", "egrigaia", "tenduc", "cambaluc"],
	"west1": ["alexandria", "babylonia-cairus", "bethleem", "hierusalem", "accon"],
	"coast5": ["tangier", "fez", "marrakesh", "sijilmasa", "tlemcen"],
	"coast6": ["algiers", "bejaia", "tunis", "kairouan", "tripoli-libya"],
	"coast11": ["satgaon", "chittagong", "galle", "colombo", "coilum"],
	"inner5": ["cascar", "cotan", "pein", "charchan", "lop"],
	"east1": ["chandu", "cambaluc", "cacanfu", "chinangli", "linju"],
	"east3": ["cachanfu", "saianfu", "sinjumatu", "siju", "paukin"],
}


var completed_slot := ""


func _targets() -> Array:
	var batch := OS.get_environment("FQ_TRAVELLER_BATCH")
	if batch.is_empty():
		return Four.STARTERS + ["restore", "more"]
	if not batch.is_valid_int() or int(batch) not in range(1, 5):
		return ["invalid"]
	Driver.unlocked_desk()
	var offset := 4 * int(batch)
	return PATHS.keys().slice(offset, offset + 4)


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
	if line != "restore" and line not in PATHS:
		return false
	var later := line != "restore" and line not in Four.STARTERS
	# Each starter run starts without a profile, including one that imports just
	# a finished slot. The parent runner requires an isolated user directory.
	if Four.unlocked() != later or leaf.get_node("ChooseOrigin").visible != later or leaf.has_node("OtherTravellers") != later:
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
	var lang := "en" if PATHS.keys().find(line) % 2 else "zh"
	if later and I18n.lang() != lang:
		# Switching at the desk rebuilds both the popup and the profile card.
		main._open_desk_settings()
		main._settings.box.find_child("ui_language", true, false).pressed.emit()
		main._settings.layer.hide()
		await process_frame
		leaf = main._desk.get_node("OpeningLeaf")
		if I18n.lang() != lang:
			return false
	else:
		I18n.load_lang(lang)
	main._draw_rng = Rng.new("first-four")
	if later:
		var popup: PopupMenu = leaf.get_node("OtherTravellers").get_popup()
		var names := Four.other_names(main.db)
		var index := names.find_custom(func(p): return p.id == Four.PEOPLE[line].person)
		if index < 0 or not popup.get_item_text(index).contains(I18n.t(Four.PEOPLE[line].name)):
			return false
		popup.index_pressed.emit(index)
		if main._draw_candidates.size() != 1:
			return false
		var profile: Dictionary = main._draw_candidates[0]
		var preview: Control = main._draw_card.get_node("CharacterCandidates").get_child(0)
		if Four.line_of(profile) != line or preview.find_child("CharacterDescription", true, false).text != I18n.t("first." + line + ".origin") \
				or not preview.find_child("CharacterGoal", true, false).text.contains(main._city_name(profile.goal.target)):
			return false
		main._return_to_opening()
		popup.index_pressed.emit(index)
		if profile != main._draw_candidates[0] or not Driver.depart(main):
			return false
	else:
		main._draw_character()
		if main._draw_candidates.size() != 4 or not Driver.depart(main, Four.STARTERS.find(line)):
			return false
	if not await _resolve() or Four.line_of(main.state.character) != line:
		return false
	var slot: String = main._active_slot
	var picks := "1221"
	if OS.get_environment("FQ_TRAVELLER_SINGLE") == "1":
		picks = ["1211", "1122", "2211", "2122"][PATHS.keys().find(line) % 4]
	var branch := "a" if picks[0] == "1" else "b"
	var prefix := "first." + line + "."
	var ending_key := prefix + "end2"
	if picks != "1221":
		ending_key = prefix + ("2" if picks[1] == "2" else "3") + branch + ".end"
	print("READ ", line, " ", picks, " ", ending_key)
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
		if Four.finished(main.state) or Four.unlocked() != later:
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
		if i in [2, 3] and picks[i-1] == "2":
			var previous := "ev-voyage-" + line + "-" + str(i) + branch
			var reaction := I18n.t(main.db.get_record(previous).choices[0].resultText).get_slice("\n\n", 0)
			var personal := I18n.t("first." + line + "." + str(i) + branch + ".result")
			main._open_bag()
			var rows: Array = main._bag.list.get_children()
			main._bag.layer.hide()
			if not rows.any(func(n): return n is Label and n.text.contains(personal + "\n" + reaction)):
				printerr("Missing personal or shared outcome ", previous)
				return false
		if i == 4:
			main._open_bag()
			var controls: Array = main._bag.list.get_children()
			if not controls.any(func(node): return node is Button and node.text == I18n.t("ui.track.wish")):
				printerr("Wish lost on arrival before completing ", line)
				return false
			if JournalView.award(main).is_empty():
				printerr("No arrival award before the finale ", line)
				return false
			if (later or line == "coast1") and not controls.any(func(node): return node is Label and node.text.contains(I18n.t("first." + line + ".role"))):
				printerr("Wrong role in bag after loading")
				return false
			main._bag.layer.hide()
		main._city_view.guide_button.pressed.emit()
		await process_frame
		if line == "east6" and i == 2 and not main._dialog_layer.visible:
			for action in ["skip", "site.3"]:
				if not Driver.press(main._bag.list, I18n.t("ui.east.act." + action)):
					printerr("Cannot take ship appointment ", action)
					return false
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
		var choice := int(picks[i]) - 1 if i < 4 else 0
		if main._dialog._numbers.size() <= choice:
			return false
		main._dialog._numbers[choice].pressed.emit()
		await process_frame
		if not main._dialog.is_result_page():
			return false
		if Four.unlocked() != (later or i == 4):
			printerr("Unexpected unlock before reloading ", line, " at ", i)
			return false
		if i in [1,4]:
			var day: int = main.state.jdn
			var key: String = main._dialog._result_key
			if not main._load(slot) or not main._dialog.is_result_page() or main._dialog._result_key != key or main.state.jdn != day:
				return false
		if i == 4 and not main._dialog._body.text.contains(I18n.t(ending_key)):
			printerr("Missing postscript after reload ", ending_key)
			return false
		if not await _resolve():
			return false
		if not _recorded(step.site, choice, line):
			printerr("Wrong notebook entry ", step.site)
			return false
	if not Four.finished(main.state) or not Four.unlocked() or not I18n.missing_keys().is_empty():
		printerr("finish ", Four.finished(main.state), " missing ", I18n.missing_keys())
		return false
	var banner := main._city_view.get_node_or_null("WishAward") as Control
	if not banner or not banner.find_children("*","Button",true,false).any(func(b): return b.text == I18n.t("craft.read")):
		printerr("Missing chapter shortcut after reload ", line)
		return false
	main._open_bag()
	var ending := I18n.t(ending_key)
	if not main._bag.list.get_children().any(func(node): return node is Label and node.text.contains(ending)):
		printerr("Missing personal ending ", line)
		return false
	if later:
		var goal := VBoxContainer.new()
		JournalView._read(main, goal, {"kind":"wish", "id":"reach", "source":PATHS[line][-1], "city":PATHS[line][0]})
		var message := I18n.t("first.completed") % main._city_name(PATHS[line][-1])
		var complete := goal.get_children().any(func(n): return n is Label and n.text == message)
		goal.free()
		return complete and Four.line_of(SaveGame.read(slot).state.character) == line
	completed_slot = slot
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(Four.BOOK)) == OK


# Read the stored row, including after restoring a result checkpoint.
func _recorded(site: String, choice: int, line: String) -> bool:
	var rows: Array = main.state.notebook.filter(func(row): return row.kind == "event" and row.id == site)
	if rows.size() != 1 or rows[0].choice != choice or rows[0].city != main.state.city or rows[0].jdn <= 0:
		return false
	var note := "ui.notebook.brief." + site
	if I18n.has(note + "." + str(choice)):
		note += "." + str(choice)
	if not JournalView._summary(main, rows[0]).ends_with(I18n.t(note)):
		return false
	var page := Four.page(main.db.get_record(site), line, main.state.flags)
	var selected: Dictionary = page.choices[choice]
	var expected := [I18n.t(page.body), I18n.t("ui.notebook.choice") % I18n.t(selected.label), I18n.t(selected.resultText)]
	if selected.has("next"):
		expected.append(I18n.t(selected.next))
	if not page.personal.is_empty():
		expected.append(I18n.t(page.personal))
	var details := VBoxContainer.new()
	JournalView._read(main, details, rows[0])
	var notes := details.get_children().filter(func(n): return n is Label).map(func(n): return n.text)
	details.free()
	return expected.all(func(paragraph): return paragraph in notes)
