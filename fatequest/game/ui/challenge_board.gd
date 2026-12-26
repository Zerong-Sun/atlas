extends Control

## Illustrated touch surface. All actions are routed through the same enabled
## buttons as keyboard input, so decoration cannot bypass challenge rules.
signal interacted(action: String, index: int)
signal inspected(index: int)
const Leaf = preload("res://game/minigames/atelier.gd")
const Art = preload("res://game/ui/lesson_art.gd")
const SilkBack := preload("res://assets/minigames/1977.14.jpg")
var _effect := 0.0
var _effect_action := ""
var _effect_index := 0
var _effect_code := ""
var _previous: Dictionary = {}
var _hover := Vector2(-100, -100)
var _effect_tween: Tween
var engine: RefCounted
const GOLD := Color("803c21")
const INK := Palette.INK
const BLUE := Color("243f62")
const MUTED := Color("513d2d")
var _culture := ""
var _font: Font
var _requests: Array[String] = []
var _faces: Dictionary = {}
var _waiting_to_deal := false
var examined := -1

# A full-resolution card can take several frames to decode. Start on the back,
# then expose only validated, ready faces. Keep references for the whole lesson.
func _prepare_cards() -> void:
	for rank: int in engine.state.cards:
		var path := MapArt.tarot_path("major-%d" % rank)
		if path.is_empty() or _faces.has(path) or path in _requests: continue
		if ResourceLoader.load_threaded_request(path,"Texture2D") == OK:
			_requests.append(path)
	set_process(not _requests.is_empty())

func _process(_dt: float) -> void:
	for i in range(_requests.size()-1,-1,-1):
		var path := _requests[i]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_faces[path] = ResourceLoader.load_threaded_get(path)
		_requests.remove_at(i)
		queue_redraw()
	set_process(not _requests.is_empty())
	if _requests.is_empty() and _waiting_to_deal:
		_waiting_to_deal = false
		_effect_tween.play()

func _exit_tree() -> void:
	# Balance requests if the player closes the page during the deal.
	for path in _requests: ResourceLoader.load_threaded_get(path)
	_requests.clear()


func _ready() -> void:
	set_process(false)
	custom_minimum_size = Vector2(350, 284)
	size_flags_horizontal = Control.SIZE_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(func(): _hover = Vector2(-100, -100); queue_redraw())
	tooltip_text = I18n.t("lesson.stage.direct")
	if engine != null:
		Leaf.surface(self,Art.scene(engine.config))
		_culture = Art.culture(engine.config)

