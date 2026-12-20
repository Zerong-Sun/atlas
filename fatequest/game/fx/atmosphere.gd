extends "res://game/fx/ambient_layer.gd"
## Outdoor plates only. Positions for lights and reflections are measured in
## the uncropped painting, not the window. Do not spill onto the dialog.
const SWALLOWS = preload("res://assets/art/motion/swallows.png")
const LAKES := ["scene-hangzhou-lake", "scene-kinsay"]
const DRY := ["scene-herat-road", "scene-kerman-dunes", "scene-lop-desertedge",
	"scene-dunhuang", "scene-band-west-caravan", "scene-band-central-yam",
	"scene-band-central-camp", "scene-band-steppe-yamroad", "load-desert", "load-steppe"]
const SKY := ["city-kinsay-entry", "scene-band-china-bridge", "scene-band-china-canal",
	"scene-samarcanda-orchard", "scene-venice-quay", "scene-hormuz-port", "scene-acre-wall",
	"scene-voyage-sea", "scene-quanzhou-harbor", "scene-band-india-port", "quay",
	"scene-band-maritime-shipyard", "load-canal", "load-port"]

var plate := ""
var rain := false
var dusty := false
var leaves := false
var birds := false
var _aspect := 1.0


func bind(texture: Texture2D, weather := "", band := "") -> void:
	clip_contents = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var next := texture.resource_path.get_file().get_basename() if texture else ""
	var wet := weather in ["rain", "storm"]
	if next != plate or wet != rain:
		elapsed = 0.0
	plate = next
	rain = wet
	_aspect = texture.get_width() / float(texture.get_height()) if texture else 1.0
	var entry := plate.begins_with("city-") and plate.ends_with("-entry")
	dusty = plate in DRY or (entry and band in ["central_asia", "steppe", "west_asia"])
	leaves = plate in LAKES or plate in ["scene-band-china-bridge", "scene-band-china-canal",
		"scene-samarcanda-orchard", "load-canal"] or (entry and band == "china")
	birds = plate in SKY or (entry and not dusty)
	visible = texture != null and (wet or leaves or dusty or birds or plate == "load-seaship")
	queue_redraw()


func _draw() -> void:
	if not moving or size.x <= 0 or size.y <= 0:
		return
	var t := elapsed
	var gust := sin(t * 1.42) + 0.32 * sin(t * 3.13)
	if rain:
		_draw_rain(t, gust)
		return
	if leaves or dusty:
		_draw_wind(t, dusty)
	if birds:
		_draw_flock(t)
	var art := Vector2(_aspect, 1) * maxf(size.x / _aspect, size.y)
	draw_set_transform((size - art) * 0.5, 0, art / Vector2(1600, 900))
	if plate in LAKES:
		_draw_lake(t)
	elif plate == "city-kinsay-entry":
		_glints(t, Rect2(1288, 498, 107, 168))
	elif plate == "load-seaship":
		_glints(t, Rect2(857, 490, 535, 71))


func _draw_rain(t: float, gust: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.16, 0.24, 0.21))
	var slant := 0.22 + 0.08 * gust
	for i in 336:
		var depth := (i % 7) / 6.0
		var turn := t * (0.89 + 0.84 * depth) + i * 0.618034
		var u := fposmod(turn, 1.0)
		var hit := Vector2(fposmod(i * 0.75488 + floorf(turn) * 0.713, 1.0),
			0.65 + 0.42 * fposmod(i * 0.173, 1.0)) * size
		var ink := Color(0.79, 0.91, 1, 0.18 + 0.36 * depth)
		if u < 0.88:
			var p := hit + Vector2(slant, -1) * (1 - u / 0.88) * (hit.y + 36)
			draw_line(p, p + Vector2(slant, -1) * (10 + 26 * depth), ink, 0.85 + depth, true)
		elif i % 3 == 0:
			var v := (u - 0.88) / 0.12
			ink.a *= 1 - v
			for side in [-1.0, 1.0]:
				draw_circle(hit + Vector2(side * 8 * v, -18 * v * (1 - v)), 1.35, ink)


