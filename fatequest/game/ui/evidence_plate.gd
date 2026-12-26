extends PanelContainer

## Each point is in the coordinate system of its painting. The lower row
## also has an independent movable object, drawn from a transparent atlas.
signal examined(id: String, point: int)

const Work = preload("res://core/narrative/scene_work.gd")
const SCENES := preload("res://assets/scene-work/third-stops.png")
const SURF = preload("res://assets/scene-work/surf.png")
const ITEMS := preload("res://assets/scene-work/third-items.png")
const POINTS := [
	[Vector2(.30,.51), Vector2(.80,.59)],
	[Vector2(.31,.46), Vector2(.78,.52)],
	[Vector2(.28,.29), Vector2(.47,.21)],
	[Vector2(.22,.46), Vector2(.75,.41)],
	[Vector2(.29,.61), Vector2(.76,.49)],
	[Vector2(.24,.39), Vector2(.78,.41)],
	[Vector2(.27,.71), Vector2(.78,.32)],
	[Vector2(.21,.40), Vector2(.75,.43)],
]
const Art = preload("res://game/ui/field_art.gd")
const MOVABLE := [0,0,0,1,1,0,0,0]
const WIDTHS := [.61,.25,.54,.37,.68,.53,.39,.56]
# The player leaves the evidence where it was compared, keeping the
# original location (particularly the stain on the chart) visible.
const REST := [Vector2(.42,.54),Vector2(.68,.38),Vector2(.46,.63),Vector2(.75,.21),
	Vector2(.63,.425),Vector2(.46,.71),Vector2(.795,.646),Vector2(.39,.63)]
var _texture: Texture2D
var _region: Rect2
var _points: Array
var _item := -1
var _lift := 0.0
var _clock := 0.0
var _tide_start := 0.0
var _air := ""
var _highlight := Vector2.ZERO
var _settle_from := Vector2.ZERO
var event_id := ""
var key := ""
var cell := 0
var seen := [false,false]
var done := false
var board := Control.new()
var caption := Label.new()
var _selected := -1
var _drag := -1
var _cursor := Vector2.ZERO
var _return: Tween


func _ready() -> void:
	hide()
	var stack := VBoxContainer.new()
	add_child(stack)
	stack.add_theme_constant_override("separation", 8)
	stack.add_child(board)
	board.focus_mode = FOCUS_ALL
	board.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.clip_contents = true
	board.visibility_changed.connect(_reset_drag)
	board.mouse_default_cursor_shape = CURSOR_CROSS
	board.size_flags_horizontal = SIZE_SHRINK_CENTER
	board.draw.connect(_paint)
	board.gui_input.connect(_input_on_art)
	board.focus_entered.connect(board.queue_redraw)
	board.focus_exited.connect(board.queue_redraw)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(caption)


func open(id: String, flags: Dictionary) -> void:
	_reset_drag()
	event_id = id
	key = Work.comparison_id(id)
	visible = not key.is_empty()
	if not visible:
		return
	var line := key.get_slice(".",1)
	var b := key.ends_with(".b")
	if line in Work.LINES:
		cell = Work.LINES.find(line) + (4 if b else 0)
		_points = POINTS[cell]
		_texture = SCENES
		_region = MapArt.grid_region(SCENES,cell,4,2)
		_item = cell - 4
	else:
		var local := Work.Sheets.LOCAL.keys().find(id)
		cell = POINTS.size() + (Work.PAIRS.size()*2 + local if local >= 0 else Work.PAIRS.find(line)*2 + int(b))
		var detail := Art.detail(cell - POINTS.size())
		_points = detail.points
		_texture = detail.texture
		_region = detail.region
		_item = detail.item
	_selected = -1
	_clock = 0.0
	done = false
	_air = ""
	match key:
		"compare.coast11.b": _air = "rain"
		"compare.road.tide": _air = "foam"
		"compare.coast11.a","compare.coast12.b","compare.south1.b","compare.coast8.a","compare.south2.a","compare.east6.b": _air = "water"
		"compare.south4.a":
			_air = "lamp"
			_highlight = Vector2(.28,.30)
		"compare.balc.map":
			_air = "lamp"
			_highlight = Vector2(.76,.08)
		"compare.inner2.a":
			_air = "lamp"
			_highlight = Vector2(.40,.45)
		"compare.west5.a":
			_air = "lamp"
			_highlight = Vector2(.89,.23)
		"compare.inner3.b": _air = "knock"
	set_process(not _air.is_empty())
	sync(flags)


func sync(flags: Dictionary) -> void:
	var completed: bool = flags.get("field."+key, false)
	if completed and not done and _air == "foam":
		_tide_start = _clock
	done = completed
	for i in 2:
		seen[i] = done or flags.get(key+str(i), false)
		if seen[i] and not done:
			_selected = i
	_refresh()


