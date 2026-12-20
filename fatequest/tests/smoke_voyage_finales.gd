extends SceneTree
## Real dialog, result, and bag views at the smallest supported large-type layout.
const Audio = preload("res://game/audio/audio_director.gd")
var failures := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func settle() -> void:
	for i in 4:
		await process_frame


func check_media(db: ContentDb) -> void:
	var plates := {}
	var cues := {}
	var count := 0
	for ev in db.get_table("events"):
		if not ev.id.begins_with("ev-voyage-"):
			continue
		var art := MapArt.event_portrait(ev, "")
		if ev.id.get_slice("-", 2) in ["east6", "inner6", "coast8"]:
			check(art is AtlasTexture, ev.id + " missing illustration")
			if art is AtlasTexture:
				check(Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region), ev.id + " crop")
				plates[art.region] = true
				count += 1
		for index in range(-1, ev.choices.size()):
			var cue := Audio.voyage_cue(ev.id, index)
			if cue.is_empty() or cues.has(cue):
				continue
			var track := load("res://assets/audio/voyage/%s.wav" % cue) as AudioStreamWAV
			check(track != null and track.get_length() > 1 and track.loop_mode == AudioStreamWAV.LOOP_DISABLED, cue)
			cues[cue] = true
	check(count == 33 and plates.size() == 9 and cues.size() == 8, "pilot coverage")
	check(Audio.voyage_cue("ev-voyage-inner6-4a").is_empty(), "no early answer")
	check(Audio.voyage_cue("ev-voyage-inner6-4a", 1) == "reed", "whistle follows choice")


func _run() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	main._begin(main.db.get_record("merchant"))
	await settle()
	check_media(main.db)
	root.content_scale_size = Vector2i(960, 640)
	root.size = root.content_scale_size
	UiScale.step = UiScale.Size.LARGE
	Motion.reduce_motion = true
	main.state.active_event = ""
	main.state.pending_events.clear()
	var dialog = main._dialog
	var count := 0
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		main._restyle_all()
		for route in range(1, 13):
			var bodies := {}
			var actions := {}
			var results := {}
			for branch in ["aa", "ab", "ba", "bb"]:
				var id := "ev-voyage-coast%d-5%s" % [route, branch]
				var ev: Dictionary = main.db.get_record(id)
				main.state.city = ev.when.cities[0]
				main.state.flags = {ev.when.flags[0]: true}
				main.state.once_fired.clear()
				main._show_event(ev)
				await settle()
				var button: Button = dialog._choices.get_child(0)
				var tag: String = lang + " " + id
				var action := I18n.t(ev.choices[0].label)
				var result := I18n.t(ev.choices[0].resultText)
				bodies[I18n.t(ev.body)] = true
				actions[action] = true
				results[result] = true
				check(root.get_visible_rect().grow(1).encloses(dialog.get_global_rect()), tag + " dialog")
				check(not button.disabled and button.text == action, tag + " label")
				check(dialog._choice_scroll.get_global_rect().grow(1).encloses(button.get_global_rect()), tag + " action")
				check(button.size.y >= button.get_combined_minimum_size().y, tag + " wrapping")
				if DisplayServer.get_name() != "headless" and id == "ev-voyage-coast8-5aa":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://build/voyage-" + lang + ".png")
				button.pressed.emit()
				await settle()
				check(dialog.is_result_page() and dialog._body.text == dialog._auto_paragraphs(result), tag + " result")
				main._on_event_dismissed()
				main._open_bag()
				await settle()
				var found := false
				for item in main._bag.list.get_children():
					if item is Label and item.text.contains(result):
						found = true
				check(found, tag + " bag")
				main._bag.layer.visible = false
				count += 1
			check(bodies.size() == 4 and actions.size() == 4 and results.size() == 4, lang + " route " + str(route))
	print("VOYAGE FINALES pages=", count, " failures=", failures)
	quit(1 if failures else 0)