func _draw_wind(t: float, sand: bool) -> void:
	if sand:
		# Fast, low plumes trail the slower gusts in the middle distance.
		for i in 4:
			var u := fposmod(t * 0.31 + i * 0.257, 1.0)
			var tip := Vector2((1.45 * u - 0.15) * size.x, (0.62 + i * 0.096) * size.y)
			for j in 24:
				var v := j / 24.0
				var p := tip - Vector2(v * 285, (9 + 23 * v) * sin(v * 4.3 + t * 4 + i))
				draw_circle(p, 3 + v * 19, Color(1, 0.84, 0.55, 0.105 * (1 - v)), true, -1, true)
	var count := 86 if sand else 19
	for i in count:
		var phase := 12.7 * i
		var depth := (i % 5) / 4.0
		var angle := phase + t * (2.4 + depth)
		var x := fposmod(0.73451 * i + t * (0.09 + 0.07 * depth) + 0.036 * sin(t * 1.42 + depth), 1.2) - 0.1
		var y := fposmod(phase * 0.37 + t * (0.064 + 0.039 * depth), 1.2) - 0.1
		if sand:
			y = 0.48 + 0.48 * fposmod(i * 0.618, 1.0) + 0.04 * sin(angle * 0.5)
			var p := Vector2(x, y) * size
			draw_line(p, p + Vector2(2 + 16 * depth, -cos(angle)), Color(1, 0.81, 0.46, 0.23 + depth * 0.49), 1.1 + depth, true)
		else:
			var p := Vector2(x, y + 0.042 * sin(angle)) * size
			var axis := Vector2.from_angle(0.35 + 1.08 * cos(angle)) * (6 + depth * 8)
			var side := axis.orthogonal() * (0.12 + 0.21 * absf(sin(1.4 * angle)))
			var ink := Color("edb650") if i % 3 else Color("a8a449")
			draw_colored_polygon([p-axis, p+side, p+axis, p-side*0.6], ink)
			draw_line(p-axis, p+axis*0.56, Color("84512bb0"), 1, true)


func _draw_flock(t: float) -> void:
	# Align each drawing on the breast. A short burst of wingbeats then a glide.
	for i in 3:
		var u := (fposmod(t + 1.7, 11.0) - 0.47 * i) / 5.7
		if u < 0 or u > 1:
			continue
		var beat := fposmod(t + 0.11 * i, 1.28)
		var frame := int(beat * 24) % 6 if beat < 0.75 else 2
		var src := Rect2((frame % 3) * 512, 512 if frame >= 3 else 0, 512, 512)
		var anchor := Vector2([312, 326, 335, 312, 326, 335][frame], 245 if frame >= 3 else 330)
		var scale_bird: float = [0.172, 0.113, 0.138][i] * clampf(size.x / 1450, 0.8, 1.45)
		var p := Vector2(1.18 * u - 0.09, 0.17 + 0.045 * i + 0.06 * sin(7*u + i)) * size
		draw_texture_rect_region(SWALLOWS, Rect2(p - anchor * scale_bird, src.size * scale_bird), src)


func _draw_lake(t: float) -> void:
	for lamp: Vector2 in [Vector2(335, 116), Vector2(187, 209)]:
		var strength := 1 + 0.17 * sin(4*t + lamp.x) + 0.08 * sin(7*t)
		for j in 8:
			draw_circle(lamp, (10 + 8*j)*strength, Color(1, 0.68, 0.15, 0.062), true, -1, true)
		var bob := lamp + Vector2(6 * sin(t * 2.2 + lamp.x), 53)
		draw_line(lamp + Vector2(0, 18), bob, Color("90411d"), 2, true)
		draw_circle(bob, 4, Color("ffda79"))
	_glints(t, Rect2(447, 390, 442, 160))
	_glints(t, Rect2(973, 752, 569, 102))
	for i in 23:
		var phase := t * 1.65 + 32.1 * i
		var p := Vector2(65 + (i * 153 % 625), 135 + (i * 73 % 251)) + Vector2(38 * sin(phase * 0.41), 18 * cos(phase))
		var light := Color(1, 0.93, 0.46, 0.45 * (1 + sin(phase)))
		draw_circle(p, 2.7, light)
		light.a *= 0.15
		draw_circle(p, 8, light)


func _glints(t: float, water: Rect2) -> void:
	for i in 38:
		var phase := t * (2.3 + i % 4) + 32.1 * i
		var p := water.position + Vector2(fposmod(i * 0.618, 1), fposmod(i * 0.237, 1)) * water.size
		p += Vector2(10 * sin(phase * 0.54), 2 * cos(phase))
		var a := maxf(0, sin(phase))
		draw_line(p, p + Vector2(9 + 17 * a, 0), Color(1, 0.86, 0.58, 0.68 * a), 2, true)
