extends SceneTree
var failures := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	var audio := root.get_node("AudioDirector")
	var score: AudioStreamPlayer = audio._voyage_score
	var cad: AudioStreamPlayer = score._cadence
	var previous: bool = audio._playback_available
	audio._playback_available = true
	audio.muted = false
	var themes := {}
	var codas := {}
	var city: AudioStreamPlayer = audio._stem_players["shared:melody:0"]
	city.stream = audio._load_loop(audio.INTRO_PATH)
	check(city.stream.loop_end > city.stream.loop_begin, "nonempty city loop")
	city.play()
	await create_timer(.12).timeout
	check(city.playing, "city stream survives the first audio buffer")
	for key in ["east6", "inner6", "coast8"]:
		var prefix: String = "ev-voyage-" + key + "-"
		audio.play_voyage_cue(prefix + "1")
		var theme := score.stream as AudioStreamWAV
		check(score.playing and score.bus == "Music" and city.stream_paused, key + " music routing")
		check(theme != null and theme.loop_mode == AudioStreamWAV.LOOP_FORWARD and theme.get_length() > 40, key + " loop")
		if theme == null:
			continue
		check(theme.loop_end == roundi(theme.get_length() * theme.mix_rate), key + " complete loop")
		themes[theme.resource_path] = true
		for suffix in (["aa","ab","ba","bb"] if key == "coast8" else ["ac","ad","bc","bd"]):
			var id: String = prefix + "5" + suffix
			audio.play_voyage_cue(id)
			check(not cad.playing and score.stream == theme, id + " no early coda")
			audio.play_voyage_cue(id, 0)
			check(cad.playing and cad.bus == "Music" and score.volume_db < score.BED_DB, id + " cadence")
			if cad.stream:
				codas[cad.stream.resource_path] = true
				check(cad.stream.resource_path.ends_with(key + "-5" + suffix + ".wav"), id + " wrong music")
				check(cad.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, id + " one shot")
		audio.muted = true
		check(not cad.playing and score.volume_db == score.BED_DB, key + " mute")
		audio.play_voyage_cue(prefix + ("5ab" if key == "coast8" else "5ac"), 0)
		check(not cad.playing, key + " no deferred sound")
		audio.muted = false
		audio.set_port_performance(true)
		audio.close_voyage()
		check(city.stream_paused and not score.playing and not cad.playing, key + " preserve other pause")
		audio.set_port_performance(false)
		check(not city.stream_paused and city.playing, key + " restore city")
	audio.play_voyage_cue("ev-voyage-inner6-1")
	audio.play_voyage_cue("ev-voyage-inner6-5ac-invalid", 0)
	check(not score.playing and not cad.playing and not city.stream_paused, "unknown page")
	# Retire the test-owned looping voice and let the mixer release queued WAVs.
	audio.close_voyage()
	city.stop()
	city.stream = null
	audio._playback_available = previous
	await create_timer(0.25).timeout
	check(themes.size() == 3 and codas.size() == 12, "unique tracks")
	print("VOYAGE SCORE themes=", themes.size(), " codas=", codas.size(), " failures=", failures)
	quit(1 if failures else 0)
