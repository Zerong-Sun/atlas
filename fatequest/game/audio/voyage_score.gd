extends AudioStreamPlayer
## A continuous theme during reading. The final action supplies a short,
## branch-specific cadence without rewinding the theme.
const Media = preload("res://game/voyage_media.gd")
const ROOT := "res://assets/audio/voyage/scores/"
const BED_DB := -8.0
var _cadence := AudioStreamPlayer.new()
var _arc := ""


func _ready() -> void:
	bus = "Music"
	_cadence.bus = bus
	_cadence.volume_db = -3.0
	_cadence.finished.connect(clear_cadence)
	add_child(_cadence)


func clear_cadence() -> void:
	_cadence.stop()
	volume_db = BED_DB


func close() -> void:
	clear_cadence()
	stop()
	stream = null
	_cadence.stream = null
	_arc = ""


func show_page(id: String, result_index: int, muted: bool) -> void:
	clear_cadence()
	var key := Media.arc(id)
	if key.is_empty():
		close()
		return
	if key != _arc or not playing:
		close()
		var path := ROOT + key + Media.extension(key)
		if not ResourceLoader.exists(path):
			return
		var theme := load(path) as AudioStream
		if theme == null:
			return
		if theme is AudioStreamOggVorbis:
			theme.loop = true
		elif theme is AudioStreamWAV:
			theme.loop_mode = AudioStreamWAV.LOOP_FORWARD
			theme.loop_end = roundi(theme.get_length() * theme.mix_rate)
		stream = theme
		_arc = key
		play()
	if muted or result_index != 0 or Media.ending_index(id) < 0:
		return
	var coda := ROOT + id.trim_prefix("ev-voyage-") + Media.extension(key)
	if ResourceLoader.exists(coda):
		_cadence.stream = load(coda)
		if _cadence.stream:
			volume_db = BED_DB - 10.0
			_cadence.play()
