extends Control

## Inked gaming cloth, drawn in 520 × 436 design coordinates.
const Games = preload("res://core/minigames/city_games.gd")
const BONE := Color("f8e9cb")
const GOLD := Color("e3b970")
const INK := Color("142933")
const SEA := Color("80d1c8")
const RED := Color("ff9880")
var job_art := preload("res://game/minigames/job_art.gd").new()
signal job_pressed(index: int)
var game: Games
var selected := 0
var flip := false
const Die = preload("res://game/minigames/die_art.gd")
const Plates = preload("res://game/minigames/plates.gd")
var progress := 1.0
var action := ""
var flights: Array = []
var porter_from: Vector2i
var boxes_from: Array
var promised := -1
var _styles := {}
var show_pair := false
var show_pearls := false
var illustrate := false
var _motion: Tween
signal picked(index: int)
signal loaded(index: int)

func stop_motion() -> void:
	if _motion: _motion.kill()
	flights.clear()
	action = ""
	progress = 1.0
	queue_redraw()

func animate(kind: String, duration: float) -> void:
	if _motion: _motion.kill()
	action = kind
	progress = 1.0
	if Motion.allows(Motion.Kind.MOVE) and Motion.duration_scale > 0 and DisplayServer.get_name() != "headless":
		progress = 0.0
		_motion = create_tween()
		_motion.tween_method(_advance,0.0,1.0,Motion.dur(duration,Motion.Kind.MOVE))
	queue_redraw()

func _advance(t: float) -> void:
	progress = t
	queue_redraw()

func deliver(ship: int, reply: int, index: int) -> void:
	flights.clear()
	for row in 2:
		var lane := reply if row == 0 else ship
		var hold: Array = game.dice.rival[lane] if row == 0 else game.dice.fleet[lane]
		var source := 1-index if row == 0 else index
		flights.append({"from":Vector2(206+108*source,367),"lane":lane,"face":hold.back(),
			"to":Vector2(78+156*lane+52*(hold.size()-1),103+122*row)})
	animate("load",.28 if game.dice.pair.is_empty() else .62)

func _rect(rect: Rect2, fill: Color, radius := 7) -> void:
	var key := Vector2i(fill.to_rgba32(),radius)
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		_styles[key] = style
	draw_style_box(_styles[key], rect)

func _text(x: float, y: float, copy: String, color := BONE, pt := 17) -> void:
	draw_string(get_theme_default_font(), Vector2(x - 80, y), copy, HORIZONTAL_ALIGNMENT_CENTER, 160, pt, color)

func _die(center: Vector2, n: int, side: float, face: Color) -> void:
	var r := Rect2(center - Vector2.ONE * side/2, Vector2.ONE*side)
	_rect(r.grow(1), Color("101a24"))
	if n == 0:
		_rect(r.grow(-2), Color("2a4551"))
		draw_arc(center, side * .14, 0, TAU, 20, Color("527080"), 1.5, true)
		return
	_rect(r, face.darkened(.37))
	_rect(Rect2(r.position - Vector2(0,3),r.size), face)
	draw_rect(r.grow(-4),Color(INK,.26),false,1)
	var dots := []
	if n % 2: dots.append(Vector2.ZERO)
	if n >= 2: dots.append_array([Vector2(-1,-1),Vector2(1,1)])
	if n >= 4: dots.append_array([Vector2(-1,1),Vector2(1,-1)])
	if n == 6: dots.append_array([Vector2.LEFT, Vector2.RIGHT])
	for d: Vector2 in dots:
		draw_circle(center + d*side*.244 - Vector2(0,3),side*.082,Palette.RED if n in [1,4] else INK,true,-1,true)
		draw_circle(center + d*side*.244 - Vector2(0,3),side*.030,face,true,-1,true)

