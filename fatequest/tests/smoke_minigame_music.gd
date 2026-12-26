extends SceneTree

## Verify the actual mixer, including the loop boundary and the return to town.
const Score = preload("res://game/minigames/score.gd")
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, detail: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", detail)


func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/audio/recitals.json"))
	var clips: Dictionary = manifest.clips
	check(clips.size() == 34, "one edit per lesson and city game including three dice ports")
	for key: String in clips:
		var take := load(Score.BASE + key + ".ogg") as AudioStreamOggVorbis
		var clip: Dictionary = clips[key]
		var source: Dictionary = manifest.sources[clip.recording]
		var rest := 8.0 if source.kind == "voice" else 3.0
		var expected := float(clip.end) - float(clip.start) + rest
		check(take != null and absf(take.get_length() - expected) < 0.25, "complete take " + key)
	if DisplayServer.get_name() != "headless":
		await _play()
	print("MINIGAME MUSIC ", "FAIL" if failed else "PASS", " · ", clips.size(), " clips")
	quit(1 if failed else 0)


func _play() -> void:
	var director := root.get_node("AudioDirector")
	director.set_place({"id":"ormus", "culture":"islamic"}, {"scene":{"bg":"monsoon-port"}})
	var town: AudioStreamPlayer = director._city_player
	var bed: AudioStreamPlayer = director._amb_players[0]
	await create_timer(0.25).timeout
	check(town.playing and bed.playing, "town and harbour audible before entry")
	var panel := Control.new()
	var score := Score.new()
	panel.add_child(score)
	root.add_child(panel)
	score.begin("ormus")
	check(town.stream_paused and bed.playing and not bed.stream_paused, "only music yields to dice")
	score.seek(score.stream.get_length() - 0.15)
	await create_timer(0.65).timeout
	check(score.playing and score.get_playback_position() < 2.0, "Santoor loops without retiring")
	var first := score.stream
	score.begin("ormus")
	check(score.stream == first, "same table preserves the phrase")
	score.begin("reading")
	check(score.playing and score.stream != first and town.stream_paused, "switch to tarot")
	check(score.outgoing.playing and score.outgoing.stream==first,"old music fades under the new take")
	await create_timer(.45).timeout
	check(not score.outgoing.playing and score.volume_db>-5,"previous voice ends")
	score.begin("echo")
	score.listen()
	check(score.stream_paused and not score.outgoing.playing,"call has the floor")
	panel.hide()
	check(not score.playing and town.playing and not town.stream_paused and bed.playing, "return to port")
	panel.queue_free()
	await create_timer(0.3).timeout
