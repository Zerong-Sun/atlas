extends "res://tests/smoke_folio.gd"

## Exercise actual layer visibility and tab changes, including reduced motion.
const Folio = preload("res://game/fx/folio_motion.gd")

class Recorder extends AudioSfx:
	var cues: Array[String] = []

	func play(kind: String) -> void:
		if kind == "coin":
			cues.append(kind)
		if kind.begins_with("nav_"):
			cues.append(kind.trim_prefix("nav_"))
			super.play(kind)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var audio = root.get_node("AudioDirector")
	var sounds := Recorder.new()
	audio.add_child(sounds)
	var original = audio._sfx
	audio._sfx = sounds
	var playback: bool = audio._playback_available
	audio._playback_available = true
	audio.muted = false
	main._open_desk_settings()
	check(sounds.cues == ["settings"], "desk settings before a journey")
	main._settings.layer.hide()
	main._open_book()
	check(sounds.cues.back() == "book", "desk reader")
	main._book_view._list.get_child(1).pressed.emit()
	check(sounds.cues.back() == "leaf", "another book")
	main._book_layer.hide()
	audio._playback_available = playback
	Motion.reduce_motion = true
	main._begin(main.db.get_record("merchant"))
	await settle()
	clear_modals()
	main._hide_transit()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.city = "zayton"
	main._open_city()
	await settle()
	audio._playback_available = true
	sounds.cues.clear()
	Motion.reduce_motion = false
	main._open_bag()
	var fx = main._bag.layer.get_node("FolioMotion")
	check(fx.opening_cue == "bag" and main._dialog_layer.get_node("FolioMotion").opening_cue.is_empty(), "quick and narrative sheets")
	check(Folio.QUICK_OPEN <= .15 and Folio.QUICK_CLOSE <= .09 and Folio.TURN <= .08, "navigation timings")
	if playback:
		check(fx.amount > 0 and fx.amount < 1, "partial unroll")
	main._open_bag()
	check(sounds.cues == ["bag"], "inventory refresh silent")
	key(KEY_ESCAPE)
	await create_timer(.14).timeout
	check(not main._bag.layer.visible and not fx.aperture.clip_contents, "quick reversal releases input")
	main._open_bag()
	await create_timer(.21).timeout
	check(fx.amount == 1 and main._bag.layer.visible, "reopened without a stale close")
	check(sounds._last_nav == "nav_bag", "bag sound reaches the SFX voices")
	# Reopen before the closing tween can call hide(). show() alone doesn't
	# emit visibility_changed on a still-visible sheet.
	key(KEY_ESCAPE)
	main._open_bag()
	await create_timer(.22).timeout
	check(main._bag.layer.visible and not fx.closing and fx.amount == 1.0, "reopen during close cancels the old dismissal")
	Motion.reduce_motion = true
	key(KEY_ESCAPE)
	check(not main._bag.layer.visible, "instant dismissal")
	sounds.cues.clear()
	main._close_city()
	main._show_roads(main.RoadPanelOrigin.CITY)
	main._toggle_journal()
	main._toggle_journal()
	check(sounds.cues == ["map", "journal"], "one cue per map or journal opening, none on refresh")
	main._open_party()
	main._party.layer.hide()
	main._open_codex()
	main._codex_view._switch("sticker")
	main._codex_view._switch("sticker")
	main._codex_layer.hide()
	check(sounds.cues.slice(2) == ["party", "codex", "leaf"], "distinct panels and no repeat for active tab")
	sounds.cues.clear()
	main._open_market()
	main._market_view._tabs.current_tab = 1
	main._market_view._switch.pressed.emit()
	main._market_view.refresh()
	main._market_layer.hide()
	main._open_market()
	check(sounds.cues == ["market", "cloth", "leaf", "market"], "market refresh and reset stay silent")
	main.state.coins = 100000
	main.state.goods.clear()
	main.state.purchases.clear()
	main.state.cargo_slots = 12
	var ginger: Dictionary = main.db.get_record("ginger")
	main._market_view._buy(ginger)
	check(sounds.cues.back() == "coin", "payment sounds like coins")
	await process_frame
	main._market_view._tabs.current_tab = 1
	sounds.cues.clear()
	main._market_view._abandon(ginger)
	check(sounds.cues.is_empty(), "no feedback until discarding is confirmed")
	main._market_view._abandon(ginger)
	check(sounds.cues == ["cloth"], "discarding cargo gives no payment sound")
	main._market_layer.hide()
	audio.muted = true
	sounds.cues.clear()
	main._open_bag()
	check(sounds.cues.is_empty(), "muted navigation")
	audio.muted = false
	var paths := {}
	for stream in AudioSfx.NAVIGATION.values():
		check(stream.get_length() > .05 and stream.get_length() <= .205, "short cue "+stream.resource_path)
		check(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and not paths.has(stream.resource_path), "unique one-shot")
		paths[stream.resource_path] = true
	for voice in sounds._nav_voices:
		voice.stop()
	for kind in ["nav_route", "nav_route", "nav_pin", "nav_settings"]:
		audio.sfx(kind)
	check(sounds._last_nav == "nav_pin" and sounds._nav_voices.size() == 2, "burst bounded to two sounds")
	audio._sfx = original
	audio._playback_available = playback
	print("NAVIGATION failures=", failures)
	quit(1 if failures else 0)
