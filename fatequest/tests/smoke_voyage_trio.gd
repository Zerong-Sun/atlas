extends SceneTree
## Drive all four paths per story, including the real autosave written by a button.
const Journal = preload("res://core/world/voyage_log.gd")
const Media = preload("res://game/voyage_media.gd")
const PILOTS := ["east6", "inner6", "coast8"]
var failures := 0
var plates := {}
var pages := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func settle() -> void:
	for i in 2:
		await process_frame


func inspect_page(dialog, tag: String) -> void:
	var screen := root.get_visible_rect().grow(1)
	check(screen.encloses(dialog.get_global_rect()), tag + " outside window")
	if dialog._folio.visible:
		check(screen.encloses(dialog._folio.get_global_rect()), tag + " outside frame")
		check(not dialog._folio.get_global_rect().intersects(dialog.get_global_rect()), tag + " overlap")
	else:
		check(dialog._portrait.visible, tag + " missing inline image")
	for button in dialog._choices.get_children():
		# Personal actions can pin the alternatives between the text and footer.
		# Only the scrolling layout can reveal an option by scrolling.
		var bounds: Rect2 = dialog._scroll.get_global_rect()
		if dialog._scroll.is_ancestor_of(button):
			dialog._scroll.ensure_control_visible(button)
			await settle()
			bounds = dialog._scroll.get_global_rect()
		else:
			check(dialog._choices.get_parent() == dialog._root, tag + " misplaced choices")
			bounds = dialog.get_global_rect()
			bounds.position.y = dialog._scroll.get_global_rect().end.y
			bounds.end.y = dialog._footer.get_global_rect().position.y
		check(button.is_visible_in_tree() and bounds.grow(1).encloses(button.get_global_rect()),
			tag + " clipped option " + button.text + str(button.get_global_rect()) + str(bounds))
	check(dialog._scroll.size.y >= UiScale.body() * 2, tag + " reading area")


func _run() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	main._begin(main.db.get_record("merchant"))
	await settle()
	root.content_scale_size = Vector2i(960, 640)
	root.size = root.content_scale_size
	UiScale.step = UiScale.Size.LARGE
	Motion.reduce_motion = true
	var dialog = main._dialog
	main.state.active_event = ""
	main.state.pending_events.clear()
	var start: WorldState = main.state.duplicate_state()
	for bad in ["", "ev-voyage-inner6-5aa", "ev-voyage-east6-5ac-extra", "ev-voyage-coast8-5ac", "ev-voyage-west7-5ac"]:
		check(Media.arc(bad).is_empty() and MapArt.voyage_result(bad) == null, "reject " + bad)
	var unread: Dictionary = main.db.get_record("ev-voyage-coast8-5aa")
	check(not main._resume_reading({"event": unread.id, "choice": 0, "result": unread.choices[0].resultText}), "stale checkpoint")
	check(Journal.previous_choice(unread, start, main.db).is_empty(), "partial save")
	root.content_scale_size = Vector2i(744, 640)
	root.size = root.content_scale_size
	main._show_event(main.db.get_record("ev-voyage-east6-1"))
	await settle()
	check(not dialog._folio.visible and dialog._portrait.visible, "compact portrait")
	await inspect_page(dialog, "compact")
	root.content_scale_size = Vector2i(960, 640)
	root.size = root.content_scale_size
	await settle()
	check(dialog._folio.visible and not dialog._portrait.visible, "wider layout")
	var routes: Array = PILOTS.duplicate()
	var batch := OS.get_environment("FQ_VOYAGE_BATCH")
	if not batch.is_empty():
		check(batch.is_valid_int() and int(batch) in range(1, 12), "invalid batch")
		var offset := (int(batch) - 1) * 3
		routes = Media.STORIES.keys().slice(offset, offset + 3)
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		main._restyle_all()
		for route in routes:
			var prefix: String = "ev-voyage-" + route + "-"
			for branch in (["aa", "ab", "ba", "bb"] if route.begins_with("coast") else ["ac", "ad", "bc", "bd"]):
				main.state = start.duplicate_state()
				var path := ["1", "2"+branch[0], "3"+branch[0], "4"+branch[0], "5"+branch]
				for step in path:
					var ev: Dictionary = main.db.get_record(prefix + step)
					var tag: String = lang + " " + ev.id
					main.state.city = ev.when.cities[0]
					check(ev in main.events.candidates("site", main.state), tag + " missing")
					main._show_event(ev)
					await settle()
					await inspect_page(dialog, tag)
					var picture: Texture2D = dialog._portrait.texture
					check(picture is AtlasTexture and picture != MapArt.voyage_result(ev.id), tag + " spoiler")
					var pick := 0
					if step == "1":
						pick = int(branch[0] == "b")
					elif step[0] == "4":
						pick = int(branch[1] in ["d", "b"])
					var button: Button = dialog._choices.get_child(pick)
					var choice: Dictionary = ev.choices[pick]
					check(not button.disabled and button.text == I18n.t(choice.label), tag + " wrong option")
					button.pressed.emit()
					var balance: int = main.state.coins
					button.pressed.emit()
					check(main.state.coins == balance, tag + " double click")
					await settle()
					await inspect_page(dialog, tag + " result")
					var result := I18n.t(choice.resultText)
					check(dialog.is_result_page() and dialog._body.text == dialog._auto_paragraphs(result), tag + " result")
					var final: bool = step[0] == "5"
					if step[0] in ["4", "5"]:
						check(main._load("auto"), tag + " reload")
						await settle()
						check(dialog.is_result_page() and dialog._body.text == dialog._auto_paragraphs(result), tag + " checkpoint")
						check(main.state.coins == balance, tag + " paid twice")
					var entries := Journal.entries(main.state, main.db, final)
					check(entries.size() == 1, tag + " journal")
					if not entries.is_empty() and not final:
						check(Journal.previous_choice(entries[0], main.state, main.db) == choice, tag + " recap")
					if final:
						var image := MapArt.voyage_result(ev.id) as AtlasTexture
						check(image != null and image == dialog._portrait.texture, tag + " ending art")
						if image:
							plates[[image.atlas.resource_path, image.region]] = true
						if DisplayServer.get_name() != "headless" and lang == "zh":
							# A covered macOS window may skip the next draw indefinitely.
							RenderingServer.force_draw()
							var err := root.get_texture().get_image().save_png("res://build/" + ev.id + ".png")
							check(err == OK, tag + " screenshot")
					elif dialog._portrait.texture != picture:
						check(false, tag + " changed art early")
					main._on_event_dismissed()
					if step[0] == "4" and not entries.is_empty():
						main._open_bag()
						await settle()
						var recap := ""
						for item in main._bag.list.get_children():
							if item is Label:
								recap += item.text
						check(recap.contains(I18n.t(choice.label)), tag + " missing choice")
						check(not recap.contains(I18n.t(entries[0].choices[0].resultText)), tag + " premature result")
						main._bag.layer.visible = false
					if final:
						main._open_bag()
						await settle()
						var seen := false
						for item in main._bag.list.get_children():
							if item is TextureRect and item.texture == MapArt.voyage_result(ev.id):
								seen = true
						check(seen, tag + " missing journal art")
						main._bag.layer.visible = false
					pages += 1
				print("TRIO ", lang, " ", route, "-", branch, " choices=", pages)
	check(plates.size() == 12 and pages == 120, "coverage")
	print("TRIO choices=", pages, " endings=", plates.size(), " failures=", failures)
	quit(1 if failures else 0)
