extends AudioStreamPlayer

## A recorded performance uses the player's music and effects buses.
const BASE := "res://assets/audio/recitals/"
const EFFECTS := "res://assets/audio/minigames/"
var track_id := ""
var director: Node
var hits := AudioStreamPlayer.new()

func _ready() -> void:
	bus = "Music"
	volume_db = -4
	hits.bus = "SFX"
	hits.volume_db = -13
	add_child(hits)

	director = get_node_or_null("/root/AudioDirector")
	(get_parent() as CanvasItem).visibility_changed.connect(_check)

func begin(track: String) -> void:
	if track_id == track and stream != null and (playing or stream_paused):
		stream_paused = false
		return
	track_id = track
	if DisplayServer.get_name() == "headless": return
	stream_paused = false
	var take := load(BASE + track + ".ogg") as AudioStreamOggVorbis
	if not take:
		_end()
		return
	stream = take.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	if director: director.set_port_performance(true)
	play()

func hit(id: String) -> void:
	if stream == null: return
	hits.stream = load(EFFECTS + id + ".wav")
	hits.play()

func _check() -> void:
	if not get_parent().is_visible_in_tree(): _end()

func _exit_tree() -> void:
	_end()

func _end() -> void:
	if stream == null: return
	stop()
	stream = null
	hits.stop()
	if is_instance_valid(director): director.set_port_performance(false)
