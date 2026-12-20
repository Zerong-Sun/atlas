extends "res://game/fx/ambient_layer.gd"
## Only the two people in each original row have cutouts. Documents, objects,
## outcome illustrations and all other sheets retain their full composition.
const SHEET = preload("res://assets/art/motion/cast.png")
const EYES := [
	[Vector2(280, 118), Vector2(331, 125), Color("bc7754")],
	[Vector2(142, 145), Vector2(194, 137), Color("995436")],
	[Vector2(267, 92), Vector2(318, 99), Color("ab663e")],
	[Vector2(251, 93), Vector2(314, 106), Color("c47b55")],
	[Vector2(275, 102), Vector2(330, 111), Color("975538")],
	[Vector2(215, 120), Vector2(276, 130), Color("8a4c2d")],
]
const JEWEL := [Vector2(202, 217), Vector2.ZERO, Vector2(242, 277),
	Vector2(379, 250), Vector2(200, 199), Vector2.ZERO]
var actor := -1


static func index_for(art: Texture2D) -> int:
	if not art is AtlasTexture or not art.atlas or art.atlas.resource_path != "res://assets/art/voyage-plates.png":
		return -1
	var cell: Vector2i = Vector2i(art.region.get_center() * 3 / art.atlas.get_size())
	return cell.y * 2 + cell.x if cell.x < 2 and cell.y < 3 else -1


func bind(target: TextureRect) -> void:
	var next := index_for(target.texture)
	if next != actor:
		elapsed = 0
		actor = next
	visible = actor >= 0
	target.self_modulate.a = 0.0 if visible else 1.0
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	queue_redraw()


func _draw() -> void:
	if actor < 0 or size.x <= 0 or size.y <= 0:
		return
	var t := elapsed if moving else 1.0
	var unit := minf(size.x, size.y) / 512.0
	var origin := (size - Vector2.ONE * 512 * unit) * 0.5
	draw_set_transform(origin, 0, Vector2.ONE * unit)
	var centre := Vector2(256, 252)
	draw_circle(centre, 230, Color("21232386"), true, -1, true)
	draw_circle(centre, 216, Color("ffe2a29e"), true, -1, true)
	draw_arc(centre, 225, 0, TAU, 104, Color("ffdf9e"), 2.4, true)
	for i in 9:
		var phi := i * 2.4 + t * 0.15
		var p := centre + Vector2.from_angle(phi) * (219 + 13 * sin(2 * t + i))
		draw_circle(p, 3 + i % 3, Color("ffe296"), true, -1, true)
	# A brief entrance behind the sill. The painting stays rigid. Only lids
	# and reflected light move after the character has settled.
	var settle := pow(maxf(0.0, 1.0 - t / 0.45), 3)
	draw_set_transform(origin + Vector2(-25, 9) * settle * unit, 0, Vector2.ONE * unit)
	var src := Rect2((actor % 3) * 512, 512 if actor >= 3 else 0, 512, 512)
	draw_texture_rect_region(SHEET, Rect2(0, 0, 512, 512), src)
	var blink := 1.0 - absf(fposmod(t + actor * 0.46, 4.37) - 2.05) / 0.11
	if moving and blink > 0:
		for j in 2:
			_lid(EYES[actor][j], EYES[actor][2], blink, j)
	var sparkle := maxf(0, sin(2.7*t + actor)) ** 8
	if JEWEL[actor] != Vector2.ZERO and moving:
		var gem: Vector2 = JEWEL[actor]
		for axis in [Vector2(11, 2), Vector2(-3, 15)]:
			draw_line(gem - axis * sparkle, gem + axis * sparkle, Color(1, 0.98, 0.85, sparkle), 2, true)
	var base := 494 if actor >= 3 else 498
	draw_line(Vector2(7, base), Vector2(505, base), Color("502b1f"), 8, true)
	draw_line(Vector2(6, base), Vector2(506, base), Color("ffd88a"), 3, true)


func _lid(eye: Vector2, skin: Color, amount: float, side: int) -> void:
	var far_eye := side == (0 if actor in [1, 5] else 1)
	var width := 10 if far_eye else 16
	var edge := PackedVector2Array()
	for x in range(-width, width + 1, 2):
		var curve := 1.0 - (float(x) / width) ** 2
		edge.append(eye + Vector2(x, curve * (14 * amount - 7) + x * (0.16 if actor in [3, 5] else 0.0)))
	var lid := edge.duplicate()
	lid.append(eye + Vector2(width, -11))
	lid.append(eye + Vector2(-width, -11))
	draw_colored_polygon(lid, skin)
	draw_polyline(edge, Color("482518"), 2, true)
