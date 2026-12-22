extends Control

signal reading_ready

## Painted objects and their pick regions share a 720 by 405 work surface.
const PAGE := preload("res://assets/scene-work/desk.png")
const BOARD := preload("res://assets/scene-work/print.png")
const SEA := preload("res://assets/scene-work/tide.png")
const CLOTH := preload("res://assets/scene-work/cuff.png")
const TOOLS := preload("res://assets/scene-work/tools.png")
const ROPE := preload("res://assets/scene-work/cord.png")
const STAIN := preload("res://game/shaders/scene_work.gdshader")
const SHADOW := preload("res://assets/minigames/atelier/shadow.svg")
const ROSE := preload("res://assets/minigames/atelier/rosette.svg")
const BEAD := Rect2(38,180,551,258)
const KNOT := Rect2(652,126,596,412)
const STAKE := Rect2(64,631,520,617)
const INK := Color("492719")
const RED := Color("a12314")
const BASE := Vector2(720,405)
const TOWERS := [152.0,426.0,674.0]
var line := ""
var flipped := false
var moved := false
var mark := -1
var done := false
var _board: TextureRect
var _paint: ShaderMaterial
var _motion: Tween
var measuring := false
var _reach := 1.0
var _drift := 0.0
var _turn := 0.0
var _fold := 0.0
var _finish := 1.0
var _pressed := 1.0


func _ready() -> void:
	_board = TextureRect.new()
	_board.texture = BOARD
	_board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_board.mouse_filter = MOUSE_FILTER_IGNORE
	_board.show_behind_parent = true
	_paint = ShaderMaterial.new()
	_paint.shader = STAIN
	_board.material = _paint
	_board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_board)
	visibility_changed.connect(_stop_when_hidden)


func _stop_when_hidden() -> void:
	if not is_visible_in_tree() and _motion:
		_motion.kill()
		measuring = false


func begin() -> void:
	measuring = false
	_board.visible = line == "coast9"
	_reach = 1.0
	_drift = 0.0
	_turn = 0.0
	_fold = 0.0
	_finish = 1.0
	_pressed = 1.0
	if _board.visible:
		_play("measure", 1.42)
	queue_redraw()


func _play(action: String, seconds: float) -> void:
	if _motion:
		_motion.kill()
	# Rapid adjustments finish the previous move at the actual game state.
	_turn = float(flipped)
	_fold = float(moved)
	_drift = float(moved)
	_reach = 1.0
	_paint.set_shader_parameter("contact", 1.0)
	_pressed = 1.0
	_finish = 1.0
	if Motion.reduce_motion:
		queue_redraw()
		return
	measuring = action in ["measure", "tide"]
	_advance(0.0, action)
	_motion = create_tween()
	_motion.tween_method(_advance.bind(action), 0.0, 1.0, seconds)
	if measuring:
		_motion.finished.connect(func():
			measuring = false
			reading_ready.emit())


func _advance(t: float, action: String) -> void:
	var u := smoothstep(0.0, 1.0, t)
	match action:
		"measure":
			_paint.set_shader_parameter("contact", minf(1.0,t * 2.6))
			_reach = smoothstep(.31,1.0,t)
		"tide": _drift = u
		"flip": _turn = u if flipped else 1.0-u
		"fold": _fold = u if moved else 1.0-u
		"result":
			_pressed = t
			_finish = u
	queue_redraw()


func adjust(face: bool) -> void:
	_play("tide" if line == "coast8" else ("flip" if face else "fold"), 1.25 if line == "coast8" else .42)


func respond() -> void:
	_play("result", .65)


func point(i: int) -> Vector2:
	match line:
		"east5": return Vector2((132 + 111*i)/720.0, .81)
		"coast9": return Vector2(_tie(i).x / BASE.x, .75)
		"coast8": return Vector2(_stake(i, float(moved)).x / BASE.x, .86)
	return Vector2(.5, .8)


func _tie(i: int) -> Vector2:
	return Vector2(511-103*i, 222)


func _stake(i: int, tide: float) -> Vector2:
	return Vector2(TOWERS[i] + [100,0,-96][i] * tide, 204 + i*24 + 9*sin(tide*PI*(i+1)))


func _knot() -> Vector2:
	return Vector2(360,288).lerp(Vector2(480,178),_fold) + Vector2(32*sin(_fold*PI),0)


func target_at(local: Vector2) -> int:
	if measuring or size.x <= 0 or size.y <= 0:
		return -1
	var pos := local * BASE / size
	match line:
		"east5":
			for i in 5:
				if Rect2(point(i).x * 720 - 52, 176, 104, 108).has_point(pos):
					return i
		"coast8":
			for i in 3:
				if pos.distance_to(_stake(i,_drift)) < 45:
					return i
		"coast9":
			for i in range(1,5):
				if pos.distance_to(_tie(i)) < 48:
					return i
		"coast1":
			if pos.distance_to(_knot()) < 29:
				return 1
			if Rect2(263,190,194,105).has_point(pos):
				return 0
	return -1


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / BASE)
	match line:
		"east5": _calendar()
		"coast1": _bead()
		"coast9": _hand()
		"coast8": _tide()


