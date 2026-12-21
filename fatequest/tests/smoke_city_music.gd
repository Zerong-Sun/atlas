extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL city music ", label)


func _run() -> void:
	var audio := root.get_node("AudioDirector")
	audio._playback_available = true
	audio.muted = false
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/audio/city_music.json"))
	var cities := {}
	var major := 0
	var folder := "res://content/tables/cities/"
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"):
			continue
		var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + file))
		for city: Dictionary in table.records:
			cities[city.id] = city
			if city.tier == "metropolis":
				major += 1
				check(book.cities.has(city.id), "missing metropolis " + city.id)
	check(major == 12 and book.cities.size() == 20, "city coverage")
	var recordings := {}
	for id: String in book.cities:
		check(cities.has(id), "known city " + id)
		var edit: Dictionary = book.cities[id]
		recordings[edit.recording] = true
		audio.set_place(cities[id])
		var player: AudioStreamPlayer = audio._city_player
		check(player != null and player.playing and player.bus == "Music", "selected " + id)
		if not player:
			continue
		var take := player.stream as AudioStreamOggVorbis
		var duration := 0.0
		for segment in edit.segments:
			duration += segment[1] - segment[0]
		check(take.loop and take.resource_path.ends_with("/" + id + ".ogg"), "loop " + id)
		check(duration >= 45 and absf(take.get_length() - duration) < 0.1, "duration " + id)
		check(audio._song_timer.is_stopped(), "no regional rotation " + id)
		player.seek(take.get_length() - 0.12)
		await create_timer(0.45).timeout
		check(player.playing and player.get_playback_position() < 2.0, "wrapped " + id)
	check(recordings.size() == book.cities.size(), "distinct recordings")
	audio.set_place(cities.kinsay)
	var town: AudioStreamPlayer = audio._city_player
	if town:
		town.seek(90.0)
		await create_timer(0.2).timeout
		audio.set_place(cities.kinsay, {"scene": "temple-interior"})
		check(town == audio._city_player and absf(town.get_playback_position() - 90.0) < 2.0, "continuous in town")
		audio.set_port_performance(true)
		audio.set_place(cities.venice)
		check(town.stream_paused and audio._city_player.stream_paused, "switch while paused")
		audio.set_place(cities.kinsay)
		audio.play_voyage_cue("ev-voyage-inner6-1")
		audio.set_port_performance(false)
		check(town.stream_paused, "voyage still owns the music bus")
		audio.close_voyage()
		await create_timer(2.8).timeout
		check(town == audio._city_player and town.playing and not town.stream_paused, "quick return")
		check(town.volume_linear > 0.1, "audible after returning")
		for slot in audio._city_players:
			check(slot == town or slot.stream == null, "release outgoing take")
		for stem in audio._stem_players.values():
			check(not stem.playing, "no doubled regional track")
		audio.set_travel({"kind":"land"})
		check(audio._city_player == null and audio._stem_players["east_asia:melody_road:0"].playing, "travel")
		await create_timer(2.8).timeout
		check(town.stream == null, "released on departure")
	audio.set_place(cities.caffa)
	check(audio._city_player == null and not audio._song_timer.is_stopped(), "regional fallback")
	audio.set_place(cities.venice)
	check(audio._song_timer.is_stopped(), "cancel previous timer")
	await create_timer(2.8).timeout
	for stem in audio._stem_players.values():
		check(not stem.playing, "retire previous regional blend")
	# The mixer retires stopped Ogg voices on the next audio buffers.
	for player: AudioStreamPlayer in audio._city_players + audio._amb_players:
		player.stop()
	await create_timer(0.35).timeout
	print("CITY MUSIC ", "PASS" if failures == 0 else "FAIL", " · ", major, " metropolises · ", recordings.size(), " takes")
	quit(1 if failures else 0)
