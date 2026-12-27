extends Control

## The left pan carries the inspected parcel, the right the player's weights.
## Keep the previous angle when switching lots so the beam visibly reacts.
var load_weight := 0
var weights := 0
var beam := 0.0
var target := 0.0
var seal := ""
var numeral := ""
var icon: Texture2D
const WOOD := Color("684329")
const BRASS := Color("ac7c37")
const INK := Color("254c51")

func _init() -> void:
	custom_minimum_size = Vector2(240,148)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)

func compare(amount: int, weight: int, stamp: String, unit: String) -> void:
	load_weight = amount
	weights = weight
	seal = stamp
	numeral = unit
	target = clampf(float(weights-load_weight)*.11,-.2,.2)
	if Motion.reduce_motion:
		beam = target
	else:
		set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	beam = move_toward(beam,target,delta*1.4)
	queue_redraw()
	if is_equal_approx(beam,target): set_process(false)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("eee1c5"))
	var pivot := Vector2(size.x*.5,44)
	var reach := minf(126,size.x*.31)
	draw_line(pivot,pivot+Vector2(0,83),WOOD,8,true)
	draw_line(pivot+Vector2(-35,83),pivot+Vector2(35,83),WOOD,8,true)
	var arm := Vector2.RIGHT.rotated(beam)*reach
	draw_line(pivot-arm,pivot+arm,INK,6,true)
	draw_line(pivot,pivot+Vector2.UP.rotated(beam)*30,WOOD,3,true)
	draw_circle(pivot,8,BRASS,true,-1,true)
	draw_circle(pivot+Vector2(0,-33),4,INK,true,-1,true)
	for side in [-1,1]:
		var top: Vector2 = pivot+arm*side
		var pan: Vector2 = top+Vector2(0,67)
		for edge in [-1,1]:
			draw_line(top,pan+Vector2(44*edge,0),WOOD,1.5,true)
		draw_circle(top,5,BRASS,true,-1,true)
		draw_line(pan-Vector2(46,0),pan+Vector2(46,0),BRASS,6,true)
		if side < 0:
			if icon: draw_texture_rect(icon,Rect2(pan-Vector2(21,45),Vector2(42,42)),false)
			draw_circle(pan+Vector2(19,-16),12,Color("9b3d24"),true,-1,true)
			draw_string(get_theme_default_font(),pan+Vector2(7,-11),seal,HORIZONTAL_ALIGNMENT_CENTER,24,15,Color.WHITE)
		else:
			draw_rect(Rect2(pan-Vector2(31,28),Vector2(62,26)),INK)
			draw_rect(Rect2(pan-Vector2(9,36),Vector2(18,8)),BRASS)
			draw_string(get_theme_default_font(),pan-Vector2(30,9),numeral,HORIZONTAL_ALIGNMENT_CENTER,60,16,Color.WHITE)
