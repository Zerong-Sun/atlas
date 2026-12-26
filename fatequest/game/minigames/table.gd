extends Control

## Painted travel leaf, drawn in 520 × 436 design coordinates.
const Games = preload("res://core/minigames/city_games.gd")
const Leaf = preload("res://game/minigames/atelier.gd")
const HULL := preload("res://assets/minigames/atelier/hull.svg")
const PIER := preload("res://assets/minigames/atelier/pier.svg")
const SWELL := preload("res://assets/minigames/atelier/swell.svg")
const CHEST := preload("res://assets/minigames/atelier/chest.svg")
const SHIPS := {
	"venice": preload("res://assets/art/ic-travel-ship.webp"),
	"ormus": preload("res://assets/art/ic-travel-sail.webp"),
	"zayton": preload("res://assets/art/marker-ship.webp"),
}
const BONE := Color("fffdf5")
const GOLD := Color("774515")
const INK := Palette.INK
const SEA := Color("215456")
const RED := Palette.RED
signal stepped(index: int)
var live := false:
	set(value):
		live = value
		if not live: _highlight(-1)
var hover := -1
var ground: TextureRect
var culture := ""

var job_art := preload("res://game/minigames/job_art.gd").new()
signal job_pressed(index: int)
var game: Games
var selected := 0
var flip := false
const Die = preload("res://game/minigames/die_art.gd")
const Plates = preload("res://game/minigames/plates.gd")
const DELIVERY_END := .56
signal landed
var awaiting_landing := false
var progress := 1.0
var action := ""
var flights: Array = []
var porter_from: Vector2i
var boxes_from: Array
var promised := -1
var show_pair := false
var show_pearls := false
var illustrate := false
var _motion: Tween
signal picked(index: int)
signal loaded(index: int)

func set_scene(texture: Texture2D, city: String) -> void:
	if not ground: ground = Leaf.surface(self,texture)
	ground.texture = texture
	ground.visible = not UiScale.high_contrast
	culture = {"venice":"latin","kinsay":"east_asia","zayton":"east_asia",
		"maldive":"indian_ocean","cascar":"steppe"}.get(city,"islamic")
	_highlight(-1)

func _ready() -> void:
	mouse_exited.connect(_highlight.bind(-1))

func _highlight(id: int) -> void:
	if hover == id: return
	hover = id
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if id >= 0 else CURSOR_ARROW
	queue_redraw()

func _land() -> void:
	if not awaiting_landing: return
	awaiting_landing = false
	landed.emit()

func stop_motion() -> void:
	if _motion: _motion.kill()
	flights.clear()
	action = ""
	progress = 1.0
	_land()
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
	if t >= DELIVERY_END: _land()
	queue_redraw()

func deliver(ship: int, reply: int, index: int) -> void:
	flights.clear()
	for row in 2:
		var lane := reply if row == 0 else ship
		var hold: Array = game.dice.rival[lane] if row == 0 else game.dice.fleet[lane]
		var source := 1-index if row == 0 else index
		flights.append({"from":Vector2(206+108*source,361 if row == 1 else 367),"lane":lane,"face":hold.back(),
			"to":Vector2(78+156*lane+52*(hold.size()-1),103+122*row)})
	awaiting_landing = not game.dice.pair.is_empty()
	animate("load",.36 if not awaiting_landing else .65)
	if progress >= DELIVERY_END: _land()

func _text(x: float, y: float, copy: String, color := INK, pt := 17) -> void:
	draw_string(get_theme_default_font(), Vector2(x - 80, y), copy, HORIZONTAL_ALIGNMENT_CENTER, 160, pt, color)

func _die(center: Vector2, n: int, side: float, face: Color) -> void:
	var r := Rect2(center - Vector2.ONE * side/2, Vector2.ONE*side)
	if n == 0:
		draw_texture_rect(Leaf.ROSE,r.grow(-5),false,Color(1,1,1,.28))
		return
	Leaf.relief(self,Leaf.BONE,r,0,face)
	Die.stamp(self,r,n)

func delivering() -> bool:
	if action != "load" or game == null or game.dice == null: return false
	return progress < (1.0 if game.dice.turn == Games.Dice.ROUNDS else DELIVERY_END)