func _text(at: Vector2, value: String, color: Color = INK, font_size: int = 16) -> void:
	draw_string(_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _t(key: String) -> String:
	return I18n.t("challenge.ui.%s" % key)

func _draw() -> void:
	if engine == null or engine.state.is_empty(): return
	_font = get_theme_default_font()
	Leaf.binding(self,size,_culture)
	var s: Dictionary = engine.state
	var center := Vector2(size.x * 0.5, 132)
	match engine.kind:
		"cast":
			if not s.cast:
				_prop(Art.instrument(engine.config), Rect2(center - Vector2(64, 105), Vector2(128, 112)))
			else:
				for i in s.coins.size():
					var point := Vector2(175 + (i - (s.coins.size()-1)*.5)*95, 54)
					var sprite := "block_flat" if int(s.coins[i]) == 0 else "block_curved"
					if engine.config.variant != "blocks": sprite = "coin_heads" if int(s.coins[i]) == 0 else "coin_tails"
					_prop(sprite, Rect2(point - Vector2(36, 36), Vector2(72, 72)), 1.0, _effect_action == "cast")
					var face := _t("flat" if int(s.coins[i]) == 0 else "curved") if engine.config.variant == "blocks" else str(int(s.coins[i]) + 2)
					draw_string(_font,point+Vector2(-44,48),face,HORIZONTAL_ALIGNMENT_CENTER,88,16,INK)
			if engine.config.variant != "blocks":
				_text(Vector2(18, 124), _t("line_chart"), MUTED, 13)
				for i in 6:
					var y := 238.0 - i * 19.0
					_text(Vector2(20, y + 4), str(i + 1), MUTED, 12)
					if i < engine.records.size():
						var value := int(engine.records[i].get("original",engine.records[i].answer))
						_line(Vector2(48, y), value % 2 == 1, GOLD)
						var changed := value in [6, 9]
						_line(Vector2(185, y), (value % 2 == 0) if changed else (value % 2 == 1), BLUE)
						if changed: _text(Vector2(147, y + 4), "*", GOLD, 18)
					else:
						for start in [48,185]:
							draw_line(Vector2(start,y),Vector2(start+67,y),Palette.EDGE,1)
			else:
				for i in engine.records.size():
					_text(Vector2(24, 135 + i * 30), "%d  %s" % [i + 1, _t("block%d" % int(engine.records[i].answer))], GOLD, 16)
		"parity":
			_prop("sand_tray", Rect2(4, 4, size.x - 8, 252), 0.55)
			_text(Vector2(30, 32), "A", GOLD)
			_text(Vector2(132, 32), "B", GOLD)
			_text(Vector2(230, 32), _t("current"), BLUE)
			for i in 4:
				var y := 68.0 + i * 48
				_dots(Vector2(48, y), int(s.left[i]), GOLD)
				_text(Vector2(87, y + 4), "+", MUTED)
				_dots(Vector2(148, y), int(s.right[i]), GOLD)
				_text(Vector2(190, y + 4), "=", MUTED)
				_dots(Vector2(253, y), int(s.cells[i]), BLUE)
		"rings":
			_prop("astrolabe", Rect2(center - Vector2(125, 125), Vector2(250, 250)), 0.58)
			for i in 12:
				var point := center + Vector2.UP.rotated(i * TAU / 12.0) * 106
				draw_texture_rect(Leaf.PEARL,Rect2(point-Vector2.ONE*10,Vector2.ONE*20),false)
				draw_string(_font,point+Vector2(-10,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,12,INK)
			for i in 3:
				var radius := 36.0 + i * 26
				draw_arc(center, radius, 0, TAU, 96, Color("77421d"), 1.5, true)
				var target := center + Vector2.UP.rotated(int(s.target[i]) * TAU / 12.0) * radius
				var angle := int(s.rings[i]) * TAU / 12.0
				if _effect > 0 and _effect_action in ["left", "right"] and _previous.has("rings"):
					angle = lerp_angle(int(_previous.rings[i]) * TAU / 12.0, angle, smoothstep(0,1,1.0 - _effect))
				var current := center + Vector2.UP.rotated(angle) * radius
				draw_arc(target,8,0,TAU,28,Color("fff6d7"),4,true)
				draw_arc(target,8,0,TAU,28,GOLD,2,true)
				draw_line(center, current, BLUE, 2, true)
				draw_texture_rect(Leaf.PEARL,Rect2(current-Vector2.ONE*6,Vector2.ONE*12),false,Color("719ad1"))
			Leaf.Art.flower(self,center,_culture,.9)
			_text(Vector2(15, 253), "○ " + _t("goal") + "    • " + _t("current"), MUTED, 13)
		"route":
			_prop("terrain_map", Rect2(13, 6, size.x - 26, 246), 0.55)
			for cell in 25:
				var p := _grid_point(cell)
				if cell in s.blocked:
					_prop("mountain", Rect2(p - Vector2(21, 22), Vector2(42, 44)))
				else: draw_circle(p, 2, MUTED)
				if cell in s.checkpoints:
					_prop("waypoint", Rect2(p - Vector2(16, 20), Vector2(32, 40)))
					if engine.variant == "gates":
						draw_circle(p+Vector2(12,-12),10,INK)
						draw_string(_font,p+Vector2(3,-7),str(1+s.checkpoints.find(cell)),HORIZONTAL_ALIGNMENT_CENTER,18,13,Color.WHITE)
				if cell == int(s.goal): _prop("destination", Rect2(p - Vector2(21, 22), Vector2(42, 44)))
			for i in range(1, s.path.size()): draw_line(_grid_point(int(s.path[i - 1])), _grid_point(int(s.path[i])), GOLD, 3, true)
			var traveler := _grid_point(int(s.path.back()))
			if _effect > 0 and _effect_action == "cell" and _previous.has("path") and _effect_code != "round":
				var origin := _grid_point(_previous.path.back())
				traveler = traveler.lerp(origin,smoothstep(0,1,_effect))
				traveler.y -= 5*sin(_effect*PI)
			_prop("traveler",Rect2(traveler-Vector2(16,21),Vector2(32,42)))
		"memory":
			for i in 8:
				var p := Vector2(26 + (i % 4) * 78, 22 + (i / 4) * 118)
				var revealed: bool = s.preview or i in s.open or i in s.matched
				var runic: bool = engine.config.variant == "runes"
				var sprite := "rune_back" if runic else "card_back"
				if _effect_action == "cell" and _effect_index == i and _effect > .5: revealed = false
				if revealed: sprite = Art.RUNES[int(s.cards[i])] if runic else "card_face"
				_prop(sprite, Rect2(p, Vector2(61, 100)), 1.0, _effect_action == "cell" and _effect_index == i)
				if revealed and not runic:
					_prop(Art.DREAMS[int(s.cards[i])], Rect2(p + Vector2(9, 26), Vector2(43, 52)), 1.0, _effect_action == "cell" and _effect_index == i)
				_text(p + Vector2(-5, 13), str(i + 1), INK, 12)
				if i in s.matched: draw_arc(p + Vector2(49, 88), 5, 0, TAU, 20, BLUE, 2, true)
		"trace":
			_prop(Art.instrument(engine.config), Rect2(center - Vector2(122, 122), Vector2(244, 244)), 0.75)
			for cell in 25:
				var p := _grid_point(cell)
				draw_circle(p,3.5,Color("fff0cc"))
				draw_circle(p,2,INK)
				if not s.preview and cell in s.selected:
					draw_circle(p, 8, BLUE)
					draw_arc(p, 11, 0, TAU, 24, Color("fff3cb"), 2, true)
				if s.preview and cell in s.source:
					draw_circle(p, 7, GOLD)
					draw_arc(p, 10, 0, TAU, 24, Color("fff3cb"), 2, true)
			if engine.variant == "palm":
				var line: Array = s.source if s.preview else s.selected
				for i in range(1,line.size()): draw_line(_grid_point(line[i-1]),_grid_point(line[i]),GOLD,3,true)
			_text(Vector2(16, 253), _t("preview" if s.preview else "covered"), MUTED, 12)
		"reading":
			if examined>=0:
				var rank: int = s.cards[examined]
				var face: Texture2D = _faces.get(MapArt.tarot_path("major-%d"%rank))
				_turn_card(face,Rect2(24,20,135,244),1.0 if face else 0.0)
				draw_string(_font,Vector2(166,112),I18n.t("parlor.location")%(examined+1),HORIZONTAL_ALIGNMENT_CENTER,166,16,GOLD)
				draw_string(_font,Vector2(162,147),I18n.t("div.tarot.card.major-%d"%rank),HORIZONTAL_ALIGNMENT_CENTER,174,19,INK)
				draw_string(_font,Vector2(166,204),I18n.t("parlor.fold"),HORIZONTAL_ALIGNMENT_CENTER,166,15,GOLD)
				return
			for i in 4:
				var img: Texture2D = _faces.get(MapArt.tarot_path("major-%d" % s.cards[i]))
				var rect := Rect2(13+i*82,47,76,140)
				var slot: int = s.selected.find(i)
				var dealing := _effect_code == "round" or _effect_action in ["deal","retry"]
				var t := clampf(((1.0-_effect)-i*.112)/.66,0,1) if dealing else 1.0
				if img == null: t = 0.0
				var lift := 1.0 if slot >= 0 else 0.0
				if _effect_action == "cell" and i == _effect_index:
					lift = lerpf(1.0 if i in _previous.get("selected",[]) else 0.0,lift,smoothstep(0,1,1.0-_effect))
				var hover: bool = rect.grow(2).has_point(_hover) and not Motion.reduce_motion and engine.status == "active"
				rect.position.y -= lift*12 + (5 if hover else 0)
				if slot >= 0:
					draw_rect(rect.grow(2),GOLD,false,2)
					Leaf.Art.flower(self,Vector2(rect.get_center().x,22),_culture,.85)
				_turn_card(img,rect,t)
				if t < .5: continue
				var x := rect.position.x
				var label := I18n.t("div.tarot.card.major-%d" % s.cards[i])
				draw_string(_font,Vector2(x,210),label,HORIZONTAL_ALIGNMENT_CENTER,76,13,INK)
				if slot >= 0:
					var caption := I18n.t("reading.first" if slot == 0 else "reading.second")
					draw_string(_font,Vector2(x,238),caption,HORIZONTAL_ALIGNMENT_CENTER,76,14,GOLD)
		"draft":
			var labels := symbol_labels()
			if engine.variant == "story":
				_chain(s,labels)
				return
			var totals: Array = engine.totals()
			for i in 4:
				var p := Vector2(22 + (i % 2) * 153, 20 + (i / 2) * 119)
				Leaf.relief(self,Leaf.LABEL,Rect2(p,Vector2(134,102)))
				_emblem(p + Vector2(104, 49), i)
				_text(p + Vector2(12, 28), labels[i], GOLD, 18)
				_text(p + Vector2(18, 70), "%d / %d" % [int(totals[i]), int(s.target[i])], BLUE if totals[i] == s.target[i] else INK, 25)
		"cycle":
			var points: Array[Vector2] = []
			for i in 5: points.append(center + Vector2.UP.rotated(i * TAU / 5.0) * 88)
			for i in 5:
				var destination := (i + int(s.offset)) % 5
				var a := points[i]
				var b := points[destination]
				draw_line(a,b,Palette.EDGE,2,true)
				var tip := a.lerp(b, 0.65)
				var direction := (b-a).normalized()
				draw_line(tip, tip - direction.rotated(0.5) * 10, GOLD, 2, true)
				draw_line(tip, tip - direction.rotated(-0.5) * 10, GOLD, 2, true)
			for i in 5:
				_prop(Art.ELEMENTS[i], Rect2(points[i] - Vector2(27, 27), Vector2(54, 54)))
				_text(points[i] + Vector2(-18, -27), _t(["wood","fire","earth","metal","water"][i]), INK, 13)
				_text(points[i] + Vector2(-18, 40), "%d/%d" % [int(s.cells[i]), int(s.target[i])], BLUE, 16)
		"numbers":
			if engine.variant == "remainders":
				_text(Vector2(20,35),_t("mod_goal")%[s.upper,s.moving],GOLD,18)
			else: _text(Vector2(24,35),_t("goal")+"  "+str(s.target),GOLD,24)
			for i in s.values.size():
				var p := Vector2(65 + (i % 3) * 105, 95 + (i / 3) * 85)
				_prop("number_tile", Rect2(p - Vector2(34, 34), Vector2(68, 68)), 0.85)
				_text(p + Vector2(-10, 7), str(s.values[i]), Color("392c21"), 21)
				if i in s.selected: Leaf.Art.flower(self,p+Vector2(19,-23),_culture,1.08)
		"timing":
			var angle: float = (engine.needle() - 0.5) * 0.4
			draw_set_transform(center, angle if not Motion.reduce_motion else 0.0)
			_prop("lot_tube", Rect2(-95, -128, 190, 212))
			draw_set_transform(Vector2.ZERO)
			var area := Rect2(22, 225, size.x - 44, 15)
			draw_texture_rect(Leaf.LABEL,area.grow(5),false)
			draw_rect(Rect2(area.position.x + float(s.low) * area.size.x, 225, (float(s.high) - float(s.low)) * area.size.x, 15), Color("d89d31"))
			var x: float = 22 + engine.needle() * area.size.x
			draw_line(Vector2(x,216),Vector2(x,246),BLUE,3,true)
			Leaf.Art.flower(self,Vector2(x,216),_culture,.8)

	# Ornament and gesture feedback live outside the readable instrument markings.
	var hint_key := "rings_touch" if engine.kind == "rings" else ("draft_touch" if engine.kind == "draft" else "direct")
	_text(Vector2(19, size.y - 16), I18n.t("lesson.stage.%s" % hint_key), MUTED, 11)
	var target := action_at(_hover)
	if not target.is_empty() and engine.status == "active":
		Leaf.Art.flower(self,_hover+Vector2(10,9),_culture,.66)
	if _effect_code in ["complete","round"] and engine.kind != "reading" and _effect > 0 and not Motion.reduce_motion:
		var p := Vector2(size.x * 0.5, 130)
		for i in 8:
			var dust := p + Vector2.UP.rotated(i * TAU / 8.0) * (16 + smoothstep(0,1,1.0 - _effect) * 45)
			draw_line(dust, dust+Vector2.UP.rotated(i*TAU/8)*_effect*6, Color(BLUE,_effect*.72),1.6,true)

# Perspective divide on both vertical edges keeps the leading edge larger.
func _turn_card(img: Texture2D, rect: Rect2, t: float) -> void:
	var a := smoothstep(0,1,t)*PI
	var w := absf(cos(a))
	var z := sin(a)*.14
	if t >= 1 and rect.has_point(_hover) and not Motion.reduce_motion and engine.status == "active":
		z += clampf((_hover.x-rect.get_center().x)/rect.size.x,-.5,.5)*.085
	var c := rect.get_center()-Vector2(0,10*sin(a))
	var left := rect.size*.5/(1+z)
	var right := rect.size*.5/(1-z)
	var vertices := PackedVector2Array([c+Vector2(-w,-1)*left, c+Vector2(w,-1)*right,
		c+Vector2(w,1)*right,c+Vector2(-w,1)*left])
	Leaf.shade(self,c+Vector2(2,rect.size.y*.46+9*sin(a)),Vector2(rect.size.x*(.5+w),30),.52)
	draw_rect(Rect2(c-rect.size*Vector2(w,1)*.5+Vector2(2,3),rect.size*Vector2(w,1)),Color("49250348"))
	if w < .026:
		draw_line(c-Vector2(0,left.y),c+Vector2(0,right.y),GOLD,2)
		return
	var uv := Rect2(0,0,1,1) if t >= .5 else Rect2(.36,.07,.28,.86)
	var coords := PackedVector2Array([uv.position,Vector2(uv.end.x,uv.position.y),uv.end,Vector2(uv.position.x,uv.end.y)])
	draw_colored_polygon(vertices,Color.WHITE.darkened(.39*sin(a)),coords,img if t >= .5 else SilkBack)
	if t < .5:
		vertices.append(vertices[0])
		draw_polyline(vertices,GOLD,2,true)

func _prop(name: String, rect: Rect2, opacity: float = 1.0, flip: bool = false) -> void:
	var texture := Art.prop(name)
	if texture == null: return
	# Preserve each asset's proportions and consistent visual weight.
	var ratio := minf(rect.size.x / texture.get_width(), rect.size.y / texture.get_height())
	var dimensions := texture.get_size() * ratio
	var area := Rect2(rect.get_center() - dimensions * 0.5, dimensions)
	if flip and _effect > 0 and not Motion.reduce_motion:
		var original_width := area.size.x
		area.size.x *= maxf(0.12, absf(cos(_effect * PI)))
		area.position.x += (original_width - area.size.x) * 0.5
	var raise := 0.0
	if not Motion.reduce_motion and engine.status == "active":
		if area.has_point(_hover) and area.size.y < 150 and not action_at(_hover).is_empty(): raise = 3.0
		if flip: raise += 9.0*sin(_effect*PI)
	if area.size.y > 175 or opacity < .8:
		draw_texture_rect(texture,area,false,Color(1,1,1,opacity))
	else:
		Leaf.relief(self,texture,area,raise,Color(1,1,1,opacity))

func animate(action: String, index: int, code: String, previous: Dictionary) -> void:
	if _effect_tween != null and _effect_tween.is_valid(): _effect_tween.kill()
	if engine.kind == "reading" and (action in ["deal","retry"] or code == "round"): _prepare_cards()
	_waiting_to_deal = false
	_effect_action = action
	_effect_index = index
	_effect_code = code
	_previous = previous
	_effect = 0.0 if Motion.reduce_motion else 1.0
	if not Motion.reduce_motion:
		_effect_tween = create_tween()
		var dealing: bool = engine.kind == "reading" and (action in ["deal","retry"] or code == "round")
		_effect_tween.tween_method(func(value: float): _effect = value; queue_redraw(), 1.0, 0.0, Motion.dur(.48 if dealing else (.30 if action == "cast" else .19)))
		# Keep backs up until the last face is decoded. Never hold up input.
		if dealing and not _requests.is_empty():
			_waiting_to_deal = true
			_effect_tween.pause()
	queue_redraw()

func action_at(point: Vector2, reverse: bool = false) -> Dictionary:
	if engine == null or engine.status != "active" or not Rect2(Vector2.ZERO, size).has_point(point): return {}
	var s: Dictionary = engine.state
	match engine.kind:
		"cast":
			if not s.cast and point.y < 115: return {"action": "cast", "index": 0}
		"timing":
			if point.y < 250: return {"action": "submit", "index": 0}
		"parity":
			for i in 4:
				if Rect2(218, 46 + i * 48, 80, 44).has_point(point): return {"action": "cell", "index": i}
		"rings":
			var distance := point.distance_to(Vector2(size.x * 0.5, 132))
			for i in 3:
				if absf(distance - (36 + i * 26)) <= 13: return {"action": "left" if reverse else "right", "index": i}
		"route", "trace":
			if s.get("preview", false): return {}
			for i in 25:
				if point.distance_to(_grid_point(i)) <= 21: return {"action": "cell", "index": i}
		"memory":
			if s.preview: return {}
			for i in 8:
				if Rect2(26 + (i % 4) * 78, 22 + (i / 4) * 118, 61, 100).has_point(point): return {"action": "cell", "index": i}
		"reading":
			if examined>=0: return {"action":"look","index":0}
			for i in 4:
				if Rect2(10+i*82,30,82,214).has_point(point): return {"action":"look" if reverse else "cell", "index":i}
		"draft":
			if engine.variant == "story":
				if Rect2(22,14,306,246).has_point(point): return {"action":"inspect","index":0}
				return {}
			for i in 4:
				if Rect2(22 + (i % 2) * 153, 20 + (i / 2) * 119, 134, 102).has_point(point): return {"action": "inspect", "index": i}
		"cycle":
			for i in 5:
				var p := Vector2(size.x * 0.5, 132) + Vector2.UP.rotated(i * TAU / 5.0) * 88
				if point.distance_to(p) <= 28: return {"action": "cell", "index": i}
		"numbers":
			for i in 6:
				if point.distance_to(Vector2(65 + (i % 3) * 105, 95 + (i / 3) * 85)) <= 34: return {"action": "cell", "index": i}
	return {}

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = event.position
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var target := action_at(event.position, event.button_index == MOUSE_BUTTON_RIGHT)
		if target.is_empty(): return
		accept_event()
		if target.action == "inspect": inspected.emit(int(target.index))
		else: interacted.emit(String(target.action), int(target.index))

func _grid_point(cell: int) -> Vector2:
	return Vector2(size.x * 0.5 - 88 + (cell % 5) * 44, 42 + (cell / 5) * 44)

func _line(point: Vector2, yang: bool, color: Color) -> void:
	_prop("yang" if yang else "yin", Rect2(point + Vector2(0, -8), Vector2(68, 16)))
	# A small state dot identifies the changed column without recoloring the art.
	if color == BLUE: draw_circle(point + Vector2(75, 0), 2, BLUE)

func _dots(point: Vector2, count: int, _color: Color) -> void:
	if count == 0: _text(point, "?", MUTED)
	elif count == 1: _prop("bead", Rect2(point - Vector2(7, 7), Vector2(14, 14)))
	else:
		_prop("bead", Rect2(point + Vector2(-17, -7), Vector2(14, 14)))
		_prop("bead", Rect2(point + Vector2(3, -7), Vector2(14, 14)))

func _chain(s: Dictionary, labels: Array) -> void:
	var at: int = s.start
	for i in 3:
		var p := Vector2(22,14+i*82)
		Leaf.relief(self,Leaf.LABEL,Rect2(p,Vector2(306,72)))
		_text(p+Vector2(12,43),str(i+1),INK,18)
		if i >= s.selected.size():
			_text(p+Vector2(125,43),"· · ·",MUTED,22)
			continue
		var pair: Array = s.cards[s.selected[i]]
		for j in 2:
			_emblem(p+Vector2(63+145*j,36),pair[j])
			_text(p+Vector2(96+145*j,42),labels[pair[j]],INK,13)
		var fits: bool = at == pair[0] and (i != 2 or pair[1] == s.end)
		_text(p+Vector2(154,43),"→" if fits else "×",GOLD if fits else Palette.RED,22)
		at = pair[1]

func symbol_labels() -> Array[String]:
	var keys: Array = {
		"suits": ["cups", "swords", "batons", "coins"],
		"story": ["boat", "key", "letter", "tree"],
		"oracle": ["moon", "lamp", "gate", "seed"],
		"astro": ["sun", "moon", "mercury", "venus"]
	}.get(engine.config.variant, ["cups", "swords", "batons", "coins"])
	var result: Array[String] = []
	for key in keys: result.append(_t(key))
	return result

func _emblem(point: Vector2, index: int) -> void:
	_prop(Art.suit(engine.config, index), Rect2(point - Vector2(29, 33), Vector2(58, 66)))
