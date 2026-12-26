extends AudioStreamPlayer

## A recorded performance uses the player's music and effects buses.
const BASE := "res://assets/audio/recitals/"
const EFFECTS := "res://assets/audio/minigames/"
const CUES := {
	"cast":preload(EFFECTS+"cast.wav"), "slide":preload(EFFECTS+"slide.wav"),
	"tick":preload(EFFECTS+"tick.wav"), "glaze":preload(EFFECTS+"glaze.wav"),
	"clap":preload(EFFECTS+"clap.wav"), "call":preload(EFFECTS+"call.wav")
}
var track_id := ""
var director: Node
var hits := AudioStreamPlayer.new()
var beat := AudioStreamPlayer.new()
var fade: Tween
var outgoing := AudioStreamPlayer.new()
var tail: Tween

func _ready() -> void:
	bus = "Music"
	outgoing.bus = "Music"
	add_child(outgoing)
	volume_db = -4
	hits.bus = "SFX"
	hits.volume_db = -13
	add_child(hits)
	beat.bus = "SFX"
	beat.volume_db = -15
	add_child(beat)

	director = get_node_or_null("/root/AudioDirector")
	(get_parent() as CanvasItem).visibility_changed.connect(_check)

func begin(track: String) -> void:
	if track_id == track and stream != null and (playing or stream_paused):
		stream_paused = false
		return
	track_id = track
	if DisplayServer.get_name() == "headless": return
	var take := load(BASE + track + ".ogg") as AudioStreamOggVorbis
	if not take:
		_end()
		return
	_stop_tail()
	if stream and playing and not stream_paused:
		outgoing.stream = stream
		outgoing.volume_db = volume_db
		outgoing.play(get_playback_position())
		tail = create_tween()
		tail.tween_property(outgoing,"volume_db",-45,.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tail.tween_callback(outgoing.stop)
	stream_paused = false
	stream = take.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	if director: director.set_port_performance(true)
	if fade: fade.kill()
	volume_db = -28
	play()
	fade = create_tween()
	fade.tween_property(self,"volume_db",-4,.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func hit(id: String) -> void:
	if stream == null: return
	# Keep the call/metronome audible through a simultaneous player strike.
	var voice := beat if id in ["call","tick"] else hits
	voice.stream = CUES[id]
	voice.play()

func _stop_tail() -> void:
	if tail: tail.kill()
	outgoing.stop()
	outgoing.stream = null

func listen() -> void:
	_stop_tail()
	stream_paused = true

func _check() -> void:
	if not get_parent().is_visible_in_tree(): _end()

func _exit_tree() -> void:
	_end()

func _end() -> void:
	if stream == null: return
	_stop_tail()
	stop()
	stream = null
	hits.stop()
	beat.stop()
	if fade: fade.kill()
	if is_instance_valid(director): director.set_port_performance(false)
