extends "res://game/fx/ambient_layer.gd"
## Outdoor plates only. Positions for lights and reflections are measured in
## the uncropped painting, not the window. Do not spill onto the dialog.
const Art = preload("res://game/ui/field_art.gd")
const LEAF = preload("res://assets/art/ic-misc-leaf.webp")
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
	_aspect = texture.get_width() / float(texture.get_height()) if texture else 1.0
	var entry := plate.begins_with("city-") and plate.ends_with("-entry")
	rain = wet  # SceneDensity excludes indoor scenes before binding.
	dusty = plate in DRY or (entry and band in ["central_asia", "steppe", "west_asia"])
	leaves = plate in LAKES or plate in ["scene-band-china-bridge", "scene-band-china-canal",
		"scene-samarcanda-orchard", "load-canal"] or (entry and band == "china")
	birds = plate in SKY or (entry and not dusty)
	visible = texture != null and (rain or leaves or dusty or birds or plate == "load-seaship")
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
	for i in 84:
		var depth := (i % 7) / 6.0
		var u := fposmod(t*(.56+.42*depth)+i*.618,1.0)
		var pos := Vector2(fposmod(i*.75488+gust*.026-u*.06,1.2)-.1,u*1.45-.25)*size
		var extent := Vector2(130,255)*(.6+.7*depth)
		draw_texture_rect_region(Art.AIR,Rect2(pos-extent*.5,extent),Rect2(118,668,420,546),Color(1,1,1,.46+.34*depth))


func _draw_wind(t: float, sand: bool) -> void:
	if sand:
		for i in 6:
			var u := fposmod(t*(.081+i*.012)+i*.257,1.0)
			var p := Vector2(1.6*u-.3,.53+i*.079+.025*sin(t*1.7+i))*size
			var extent := Vector2(.45,.15)*size*(.72+i*.12)
			draw_texture_rect_region(Art.AIR,Rect2(p-extent*.5,extent),Rect2(1,120,625,345),Color(1,1,1,.27*sin(u*PI)))
		return
	for i in 11:
		var phase := t*(1.4+.08*i)+i*2.1
		var x := fposmod(.73451*i+t*.068+.024*sin(phase),1.2)-.1
		var y := fposmod(i*.37+t*.053+.028*cos(phase),1.2)-.1
		draw_set_transform(Vector2(x,y)*size,1.1*sin(phase),Vector2.ONE*(.48+.05*i))
		draw_texture_rect(LEAF,Rect2(-10,-10,20,20),false,Color(1,.91,.71,.74))
	draw_set_transform(Vector2.ZERO,0)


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
		var extent := Vector2(130,144)*strength
		draw_texture_rect_region(Art.AIR,Rect2(lamp-extent*.5,extent),Art.GLOW,Color(1,1,1,.56))
	_glints(t, Rect2(447, 390, 442, 160))
	_glints(t, Rect2(973, 752, 569, 102))


func _glints(t: float, water: Rect2) -> void:
	for i in 12:
		var phase := t * (2.3 + i % 4) + 32.1 * i
		var p := water.position + Vector2(fposmod(i * 0.618, 1), fposmod(i * 0.237, 1)) * water.size
		p += Vector2(10 * sin(phase * 0.54), 2 * cos(phase))
		var a := maxf(0, sin(phase))
		draw_texture_rect_region(Art.AIR,Rect2(p,Vector2(44+16*a,15)),Art.SHINE,Color(1,1,1,.66*a))
