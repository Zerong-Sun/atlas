extends AudioStreamPlayer

## A short local performance uses the player's music and effects buses.
const BASE := "res://assets/audio/minigames/"
var track_id := ""
var director: Node
var hits := AudioStreamPlayer.new()

func _ready() -> void:
	bus = "Music"
	volume_db = -12
	hits.bus = "SFX"
	hits.volume_db = -8
	add_child(hits)

	director = get_node_or_null("/root/AudioDirector")
	(get_parent() as CanvasItem).visibility_changed.connect(_check)

func begin(track: String) -> void:
	track_id = track
	if DisplayServer.get_name() == "headless": return
	stream_paused = false
	# The resource cache is shared with the rest of the game. Loop only this player.
	var loop := load(BASE + track + ".wav").duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length()*loop.mix_rate)
	stream = loop
	if director: director.set_port_performance(true)
	play()

func hit(id: String) -> void:
	if stream == null: return
	hits.stream = load(BASE + id + ".wav")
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
