extends "res://game/fx/ambient_layer.gd"
## Only the two people in each original row have cutouts. Documents, objects,
## outcome illustrations and all other sheets retain their full composition.
const SHEET = preload("res://assets/art/motion/cast.png")
# Each eye has its own corners and arch in cell coordinates. The two eyes
# differ in perspective and light, especially on the turbaned figures.
const EYES := [
	[[Vector2(261, 120), Vector2(297, 124), 9, Color("ca845a")],
	 [Vector2(320, 127), Vector2(340, 129), 8, Color("ba7450")]],
	[[Vector2(130, 148), Vector2(154, 147), 6, Color("96502d")],
	 [Vector2(180, 142), Vector2(216, 137), 7, Color("a35b39")]],
	[[Vector2(246, 96), Vector2(280, 96), 8, Color("b46d3b")],
	 [Vector2(306, 100), Vector2(325, 103), 6, Color("a26138")]],
	[[Vector2(231, 92), Vector2(269, 97), 6, Color("d58656")],
	 [Vector2(299, 103), Vector2(328, 113), 5, Color("d68c5e")]],
	[[Vector2(257, 107), Vector2(292, 109), 10, Color("9b5f42")],
	 [Vector2(320, 112), Vector2(341, 117), 9, Color("84503a")]],
	[[Vector2(204, 115), Vector2(231, 127), 8, Color("80452b")],
	 [Vector2(262, 131), Vector2(299, 137), 10, Color("88482a")]],
]
const JEWEL := [Vector2(202, 217), Vector2.ZERO, Vector2(242, 277),
	Vector2(379, 250), Vector2(200, 199), Vector2.ZERO]
var actor := -1


static func index_for(art: Texture2D) -> int:
	if not art is AtlasTexture or not art.atlas or art.atlas.resource_path != "res://assets/art/voyage-plates.png":
		return -1
	# A crop's centre alone cannot distinguish a person from a large region
	# spanning several cells, or an unset AtlasTexture region at the origin.
	const ACTOR_CELLS := [0, 1, 3, 4, 6, 7]
	for i in ACTOR_CELLS.size():
		if art.region.is_equal_approx(MapArt.grid_region(art.atlas, ACTOR_CELLS[i], 3, 3)):
			return i
	return -1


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
	var blink := 1.0 - absf(fposmod(t + actor * 0.24, 4.37) - 2.05) / 0.11
	if moving and blink > 0:
		for eye in EYES[actor]:
			_lid(eye[0], eye[1], eye[2], eye[3], blink)
	var sparkle := maxf(0, sin(2.7*t + actor)) ** 8
	if JEWEL[actor] != Vector2.ZERO and moving:
		var gem: Vector2 = JEWEL[actor]
		for axis in [Vector2(11, 2), Vector2(-3, 15)]:
			draw_line(gem - axis * sparkle, gem + axis * sparkle, Color(1, 0.98, 0.85, sparkle), 2, true)
	var base := 494 if actor >= 3 else 498
	draw_line(Vector2(7, base), Vector2(505, base), Color("502b1f"), 8, true)
	draw_line(Vector2(6, base), Vector2(506, base), Color("ffd88a"), 3, true)


func _lid(left: Vector2, right: Vector2, arch: float, skin: Color, amount: float) -> void:
	# Build short strips between the upper crease and the descending lashes.
	# Feather the crease, taper both ends and leave the brow and cheeks intact.
	var lashes := PackedVector2Array()
	var last := PackedVector2Array()
	var previous := PackedColorArray()
	for i in 17:
		var u := (i + 0.01) / 16.02
		var curve := sin(PI * u) ** 0.78
		var point := left.lerp(right, u)
		var top := point - Vector2.DOWN * arch * curve
		var edge := top + Vector2.DOWN * (arch + 4.0) * curve * amount
		lashes.append(edge + Vector2.DOWN * 0.95 * curve)
		var strip := PackedVector2Array([top - Vector2.DOWN * 3.5 * curve, top,
			top.lerp(edge, 0.6), edge + Vector2.DOWN * curve])
		var shade := skin.darkened(0.26 * absf(2*u - 1))
		var colors := PackedColorArray([Color(shade, 0), shade.darkened(0.12),
			shade.lightened(0.09), shade.darkened(0.23)])
		if i > 0:
			for j in 3:
				draw_polygon([last[j], strip[j], strip[j+1], last[j+1]],
					[previous[j], colors[j], colors[j+1], previous[j+1]])
		last = strip
		previous = colors
	draw_polyline(lashes, Color("3a1c14"), 1.9, true)
