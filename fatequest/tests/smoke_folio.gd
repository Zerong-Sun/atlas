extends "res://tests/audit_ui_screens.gd"

## Ordinary and high-contrast pages in the western cities from the UI review.
## Run with tools/test/run_isolated_godot.mjs [--gui] tests/smoke_folio.gd.
var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("FOLIO FAIL: ", reason)


func key(code: Key) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	main._input(k)


func page(id: String, panel: Control) -> void:
	await settle()
	check(root.get_visible_rect().grow(1).encloses(panel.get_global_rect()), id + " fits")
	if DisplayServer.get_name() != "headless":
		await capture(id, panel)


func _run() -> void:
	preload("res://tests/story_ui_driver.gd").unlocked_desk()
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	phase = "folio"
	root.size = Vector2i(1280, 720)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	Motion.reduce_motion = true
	await page("cover", main.get_node("BootCenter/BootScroll"))
	var leaf: Control = main._desk.get_node("OpeningLeaf")
	leaf.get_node("ChooseOrigin").pressed.emit()
	await page("origins", leaf)
	check(leaf.get_node("BeginKinsayButton").is_visible_in_tree(), "Hangzhou start")
	check(not leaf.get_node("BeginNewJourneyButton").is_visible_in_tree(), "separate origins")
	main._toggle_departures()
	main._open_desk_settings()
	await settle()
	for setting in ["ui_high_contrast", "ui_high_contrast", "ui_language", "ui_language", "ui_font_size_fmt"]:
		main._settings.box.find_child(setting, true, false).pressed.emit()
		await settle()
	check(UiScale.step == UiScale.Size.LARGE and I18n.lang() == "zh", "desk preferences")
	key(KEY_ESCAPE)
	await page("cover-large", main.get_node("BootCenter/BootScroll"))
	main._begin(main.db.get_record("merchant"))
	await settle()
	clear_modals()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.coins = 7930
	for lang in ["en", "zh"]:
		I18n.load_lang(lang)
		for rec in main.db.get_table("retainers"):
			check(I18n.has(rec.name) and not I18n.t(rec.name).begins_with("npc."), rec.name)
	main._restyle_all()
	for city in ["tauris", "baldacum"]:
		main.state.city = city
		main.travel.ensure_way_out(main.state, main.clock.month())
		main._refresh_hud()
		main._open_city()
		var view = main._city_view
		await page(city, view)
		var actions := 0
		var notebooks := 0
		for b in view._foot_row.get_children():
			if b.is_visible_in_tree():
				if b.get_meta("i18n_key", "") == "ui.notebook.title":
					notebooks += 1
				else:
					actions += 1
		check(notebooks == 1 and actions <= 5, "notebook plus ordinary city actions")
		check(view._index.size.x < view.size.x * 0.46, "clear city view")
		for row in view._figures.get_children():
			for label in row.find_children("*", "Label", true, false):
				if label.is_visible_in_tree():
					check(row.get_global_rect().grow(1).encloses(label.get_global_rect()), city + " / " + label.text)
		if city == "tauris":
			main._open_party()
			await page("party", main._party.panel)
			key(KEY_ESCAPE)
			main._open_market()
			await page("market", main._market_view)
			key(KEY_ESCAPE)
			main._open_city_life()
			await page("stay", main._city_life_view)
			key(KEY_ESCAPE)
			main._city_view._settings_btn.grab_focus()
			main._city_view._settings_btn.pressed.emit()
			await page("menu", main._settings.panel)
			var save: Button
			for button in main._settings.box.find_children("*", "Button", true, false):
				if button.get_meta("i18n_key", "") == "ui.manage_saves":
					save = button
			save.pressed.emit()
			await settle()
			check(main._save_layer.visible, "menu opens save manager")
			key(KEY_ESCAPE)
			await settle()
			main._close_city()
			main._map.reset_local_view()
			await page("roads", main._panel_wrap)
			main._journal_toggle.pressed.emit()
			await settle()
			check(main._log.get_parent().visible, "journal expands")
			main._journal_toggle.pressed.emit()
	var event: Dictionary = main.db.get_record("ev-baldacum-entry")
	main._show_event(event)
	var dialog = main._dialog
	await page("story", dialog)
	check(dialog._scroll.scroll_vertical == 0, "story starts at the top")
	key(KEY_END)
	await page("choices", dialog)
	check(dialog._scroll.get_global_rect().grow(1).encloses(dialog._choices.get_child(-1).get_global_rect()), "last choice reachable")
	key(KEY_HOME)
	await settle()
	check(dialog._scroll.scroll_vertical == 0, "Home returns to text")
	UiScale.high_contrast = true
	main._restyle_all()
	await page("contrast", dialog)
	main._dialog_layer.hide()
	await page("contrast-city", main._city_view)
	UiScale.high_contrast = false
	UiScale.step = UiScale.Size.NORMAL
	root.size = Vector2i(1920, 1080)
	main._restyle_all()
	await page("city-1080", main._city_view)
	main._show_event(event)
	await page("story-1080", dialog)
	print("FOLIO failures=", failures)
	quit(1 if failures else 0)
