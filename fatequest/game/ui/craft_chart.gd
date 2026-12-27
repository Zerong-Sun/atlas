extends Control

## The torn square is rotated independently of the surviving road. The same
## three pins can be reached by clicking, tracing, or the keyboard buttons.
signal touched(index: int)
var turns := 0
var direction := 0
var pins := 0
var ready_to_draw := false
var ink := Color("214e56")
var red := Color("9a3f25")
var tracing := false

func _init() -> void:
	custom_minimum_size = Vector2(240,188)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND

func _points() -> PackedVector2Array:
	var heading := Vector2.UP.rotated(direction*PI/4)
	var half := minf(size.x*.28,size.y*.36)
	var mid := size*.5
	var offset := heading.orthogonal()*half*.48
	return PackedVector2Array([mid-heading*half-offset,mid,mid+heading*half-offset])

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		tracing = event.pressed
		if tracing: _hit(event.position,false)
		accept_event()
	elif event is InputEventMouseMotion and tracing and ready_to_draw:
		_hit(event.position,true)

func _hit(p: Vector2, drag: bool) -> void:
	var points := _points()
	for i in 3:
		if points[i].distance_to(p) < (30 if i == 1 else 22):
			if not drag or i == pins:
				touched.emit(i)
			return

func _draw() -> void:
	var pts := _points()
	var mid := pts[1]
	var paper := Color("eedfbb")
	var dim := Color("a98852",.25)
	draw_rect(Rect2(Vector2.ZERO,size),paper)
	for x in range(0,int(size.x),24):
		draw_line(Vector2(x,0),Vector2(x,size.y),dim)
	for y in range(0,int(size.y),24):
		draw_line(Vector2(0,y),Vector2(size.x,y),dim)
	var compass := Vector2(40,46)
	for i in 8:
		draw_line(compass,compass+Vector2.UP.rotated(i*PI/4)*22,ink,1,true)
	draw_colored_polygon(PackedVector2Array([compass+Vector2(0,-24),compass+Vector2(-6,5),compass+Vector2(6,5)]),red)
	var font := get_theme_default_font()
	draw_string(font,compass+Vector2(-7,-26),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)
	for i in [0,2]:
		draw_dashed_line(pts[i],mid,ink,3,6)
	var tile := Rect2(mid-Vector2.ONE*32,Vector2.ONE*64)
	draw_rect(tile,Color("f8eed6"))
	draw_rect(tile,red if turns else ink,false,2)
	for i in [0,2]:
		var v := (pts[i]-mid).rotated(turns*PI/2)
		draw_line(mid,mid+v*(32/maxf(absf(v.x),absf(v.y))),ink,3,true)
	for i in range(1,pins):
		draw_line(pts[i-1],pts[i],red,5,true)
	for i in 3:
		draw_circle(pts[i],15,red if i < pins else ink,true,-1,true)
		draw_string(font,pts[i]+Vector2(-14,6),["A","B","C"][i],HORIZONTAL_ALIGNMENT_CENTER,28,17,Color.WHITE)
