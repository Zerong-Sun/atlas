extends "res://game/fx/ambient_layer.gd"
## A knotted silk marker hangs from the upper edge of the selected miniature.
# Keep the same clearance contract for the chart.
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
	var art := preload("res://game/ui/field_art.gd")
	var swing := (.076*sin(elapsed*3.7)+.035*sin(elapsed*5.2)) if moving else 0.0
	draw_set_transform(Vector2(15,-39),swing)
	draw_texture_rect_region(art.TRIM,Rect2(-9,1,20,38),art.TIE,Color(0,0,0,.55))
	draw_texture_rect_region(art.TRIM,Rect2(-10,0,20,38),art.TIE)