func _draw() -> void:
	if game == null: return
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(520,436))
	Leaf.binding(self,Vector2(520,436),culture)
	if game.trial:
		job_art.paint(self,game.trial)
		return
	if illustrate:
		var art: Array = Plates.PANELS[game.city]
		var crop: Rect2 = art[1]
		var extent := crop.size * minf(472/crop.size.x,330/crop.size.y)
		draw_texture_rect_region(art[0],Rect2(Vector2(260,205)-extent*.5,extent),crop)
		draw_string(get_theme_default_font(),Vector2(15,402),I18n.t("games.plate_"+game.city),HORIZONTAL_ALIGNMENT_CENTER,490,15,INK)
		return
	if game.quay != null:
		_dock()
		return
	var dice := game.dice
	if dice == null: return
	var in_flight := delivering()
	for i in 3:
		var x := 104 + 156*i
		var limit := int(dice.limits[i])
		var column := Rect2(x-70,28,140,272)
		Leaf.relief(self,HULL,column,0,Color.WHITE if hover != i else Color("fff9ce"))
		if promised == i:
			var rim := column.grow(2)
			draw_rect(rim,Color("86501b"),false,4)
			draw_rect(rim,Color("f6ca56"),false,2)
			draw_texture_rect(Leaf.ROSE,Rect2(x-17,9,34,34),false)
		_text(x,62,I18n.t("games.capacity") % [char(65+i),limit],GOLD,18)
		for row in 2:
			var hold: Array = dice.rival[i] if row == 0 else dice.fleet[i]
			var y := 103 + row*122
			if in_flight and flights[row].lane == i: hold = hold.slice(0,-1)
			var n := dice.load_value(hold)
			var tint := RED if n > limit else (GOLD if row == 0 else SEA)
			for j in 2:
				_die(Vector2(x-26+j*52,y), hold[j] if j < hold.size() else 0, 43, Color("ffe0a1") if row == 0 else BONE)
			var who := I18n.t("games.rival" if row == 0 else "games.you")
			_text(x,y+48,"%s  %d%s" % [who,n," → 0" if n > limit else (" ✓" if n == limit and hold.size() == 2 else "")],tint)
		if not in_flight and dice.turn < 6 and dice.fleet[i].size()==2 and dice.rival[i].size()==2:
			var result := signi(dice.value(dice.fleet[i],i)-dice.value(dice.rival[i],i))
			_text(x,181,I18n.t("games."+["ship_loss","ship_tie","ship_win"][result+1]),[RED,INK,SEA][result+1],17)
		else:
			Leaf.Art.place(self,SHIPS[game.city],Rect2(x-53,153,106,46))
		if dice.turn == 6 and not in_flight:
			var diff := dice.value(dice.fleet[i],i)-dice.value(dice.rival[i],i)
			_text(x,366,I18n.t("games."+["ship_loss","ship_tie","ship_win"][signi(diff)+1]), [RED,INK,SEA][signi(diff)+1],22)
	if in_flight:
		var time := progress if dice.turn == 6 else progress/DELIVERY_END
		for row in 2:
			var f: Dictionary = flights[row]
			var t := clampf((time-.28*(1-row))/.72,0,1)
			var pos: Vector2 = f.from.lerp(f.to,smoothstep(0.0,1.0,t))
			pos.y -= 36*4*t*(1-t)
			_die(pos,f.face,lerpf(68,43,t),Color("ffe0a1") if row == 0 else BONE)
		return
	if show_pearls:
		draw_arc(Vector2(260,79),293,1.12,2.02,48,Palette.EDGE,2,true)
		for i in 7:
			var p := Vector2(260,79) + Vector2.DOWN.rotated((3-i)*.15)*293
			Leaf.relief(self,Leaf.PEARL,Rect2(p-Vector2.ONE*20,Vector2.ONE*40))
	if show_pair and not dice.pair.is_empty():
		for i in 2:
			var p := Vector2(206+i*108,367)
			var chosen := i == selected
			var face := 7-dice.pair[i] if chosen and flip else dice.pair[i]
			var rolling := action == "roll" or action == "load" or (action == "flip" and chosen)
			if rolling and progress < 1.0:
				var t := inverse_lerp(DELIVERY_END,1.0,progress) if action == "load" else progress
				Die.roll(self,p-Vector2(0,6*(1.0 if action == "flip" else smoothstep(0,1,t)) if chosen else 0),68,face,BONE if chosen else Color("ffe0a1"),t,2*i-1,action == "flip")
			else:
				var height := 6.0 if chosen else 0.0
				if action == "select" and chosen: height *= smoothstep(0,1,progress)
				if not Motion.reduce_motion and hover == i+3: height += 3
				Leaf.shade(self,p+Vector2(2,34),Vector2(96,21+height))
				if chosen:
					Leaf.Art.flower(self,p+Vector2(0,39),culture,1.15)
				_die(p-Vector2(0,height),face,68,BONE if chosen else Color("ffe0a1"))

