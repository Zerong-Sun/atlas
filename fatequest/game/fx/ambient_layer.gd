extends Control
## A local visual clock. No campaign RNG, timers or tweens survive a page.
## Only this canvas item is redrawn, never its parent (especially the atlas).
var elapsed := 0.0
var moving := false
var _accum := 0.0
var _covers: Array[CanvasItem] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visibility_changed.connect(_sync)
	_sync()


func rest_behind(cover: CanvasItem) -> void:
	_covers.append(cover)
	cover.visibility_changed.connect(_sync)
	_sync()


func _enabled() -> bool:
	return Motion.allows(Motion.Kind.PARTICLE) and Motion.duration_scale > 0.0


func _sync() -> void:
	var exposed := is_visible_in_tree()
	for cover in _covers:
		if is_instance_valid(cover) and cover.is_visible_in_tree():
			exposed = false
			break
	set_process(exposed)
	moving = _enabled()
	queue_redraw()


func _process(delta: float) -> void:
	var enabled := _enabled()
	if moving != enabled:
		moving = enabled
		queue_redraw()
	if not moving:
		return
	_accum += delta
	if _accum >= 1.0 / 30.0:
		elapsed += _accum
		_accum = 0
		queue_redraw()
