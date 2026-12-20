extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		printerr("FAIL audio: " + message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var audio := root.get_node("AudioDirector")
	check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Ambient") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "configured audio buses are loaded")
	check(audio.intro_available(), "separate opening theme resource exists")
	audio.play_intro()
	check(audio.intro_active(), "opening theme can be selected at boot")
	check(audio._intro_player.stream is AudioStreamWAV and audio._intro_player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "opening theme loops while player reads")
	audio.stop_intro(0.0)
	check(not audio.intro_active(), "opening theme stops when the journey starts")
	check(SceneDensity.layer_gains(SceneDensity.WILD)["melody"] > 0.0 and SceneDensity.layer_gains(SceneDensity.SHRINE)["melody"] > 0.0 and AudioMood.params(AudioMood.TENSION)["melody"] > 0.0, "melodic line survives quiet and tense scenes")
	audio.set_place({"id": "latin-test", "culture": "latin"}, {"scene": {"bg": "monsoon-port"}})
	check(audio._culture_mix == {"latin": 1.0}, "explicit latin remains selectable")
	check(audio.folk_layer(SceneDensity.TOWN) == "melody" and audio.folk_layer(SceneDensity.PORT) == "melody_road" and audio.folk_layer(SceneDensity.SHRINE) == "melody_quiet", "scene chooses its independently scored folk loop")
	check(audio.LAYERS == audio.FOLK_LAYERS and audio._stem_players.size() == 18, "one player per distinct regional track")
	for culture in audio.CULTURES:
		for layer in audio.FOLK_LAYERS:
			for variant in 2:
				var path: String = audio._stem_path(culture, layer, variant)
				var theme: AudioStream = audio._load_loop(path)
				if culture in audio.REGIONAL_PAIRS:
					var part := "road" if layer == "melody_road" else "town"
					check(path.ends_with(culture + "-" + part + ".ogg"), "regional path " + path)
					check(theme is AudioStreamOggVorbis and theme.loop and theme.get_length() > 40, "regional loop " + path)
				else:
					check(theme is AudioStreamOggVorbis and theme.get_length() >= 14.0 and theme.get_length() <= 28.0, "folk loop %s/%s/%d" % [culture, layer, variant])
	check("seabirds" in audio.ambient_plan() and not "rain" in audio.ambient_plan(), "dry sea port has birds, no invented rain")
	audio.set_place({"id": "caffa", "culture": "islamic"})
	check(audio._culture_mix == {"latin": 0.7, "steppe": 0.3}, "Caffa can reach western and steppe melodies")
	check(audio._music_mix() == {"latin": 0.7, "steppe": 0.3}, "Caffa blends steppe and Latin music")
	audio.set_travel({"kind": "sea", "hazards": ["storm"]})
	check("waves" in audio.ambient_plan() and not "horse_hooves" in audio.ambient_plan(), "sea journey excludes hoofs")
	check(not "rain" in audio.ambient_plan(), "risk is not observed weather")
	audio.set_travel({"kind": "river", "weather": "rain"})
	check("river" in audio.ambient_plan() and "rain" in audio.ambient_plan() and not "seabirds" in audio.ambient_plan(), "rainy river journey")
	audio.set_travel({"kind": "land"})
	check("horse_hooves" in audio.ambient_plan() and not "waves" in audio.ambient_plan(), "land journey")
	audio.set_place({"id": "port", "culture": "east_asia", "weather": "rain"}, {"id": "ev-zayton-fanfang", "scene": {"bg": "monsoon-port"}})
	check(audio._culture_mix == {"east_asia": 0.5, "islamic": 0.5}, "site culture blend")
	check(audio._music_mix() == {"east_asia": 0.5, "islamic": 0.5}, "Fanfang keeps both arrangements")
	audio._mood = AudioMood.REVERENCE
	check(audio.ambient_plan().size() == 4 and audio.ambient_plan()[3].begins_with("sacred_blur_"), "sacred displaces last of four slots")
	check("rain" in audio.ambient_plan(), "sacred layer keeps observed rain audible")
	var offset: float = audio._start_offset
	var variant: int = audio._music_variant
	audio.set_place({"id": "port", "culture": "east_asia"}, {"scene": {"bg": "temple-interior"}})
	check(audio._start_offset == offset and audio._music_variant == variant and audio.ambient_plan().size() == 1, "same city site preserves music choice, shrine resets bed")
	audio._on_song_turn()
	check(audio._music_variant == variant, "single regional arrangement does not rotate")
	audio.set_place({"id": "latin-test-2", "culture": "latin"})
	var latin_variant: int = audio._music_variant
	audio._on_song_turn()
	check(audio._music_variant == 1 - latin_variant, "remaining regional songbook advances to its other tune")
	check(AudioMood.params(AudioMood.NEUTRAL)["cutoff"] >= 19000.0 and AudioMood.params(AudioMood.LOSS)["pitch"] == 1.0, "music bus preserves presence and pitch")
	# Exercise both the score and the short cues on the dummy backend.
	var playback: bool = audio._playback_available
	audio._playback_available = true
	audio.play_voyage_cue("ev-voyage-east6-1")
	var voice: AudioStreamPlayer = audio._voyage_player
	check(voice.playing and voice.bus == "SFX", "story motif uses the effects bus")
	audio.play_voyage_cue("ev-voyage-inner6-4a")
	check(not voice.playing, "new page clears previous motif")
	audio.play_voyage_cue("ev-voyage-inner6-4a", 1)
	check(voice.playing and voice.stream.resource_path.ends_with("/reed.wav"), "branch-specific whistle")
	audio.volume_db = -23.0
	audio.muted = true
	check(not voice.playing, "mute stops the current cue")
	audio.play_voyage_cue("ev-voyage-coast8-2a")
	check(not voice.playing, "muted pages stay silent")
	audio.close_voyage()
	check(voice.stream == null and audio._voyage_score.stream == null
		and audio._voyage_score._cadence.stream == null, "closing releases all story streams")
	audio._playback_available = playback
	# Stopped voices are retired asynchronously. Give the dummy mixer time to
	# process them before this short-lived test shuts the audio server down.
	await create_timer(0.25).timeout
	audio.load_settings()
	check(audio.volume_db == -23.0 and audio.muted, "saved preferences load")
	audio.volume_db = 100
	check(audio.volume_db == 6, "volume clamps")
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume_db", "invalid")
	cfg.set_value("audio", "muted", "invalid")
	cfg.save(audio.SETTINGS_PATH)
	audio.load_settings()
	check(audio.volume_db == -6 and not audio.muted, "invalid settings fail safely")
	var stream: AudioStream = audio._load_loop("res://assets/audio/ambient/waves.ogg")
	check(stream != null and audio._load_loop("res://assets/audio/ambient/waves.ogg") == stream, "loop cache identity")
	var sfx: Node = audio._sfx
	check(sfx._players.size() == 6, "six bounded SFX voices")
	var pulse := PackedFloat32Array([0.2, -0.2])
	var delayed: PackedFloat32Array = sfx._delay(pulse, 0.1)
	check(delayed.size() == 2207 and delayed[0] == 0.0 and delayed[2205] == pulse[0], "dice/lot sequence actually delayed")
	print("smoke_audio_runtime: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)