func _draw() -> void:
	if game == null: return
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(520,436))
	_rect(Rect2(0,0,520,436), INK, 14)
	if game.trial:
		draw_rect(Rect2(9,9,502,418), Color("937b52"), false, 1)
		job_art.paint(self,game.trial)
		return
	if not UiScale.high_contrast and not illustrate:
		var plate: Array = Plates.PANELS[game.city]
		draw_texture_rect_region(plate[0],Rect2(6,6,508,424),plate[1],Color(1,1,1,.38))
	draw_rect(Rect2(9,9,502,418), Color("937b52"), false, 1)
	if illustrate:
		var art: Array = Plates.PANELS[game.city]
		var crop: Rect2 = art[1]
		var extent := crop.size * minf(472/crop.size.x,330/crop.size.y)
		draw_texture_rect_region(art[0],Rect2(Vector2(260,205)-extent*.5,extent),crop)
		draw_string(get_theme_default_font(),Vector2(15,402),I18n.t("games.plate_"+game.city),HORIZONTAL_ALIGNMENT_CENTER,490,15,BONE)
		return
	if game.quay != null:
		_dock()
		return
	var dice := game.dice
	if dice == null: return
	var delivering := action == "load" and progress < (1.0 if dice.turn == 6 else .452)
	for i in 3:
		var x := 104 + 156*i
		var limit := int(dice.limits[i])
		_rect(Rect2(x-70,32,140,265), Color("1e3945"))
		if promised == i:
			draw_rect(Rect2(x-70,32,140,265),GOLD,false,2)
		_text(x,62,I18n.t("games.capacity") % [char(65+i),limit],GOLD,18)
		for row in 2:
			var hold: Array = dice.rival[i] if row == 0 else dice.fleet[i]
			var y := 103 + row*122
			if delivering and flights[row].lane == i: hold = hold.slice(0,-1)
			var n := dice.load_value(hold)
			var tint := RED if n > limit else (GOLD if row == 0 else SEA)
			for j in 2:
				_die(Vector2(x-26+j*52,y), hold[j] if j < hold.size() else 0, 43, tint)
			var who := I18n.t("games.rival" if row == 0 else "games.you")
			_text(x,y+48,"%s  %d%s" % [who,n," → 0" if n > limit else (" ✓" if n == limit and hold.size() == 2 else "")],tint)
		for j in 4:
			draw_arc(Vector2(x-42+j*28,161),17,.63,PI-.63,12,Color("679398"),1.4,true)
		if dice.turn == 6 and not delivering:
			var diff := dice.value(dice.fleet[i],i)-dice.value(dice.rival[i],i)
			_text(x,366,I18n.t("games."+["ship_loss","ship_tie","ship_win"][signi(diff)+1]), [RED,BONE,SEA][signi(diff)+1],22)
	if delivering:
		var time := progress if dice.turn == 6 else progress/.452
		for row in 2:
			var f: Dictionary = flights[row]
			var t := clampf((time-.17*(1-row))/.83,0,1)
			var pos: Vector2 = f.from.lerp(f.to,smoothstep(0.0,1.0,t))
			pos.y -= 36*4*t*(1-t)
			_die(pos,f.face,lerpf(68,43,t),GOLD if row == 0 else SEA)
		return
	if show_pearls:
		for i in 7:
			var p := Vector2(134 + i*42,344+sin(i*PI/6)*28)
			draw_circle(p,18,GOLD,true,-1,true)
			draw_circle(p,16,BONE,true,-1,true)
			draw_circle(p-Vector2(5,5),5,Color.WHITE,true,-1,true)
	if show_pair and not dice.pair.is_empty():
		for i in 2:
			var p := Vector2(206+i*108,367)
			var chosen := i == selected
			var face := 7-dice.pair[i] if chosen and flip else dice.pair[i]
			var rolling := action == "roll" or action == "load" or (action == "flip" and chosen)
			if rolling and progress < 1.0:
				var t := inverse_lerp(.452,1.0,progress) if action == "load" else progress
				Die.roll(self,p,62,face,BONE if chosen else GOLD,t,2*i-1,action == "flip")
			else:
				if chosen: _rect(Rect2(p-Vector2(42,44),Vector2(84,86)),SEA,12)
				_die(p,face,68,BONE if chosen else GOLD)

func _position(cell: Vector2i) -> Vector2:
	return Vector2(cell)*66+Vector2(62,53)

func _dock() -> void:
	var q := game.quay
	for y in 6:
		for x in 7:
			var cell := Vector2i(x,y)
			var p := Vector2(x*66+62,y*66+53)
			var tile := Rect2(p-Vector2.ONE*32,Vector2.ONE*64)
			_rect(tile,Color("315362") if cell in q.walls else Color("987451"),4)
			if cell in q.walls:
				for j in 2: draw_arc(p+Vector2(0,-15+j*10),16,.5,PI-.5,14,Color("669ea4"),2,true)
				continue
			for j in [-16,0,16]: draw_line(p+Vector2(-32,j),p+Vector2(32,j),Color("765638"),1.5)
			if cell in q.berths:
				draw_circle(p,22,BONE,false,3,true)
				draw_circle(p,6,BONE)
	var sliding := action == "walk" and progress < 1.0
	var t := 1.0-pow(1-progress,2)
	for i in q.boxes.size():
		var p := _position(q.boxes[i])
		if sliding: p = _position(boxes_from[i]).lerp(p,t)
		var tile := Rect2(p-Vector2.ONE*32,Vector2.ONE*64)
		_rect(tile.grow(-6),SEA if q.boxes[i] in q.berths else GOLD,3)
		draw_rect(tile.grow(-11),INK,false,2)
		for j in [-1,1]:
			draw_line(p-Vector2(20,j*20),p+Vector2(20,j*20),INK,3,true)
	var pos := _position(q.porter)
	if sliding: pos = _position(porter_from).lerp(pos,t) - Vector2(0,sin(t*PI)*4)
	var sprite := preload("res://game/ui/lesson_art.gd").prop("traveler")
	draw_texture_rect(sprite,Rect2(pos-Vector2.ONE*29,Vector2.ONE*58),false)

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT): return
	if game != null and game.trial:
		if not event.double_click:
			var point: Vector2 = event.position * Vector2(520,436) / size
			for id in job_art.hits:
				if job_art.hits[id].has_point(point):
					job_pressed.emit(id)
					break
		return
	if game == null or game.settled or game.dice == null or not show_pair: return
	if event.double_click: return
	var p: Vector2 = event.position * Vector2(520,436) / size
	for i in 2:
		if p.distance_to(Vector2(206+i*108,367)) < 44: picked.emit(i)
	for i in 3:
		if Rect2(34+i*156,32,140,265).has_point(p): loaded.emit(i)