func _word(copy: String, x: float, y: float, color: Color, pt := 30) -> void:
	draw_string(Panels.title_font(), Vector2(x - 64, y), copy, HORIZONTAL_ALIGNMENT_CENTER, 128, pt, color)


func _calendar() -> void:
	draw_texture_rect(PAGE,Rect2(Vector2.ZERO,BASE),false)
	var dates := ["初七","初八","初九","初十","十一"] if I18n.lang() == "zh" else ["7","8","9","10","11"]
	for i in 5:
		var x := point(i).x * 720
		_word(dates[i],x,138,INK,36)
		for y in [68,180]:
			draw_rect(Rect2(x-50,y,100,99),RED if mark == i and y == 180 else Color("8b4e2b99"),false,1.5)
		if i == 2:
			if done:
				_word(dates[i],x,245-64*(1-_finish),Color(RED,_finish),36)
			continue
		if i > 2:
			x -= 111*(1.0-_finish if done else 1.0)
		_word(dates[i],x,245,INK,36)


func _hand() -> void:
	# Pay the cord out from the little finger. Each knot stays fixed once
	# laid down. The free end rides up slightly until the cord is taut.
	var end := _tie(0).x - _reach * 412
	var length := _tie(0).x - end
	var drop := sin(_reach*PI)*13.0
	if length > 0:
		var source := Rect2(410,322,length*3.7,80)
		var dst := Rect2(end,216,length,12)
		draw_texture_rect_region(ROPE, dst, source)
	for i in 5:
		var p := _tie(i)
		if p.x < end: break
		var lift := drop * clampf(1.0-(p.x-end)/84,0,1)
		var dst := Rect2(p-Vector2(25,14+lift),Vector2(46,28))
		draw_texture_rect(SHADOW,Rect2(p-Vector2(25,5),Vector2(50,20)),false)
		draw_texture_rect_region(ROPE,dst,Rect2(40,278,268,169))
	if mark > 0:
		var pos := _tie(mark) - Vector2(0,46+26*(1.0-_finish))
		draw_texture_rect(ROSE,Rect2(pos-Vector2(24,24),Vector2(48,48)),false)
		_word("✓" if done else "×",pos.x,pos.y+8,INK if done else RED,24)


func _bead() -> void:
	draw_texture_rect(CLOTH,Rect2(Vector2.ZERO,BASE),false)
	var center := Vector2(360,245-(1.0-_fold)*10.0-42*sin(_turn*PI))
	var wobble := .12*sin(_pressed*TAU) if mark == 0 and not done else 0.0
	draw_texture_rect(SHADOW,Rect2(246,277,228,38),false)
	draw_set_transform(center*size/BASE,PI*(1.0-_turn)+wobble,size/BASE)
	draw_texture_rect_region(TOOLS,Rect2(-113,-54,226,108),BEAD)
	draw_set_transform(Vector2.ZERO,0,size/BASE)
	var eye := center + Vector2(0,25).rotated(PI*(1.0-_turn)+wobble)
	for target: Vector2 in [_knot(), Vector2(349,189)]:
		var strand := target-eye
		draw_set_transform(eye*size/BASE,strand.angle(),size/BASE)
		draw_texture_rect_region(ROPE,Rect2(0,-2,strand.length(),5),Rect2(400,322,800,80),Color("da914b"))
	draw_set_transform(Vector2.ZERO,0,size/BASE)
	draw_texture_rect_region(TOOLS,Rect2(_knot()-Vector2(28,19),Vector2(56,38)),KNOT)
	if mark == 0:
		var pts := PackedVector2Array()
		for j in range(2,3+int(_finish*(290 if moved else 145))):
			pts.append(Vector2(164+j,366 + (0.8*sin(j*.04) if done else 15*sin(j*.021))))
		draw_polyline(pts,INK,3,true)
		if not moved and _finish > .92:
			draw_circle(pts[-1],9,INK)


func _tide() -> void:
	draw_texture_rect(SEA,Rect2(Vector2.ZERO,BASE),false)
	for i in 3:
		var old := _stake(i,0)
		var at := _stake(i,_drift)
		if moved and i != 1:
			draw_texture_rect_region(TOOLS,Rect2(old-Vector2(40,48),Vector2(80,96)),STAKE,Color(1,1,1,.32*_drift))
		if mark == i:
			draw_texture_rect(ROSE,Rect2(at-Vector2(40,84),Vector2(80,80)),false)
		draw_texture_rect_region(TOOLS,Rect2(at-Vector2(40,48),Vector2(80,96)),STAKE)