func _position(cell: Vector2i) -> Vector2:
	return Vector2(cell)*66+Vector2(62,53)

func _dock() -> void:
	var q := game.quay
	var water := Rect2(29,20,462,396)
	draw_texture_rect(SWELL,water,false)
	draw_texture_rect_region(Plates.QUAY,water,Rect2(0,85,436,645),Color(1,1,1,.65))
	draw_texture_rect_region(Plates.QUAY,Rect2(29,20,462,65),Rect2(0,87,436,142),Color(1,1,1,.66))
	for y in 6:
		for x in 7:
			var cell := Vector2i(x,y)
			var p := Vector2(x*66+62,y*66+53)
			var tile := Rect2(p-Vector2.ONE*32,Vector2.ONE*64)
			if cell in q.walls:
				draw_texture_rect_region(job_art.SEA,tile.grow(1),Rect2(0,x*53+y*71,94,95),Color(.8,.94,.99,.19))
				continue
			Leaf.relief(self,PIER,tile.grow(1),0,Color.WHITE.darkened(.055*((x+y*3)%3)))
			if cell in q.berths:
				draw_arc(p,22,0,TAU,44,Color("875830"),6,true)
				draw_arc(p,22,0,TAU,44,Color.WHITE,4,true)
				Leaf.Art.flower(self,p,culture,1.1)
			if hover in range(4) and cell == q.porter+q.STEPS[hover]:
				draw_rect(tile,Color("ffecab63"))
	var sliding := action == "walk" and progress < 1.0
	var t := 1.0-pow(1-progress,2)
	for i in q.boxes.size():
		var p := _position(q.boxes[i])
		if sliding: p = _position(boxes_from[i]).lerp(p,t)
		var tile := Rect2(p-Vector2.ONE*32,Vector2.ONE*64)
		Leaf.relief(self,CHEST,tile.grow(-1),3)
		if q.boxes[i] in q.berths:
			draw_arc(p-Vector2(0,3),23,0,TAU,48,Color.WHITE,3,true)
	var pos := _position(q.porter)
	if sliding: pos = _position(porter_from).lerp(pos,t) - Vector2(0,sin(t*PI)*4)
	var sprite := preload("res://game/ui/lesson_art.gd").prop("traveler")
	Leaf.shade(self,pos+Vector2(1,22),Vector2(55,18))
	Leaf.Art.place(self,sprite,Rect2(pos-Vector2(32,42),Vector2(64,68)))

func _hit(p: Vector2) -> int:
	if not live or game == null or game.settled: return -1
	if game.trial:
		return job_art.hit(game.trial,p)
	elif game.quay:
		var q := game.quay
		for i in 4:
			var dest: Vector2i = q.porter+q.STEPS[i]
			if dest not in q.walls and _position(dest).distance_to(p) <= 32: return i
	elif game.dice and show_pair and not delivering():
		for i in 2:
			if p.distance_to(Vector2(206+i*108,367)) < 44: return i+3
		for i in 3:
			if game.dice.fleet[i].size() < 2 and Rect2(34+i*156,32,140,265).has_point(p): return i
	return -1

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	var id := _hit(event.position * Vector2(520,436) / size)
	_highlight(id)
	if id < 0 or event is InputEventMouseMotion: return
	if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not event.double_click:
		accept_event()
		if game.trial: job_pressed.emit(id)
		elif game.quay: stepped.emit(id)
		elif id >= 3: picked.emit(id-3)
		else: loaded.emit(id)
