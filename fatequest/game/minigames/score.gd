extends AudioStreamPlayer

## A short local performance uses the player's music and effects buses.
const BASE := "res://assets/audio/minigames/"
var director: Node
var hits := AudioStreamPlayer.new()

func _ready() -> void:
	bus = "Music"
	volume_db = -12
	hits.bus = "SFX"
	hits.volume_db = -8
	add_child(hits)
	finished.connect(play.bind(0.0))
	director = get_node_or_null("/root/AudioDirector")
	(get_parent() as CanvasItem).visibility_changed.connect(_check)

func begin(track: String) -> void:
	if DisplayServer.get_name() == "headless": return
	stream_paused = false
	stream = load(BASE + track + ".wav")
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