func restyle() -> void:
	var paper := Palette.panel_style()
	paper.set_content_margin_all(10)
	paper.border_color = Palette.edge()
	add_theme_stylebox_override("panel", paper)
	caption.add_theme_font_size_override("font_size", UiScale.ui())
	caption.add_theme_color_override("font_color", Palette.ink())
	_refresh()


func _refresh() -> void:
	if key.is_empty():
		return
	var hint := I18n.t("compare.drag" if _item >= 0 else "compare.trace")
	if done and _selected >= 0:
		caption.text = I18n.t(key+"."+str(_selected)) + "\n" + I18n.t("ui.field."+key+".body")
	elif done:
		caption.text = I18n.t("ui.notebook.saved") % I18n.t("ui.field."+key+".title") + "\n" + I18n.t("ui.field."+key+".body")
	else:
		caption.text = (I18n.t(key+".question") if _selected < 0 else I18n.t(key+"."+str(_selected))) + "\n" + hint
	board.tooltip_text = I18n.t("compare.keys")
	board.queue_redraw()


func _reset_drag() -> void:
	if _return:
		_return.kill()
	_return = null
	_lift = 0.0
	_drag = -1
	board.queue_redraw()


func point(i: int) -> Vector2:
	var pos: Vector2 = _points[i] * board.size
	if _item >= 0 and done and MOVABLE[_item] == i:
		pos = REST[_item]*board.size
	return pos


func _nearest(pos: Vector2) -> int:
	var i := 0 if pos.distance_to(point(0)) < pos.distance_to(point(1)) else 1
	var radius := .13 if cell == 2 else .21
	return i if pos.distance_to(point(i)) <= maxf(26, board.size.x * radius) else -1


func _inspect(i: int) -> void:
	if _air == "knock":
		_clock = 0.0
	_selected = -1 if done and _selected == i else i
	if not seen[i]:
		examined.emit(event_id, i)
		if done:
			_selected = -1
	_refresh()


