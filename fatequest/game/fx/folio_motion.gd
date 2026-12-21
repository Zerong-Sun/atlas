extends Control

## Two travelling edges uncover the actual controls. The aperture and its
## child have opposite offsets, leaving type, focus and scroll positions fixed.
const DEPTH := preload("res://game/shaders/folio_depth.gdshader")
const Art := preload("res://game/ui/illumination.gd")
const QUICK_OPEN := 0.135
const QUICK_CLOSE := 0.075
const TURN := 0.070
var opening_cue := ""
var layer: Control
var centre: CenterContainer
var sheet: Control
var aperture: Control
var scrim: ColorRect
var blur: ShaderMaterial
var travel: Tween
var closing := false
var amount := 1.0


## A navigation cue also selects the quicker, partial unroll. Story and
## ending sheets keep the full scroll. Dismissal can bind the same host again.
static func bind(host: Control, cue := "") -> void:
	if not host:
		return
	var existing := host.get_node_or_null("FolioMotion")
	if existing:
		if not cue.is_empty():
			existing.opening_cue = cue
		return
	var frame: CenterContainer
	var shade: ColorRect
	for child in host.get_children():
		if child is CenterContainer:
			frame = child
		elif child is ColorRect and not shade:
			shade = child
	if not frame or not shade or not frame.get_child_count():
		return
	var fx := new()
	fx.name = "FolioMotion"
	fx.opening_cue = cue
	fx.mouse_filter = MOUSE_FILTER_IGNORE
	fx.layer = host
	fx.centre = frame
	fx.sheet = frame.get_child(0)
	fx.scrim = shade
	host.add_child(fx)
	fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fx._attach()


static func sound(source: Node, cue: String) -> void:
	if not source.is_inside_tree():
		return
	var director := source.get_node_or_null("/root/AudioDirector")
	if director:
		director.sfx("nav_" + cue)


## Only tint the page. A tab change never moves the pointer target, changes
## visibility or postpones the actual selection until the next frame.
static func turn(page: CanvasItem, cue := "leaf") -> void:
	sound(page, cue)
	if not Motion.allows(Motion.Kind.MOVE) or Motion.duration_scale <= 0.0:
		Motion.cancel(page)
		return
	page.modulate.a = 0.80
	Motion.fade(page, 1.0, TURN)


func _attach() -> void:
	aperture = Control.new()
	aperture.name = "Aperture"
	aperture.mouse_filter = MOUSE_FILTER_IGNORE
	layer.add_child(aperture)
	layer.move_child(aperture, centre.get_index())
	aperture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	centre.reparent(aperture, false)
	blur = ShaderMaterial.new()
	blur.shader = DEPTH
	layer.visibility_changed.connect(_changed)
	sheet.resized.connect(_fit)
	resized.connect(_fit)
	if layer.is_visible_in_tree():
		_changed()


## Showing an already-visible layer doesn't emit visibility_changed. Reverse
## a pending dismissal from its current aperture and cancel its callback.
static func present(host: Control) -> void:
	var fx := host.get_node_or_null("FolioMotion")
	if host.is_visible_in_tree() and fx != null and fx.closing:
		fx._changed(fx.amount)
	else:
		host.show()


static func dismiss(host: Control, done := Callable()) -> void:
	var finish := done if done.is_valid() else host.hide
	var fx := host.get_node_or_null("FolioMotion")
	if fx == null or not host.is_visible_in_tree() or not fx._animate():
		finish.call()
	elif not fx.closing:
		fx._fold(finish)


func _animate() -> bool:
	return Motion.allows(Motion.Kind.MOVE) and Motion.duration_scale > 0.0 and DisplayServer.get_name() != "headless"


func restyle() -> void:
	scrim.color = Palette.scrim_color()
	scrim.material = null if UiScale.high_contrast else blur


func _changed(resume_from := -1.0) -> void:
	if travel:
		travel.kill()
	closing = false
	if not layer.is_visible_in_tree():
		_reveal(1.0)
		return
	restyle()
	var quick := not opening_cue.is_empty()
	if quick:
		sound(layer, opening_cue)
	if not _animate():
		_reveal(1.0)
		return
	var start := 0.32 if quick else 0.0
	_reveal(resume_from if resume_from >= 0.0 else start)
	var seconds := QUICK_OPEN if quick else 0.34
	if resume_from >= 0.0:
		seconds *= 1.0 - amount
	travel = create_tween()
	travel.tween_method(_reveal, amount, 1.0, Motion.dur(seconds)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _fold(finish: Callable) -> void:
	if travel:
		travel.kill()
	closing = true
	travel = create_tween()
	var seconds := 0.18 if opening_cue.is_empty() else QUICK_CLOSE * amount
	travel.tween_method(_reveal, amount, 0.0, Motion.dur(seconds)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	travel.tween_callback(func():
		closing = false
		if finish.is_valid():
			finish.call()
		if layer.is_visible_in_tree():
			_reveal(1.0))


func _reveal(value: float) -> void:
	amount = value
	blur.set_shader_parameter("depth", smoothstep(0.0, 0.85, value))
	_fit()


func _fit() -> void:
	if not aperture:
		return
	var gap := 0.0
	aperture.clip_contents = amount < 1.0
	if amount < 1.0:
		var height := minf(size.y, sheet.size.y + 20)
		gap = floorf(maxf(0, size.y - lerpf(14, height, amount)) * 0.5)
	aperture.offset_top = gap
	aperture.offset_bottom = -gap
	centre.offset_top = -gap
	centre.offset_bottom = gap
	queue_redraw()


func _draw() -> void:
	if amount >= 1.0 or UiScale.high_contrast or not sheet or sheet.size.x < 20:
		return
	var box := sheet.get_global_rect()
	box.position -= global_position
	var id := Art.region(self)
	var pigment := Art.pigment(id)
	var opacity := 1.0 - smoothstep(0.86, 1.0, amount)
	for y in [aperture.offset_top, size.y + aperture.offset_bottom]:
		var start := Vector2(box.position.x - 6, y)
		var end := Vector2(box.end.x + 6, y)
		for stroke in [[3, 15, Color("382313", 0.36)], [0, 13, Color("674628")],
				[0, 10, Palette.GOLD], [-1, 7, Color("e1c799")], [-3, 2, Color("fff2d4")]]:
			var offset := Vector2(0, stroke[0])
			var col: Color = stroke[2]
			col.a *= opacity
			draw_line(start + offset, end + offset, col, stroke[1], true)
		for tip in [start, end]:
			draw_circle(tip, 10, Color(pigment, opacity), true, -1, true)
			draw_circle(tip, 8, Color(Palette.GOLD, opacity), false, 1.5, true)
			draw_circle(tip, 3, Color(Palette.VERMILION, opacity), true, -1, true)
