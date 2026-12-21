extends SceneTree
## Real dialog, result, and bag views at the smallest supported large-type layout.
const Media = preload("res://game/voyage_media.gd")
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
	var endings := {}
	var cues := {}
	var count := 0
	for ev in db.get_table("events"):
		if not ev.id.begins_with("ev-voyage-"):
			continue
		var art := MapArt.event_portrait(ev, "")
		check(art is AtlasTexture, ev.id + " missing illustration")
		if art is AtlasTexture:
			check(Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region), ev.id + " crop")
			plates[art] = true
			count += 1
		var ending := MapArt.voyage_result(ev.id) as AtlasTexture
		if ev.id.get_slice("-", 3).begins_with("5"):
			check(ending != null and ending != art, ev.id + " missing finale")
			if ending != null:
				check(Rect2(Vector2.ZERO, ending.atlas.get_size()).encloses(ending.region), ev.id + " result crop")
				endings[ending] = true
		else:
			check(ending == null, ev.id + " premature finale")
		for index in range(-1, ev.choices.size()):
			var cue := Audio.voyage_cue(ev.id, index)
			if cue.is_empty() or cues.has(cue):
				continue
			var track := load("res://assets/audio/voyage/%s.wav" % cue) as AudioStreamWAV
			check(track != null and track.get_length() > 1 and track.loop_mode == AudioStreamWAV.LOOP_DISABLED, cue)
			cues[cue] = true
	check(count == 396 and plates.size() == 141 and endings.size() == 144 and cues.size() == 8, "voyage coverage")
	for ending in endings:
		check(not plates.has(ending), "final image appears before resolution")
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
	# Each ending starts at the same checkpoint. A later branch must not
	# inherit a matching bag entry or a growing journal from an earlier run.
	var checkpoint: WorldState = main.state.duplicate_state()
	var dialog = main._dialog
	var count := 0
	var capture := DisplayServer.get_name() != "headless"
	var routes: Array = Media.PILOTS + Media.STORIES.keys()
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		main._restyle_all()
		for route in routes:
			var bodies := {}
			var actions := {}
			var results := {}
			var endings := Media.COAST_ENDINGS if route.begins_with("coast") else Media.ENDINGS
			for branch in endings:
				var id := "ev-voyage-%s-%s" % [route, branch]
				var ev: Dictionary = main.db.get_record(id)
				main.state = checkpoint.duplicate_state()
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
				dialog._scroll.ensure_control_visible(button)
				await settle()
				check(dialog._scroll.get_global_rect().grow(1).encloses(button.get_global_rect()), tag + " action")
				check(button.size.y >= button.get_combined_minimum_size().y, tag + " wrapping")
				if DisplayServer.get_name() != "headless" and id == "ev-voyage-coast8-5aa":
					RenderingServer.force_draw()
					root.get_texture().get_image().save_png("res://build/voyage-" + lang + ".png")
				button.pressed.emit()
				await settle()
				check(dialog.is_result_page() and dialog._body.text == dialog._auto_paragraphs(result), tag + " result")
				if capture and lang == "zh":
					RenderingServer.force_draw()
					var err := root.get_texture().get_image().save_png("res://build/" + id + ".png")
					check(err == OK, tag + " screenshot")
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
		print("VOYAGE FINALES language=", lang, " total=", count, " failures=", failures)
	check(count == 288, "bilingual finale coverage")
	print("VOYAGE FINALES pages=", count, " failures=", failures)
	quit(1 if failures else 0)