func _input_on_art(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		_reset_drag()
		_inspect(0 if event.keycode == KEY_LEFT else 1)
		board.accept_event()
	elif event is InputEventMouseMotion and _drag >= 0 and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_cursor = event.position.clamp(Vector2.ZERO, board.size)
		var hit := _nearest(event.position)
		if _item < 0 and hit >= 0 and not seen[hit]:
			_inspect(hit)
		board.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _nearest(event.position)
		if event.pressed:
			board.grab_focus()
			_reset_drag()
			_drag = 2 if _item < 0 and hit < 0 else hit
			_lift = 1.0 if Motion.allows(Motion.Kind.MOVE) else 0.0
			_cursor = event.position
			if hit >= 0:
				_inspect(hit)
		elif _drag >= 0:
			if hit >= 0 and hit != _drag and not seen[hit]:
				_inspect(hit)
			if _item < 0 or _drag != MOVABLE[_item] or not Motion.allows(Motion.Kind.MOVE) or Motion.duration_scale <= 0:
				_reset_drag()
			else:
				_settle_from = _cursor
				var duration: float = [.33,.25,.20,.24,.38,.21,.25,.42][_item]
				_return = create_tween()
				_return.tween_method(_lower,0.0,1.0,Motion.dur(duration))
				_return.finished.connect(_reset_drag)
		board.accept_event()


func _lower(t: float) -> void:
	_lift = 1.0 - smoothstep(.15,1.0,t)
	_cursor = _settle_from.lerp(point(_drag),1.0 - pow(1.0-t,3))
	board.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _air.is_empty() or not Motion.allows(Motion.Kind.PARTICLE):
		return
	var previous := floori(_clock*24)
	_clock += delta
	if previous != floori(_clock*24):
		board.queue_redraw()


func _weather() -> void:
	if _air.is_empty() or not Motion.allows(Motion.Kind.PARTICLE):
		return
	var t := _clock
	var side := board.size.x
	match _air:
		"rain":
			for i in 10:
				var y := fposmod(t*(.91+i*.04)+.618*i,1.0)
				var p := Vector2(.14*i-.16,y*1.28-.35)*side
				board.draw_texture_rect_region(Art.AIR,Rect2(p,Vector2(.23,.38)*side),Rect2(118,668,420,546),Color(1,1,1,.78))
		"foam":
			# A short wash under the first stone until the player has seen
			# both marks. The full surge then shows the boatman's rule.
			var wash := smoothstep(0.0,1.8,t-_tide_start) if done else 0.0
			var crest := .23 + .83*wash + .034*sin(2.1*t)
			var top := .58 - .13*wash + .009*cos(2.1*t)
			# Move the sheet of water from the sea. Its leading edge passes
			# the stones at different times, leaving their tops visible.
			var incoming := Rect2(Vector2(crest-1.81,top)*side,Vector2(1.81,.60)*side)
			board.draw_texture_rect(SURF,incoming,false,Color(1,1,1,.79))
		"water":
			var pos := Vector2(.73,.23)
			match key:
				"compare.coast11.a","compare.east6.b": pos = Vector2(.76,.55)
				"compare.coast12.b": pos = Vector2(.53,.39)
				"compare.south2.a": pos = Vector2(.68,.46)
				"compare.coast8.a": pos = Vector2(.45,.08)
			var spot := (pos + Vector2(.04*sin(1.65*t),.01*cos(2*t)))*side
			var glint := Vector2(.29,.052)*side
			board.draw_texture_rect_region(Art.AIR,Rect2(spot-glint*.5,glint),Art.SHINE,Color(1,1,1,.43+.18*sin(t*3)))
		"lamp":
			var extent := Vector2(.30,.37)*side
			board.draw_texture_rect_region(Art.AIR,Rect2(_highlight*side-extent*.5,extent),Art.GLOW,Color(1,1,1,.29+.05*sin(4.11*t)+.04*sin(6.4*t)))
		"knock":
			if _selected >= 0 and t < 1:
				var beat := maxf(0,1.0-absf(t-(.15 if t<.38 else .61))*8.0)
				board.draw_texture_rect_region(Art.AIR,Rect2(Vector2(.44,.16)*side,Vector2(.30,.30)*side),Art.GLOW,Color(1,1,1,.25*beat))


func _paint() -> void:
	if key.is_empty() or board.size.x < 1:
		return
	var full := Rect2(Vector2.ZERO,board.size)
	board.draw_texture_rect_region(_texture,full,_region)
	_weather()
	if _item >= 0:
		_draw_item(_item)
	if _drag >= 0 and _item < 0:
		_lens(_region)
	elif not done or UiScale.high_contrast:
		for i in 2:
			if _item >= 0 and _drag == MOVABLE[_item]:
				continue
			if seen[i] and not UiScale.high_contrast:
				continue
			var h := clampf(board.size.x * .12,30,50) * (1.35 if UiScale.high_contrast else 1.0)
			var size_tag := Vector2(h*.54,h)
			var pos := (point(i)-size_tag*Vector2(.5,1)).clamp(Vector2.ZERO,board.size-size_tag)
			board.draw_texture_rect_region(Art.TRIM,Rect2(pos+Vector2(1,2),size_tag),Art.TIE,Color(0,0,0,.65))
			board.draw_texture_rect_region(Art.TRIM,Rect2(pos,size_tag),Art.TIE,Color.WHITE if not seen[i] else Color(.5,.5,.5))
	if board.has_focus():
		board.draw_rect(full.grow(-2),Palette.accent(),false,3)


func _lens(region: Rect2) -> void:
	var radius := board.size.x*.145
	var center := _cursor.clamp(Vector2.ONE*radius, board.size-Vector2.ONE*radius)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var sample_at := _cursor.clamp(Vector2.ONE*radius*.5,board.size-Vector2.ONE*radius*.5)
	for i in 48:
		var delta := Vector2.from_angle(TAU*i/48.0)*radius
		vertices.append(center+delta)
		uv.append((region.position + (sample_at+delta*.5)/board.size*region.size)/_texture.get_size())
	board.draw_polygon(vertices, PackedColorArray([Color.WHITE]), uv, _texture)
	var edge := Vector2.ONE * radius * 1.107
	board.draw_texture_rect_region(Art.TRIM,Rect2(center-edge,edge*2),Art.LENS)


func _draw_item(index: int) -> void:
	var anchor: int = MOVABLE[index]
	var held := _drag == anchor
	var center := point(anchor)
	if index == 3:
		var stain := Vector2.ONE * board.size.x * .238
		board.draw_texture_rect_region(Art.TRIM,Rect2(_points[anchor]*board.size-stain*.5+Vector2(0,board.size.y*.06),stain),Art.TEA)
	if held:
		center = _cursor
	var atlas := ITEMS if index < 4 else preload("res://assets/scene-work/objects.png")
	var region := MapArt.grid_region(atlas,index%4,2,2)
	var lift := _lift if held else 0.0
	var extent: Vector2 = region.size * (board.size.x * WIDTHS[index] / region.size.x) * (1.0 + .035*lift)
	var margin := extent*.5
	if index == 4:
		margin.x *= .54
	if index == 6:
		margin.y *= .55
	center = center.clamp(margin,board.size-margin)
	var angle: float = [.065,.23,-.035,.04,-.18,.08,-.13,.06][index] * lift
	board.draw_set_transform(center,angle)
	var dst := Rect2(-extent*.5,extent)
	var shadow := dst
	shadow.position += Vector2(-2,3).lerp(Vector2(-6,11),lift)
	for i in 8:
		var penumbra := shadow
		penumbra.position += Vector2.from_angle(TAU*i/8.0) * (2+2*lift)
		board.draw_texture_rect_region(atlas,penumbra,region,Color(.10,.04,.02,.07-.035*lift))
	board.draw_texture_rect_region(atlas,dst,region)
	board.draw_set_transform(Vector2.ZERO,0)
