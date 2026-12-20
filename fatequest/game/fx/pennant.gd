extends "res://game/fx/ambient_layer.gd"
## The pole and hit target never move. Waves travel outwards along the cloth.
# Maximum extent of the moving hem, finial and pole around the anchor.
const BOUNDS := Rect2(-4, -40, 39, 41)


func fits(area: Rect2, exclusions: Array[Rect2]) -> bool:
	var bounds := Rect2(position + BOUNDS.position, BOUNDS.size)
	if not area.encloses(bounds):
		return false
	for rect in exclusions:
		if bounds.intersects(rect):
			return false
	return true


func _draw() -> void:
	var gold := Color("ffd883")
	draw_line(Vector2.ZERO, Vector2(0, -35), Color("502816"), 3, true)
	draw_line(Vector2.ZERO, Vector2(0, -35), gold, 1, true)
	draw_circle(Vector2(0, -36), 3.3, Color("802515"), true, -1, true)
	draw_circle(Vector2(0, -36), 2, gold)
	var hem := PackedVector2Array()
	var cloth := PackedVector2Array()
	for i in 16:
		var x := i / 15.0
		var wave := x * (sin(8.0 * elapsed - x * 5) * 3 + sin(13 * elapsed - x * 9)) if moving else 0.0
		var p := Vector2(1 + x * 31, -32 + wave + x * 3)
		hem.append(p)
		cloth.append(p + Vector2(0, 16 - 12 * x * x))
	cloth.reverse()
	cloth.append_array(hem)
	draw_colored_polygon(cloth, Color("ac301d"))
	draw_polyline(cloth, Color("6b2216"), 1.4, true)
	draw_polyline(hem, gold, 1.5, true)
	draw_circle(Vector2(9, -24), 3, gold)
