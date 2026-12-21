extends Control

## Images and crop notes in docs/UI_REVISION_2026-12-21.md. The binding
## belongs to the current game, so a second window can display another city.
const PLATE := preload("res://assets/folio/frontispiece.png")
const BIRD := preload("res://assets/folio/grouse.png")
const FLIGHT := preload("res://assets/folio/swift.png")
const BOUGH := preload("res://assets/folio/bough.png")
const LOTUS := preload("res://assets/folio/lotus.png")
const BLOSSOM := preload("res://assets/folio/blossom.png")
const REGIONS := {
	"east_asia": [preload("res://assets/folio/songbird.png"), Color("844132"), 5],
	"steppe": [preload("res://assets/folio/lions.png"), Color("71532c"), 4],
	"islamic": [FLIGHT, Color("40536f"), 8],
	"indian_ocean": [preload("res://assets/folio/wheel.png"), Color("913f32"), 12],
	"latin": [preload("res://assets/folio/vine.png"), Color("3d526d"), 3],
	"orthodox": [preload("res://assets/folio/enamel.png"), Color("674050"), 6],
}

const MARGINS := {
	"east_asia": preload("res://assets/folio/plum.png"),
	"islamic": LOTUS,
	"indian_ocean": preload("res://assets/folio/geese.png"),
}


static func pigment(id: String) -> Color:
	if UiScale.high_contrast:
		return Palette.HC_INK
	return REGIONS.get(id, REGIONS.islamic)[1]


static func margin(canvas: Control, rect: Rect2, id: String) -> void:
	if not REGIONS.has(id) or rect.size.x < 240 or rect.size.y < 140:
		return
	var image: Texture2D = MARGINS.get(id, REGIONS[id][0])
	var w := minf(rect.size.x * 0.47, rect.size.y * 0.51)
	var box := Rect2(rect.end - Vector2(w + 30, w + 16), Vector2(w, w))
	place(canvas, image, box, 0.18 if id in ["east_asia", "steppe"] else 0.105)
	var ink := pigment(id)
	var start := rect.position + Vector2(7, 22)
	var end := Vector2(start.x, rect.end.y - 22)
	canvas.draw_line(start, end, Color(ink, 0.65), 1.5, true)
	for side in [start, end]:
		canvas.draw_circle(side, 2.0, Palette.GOLD, true, -1, true)
	for y in range(int(start.y + 22), int(end.y - 15), 52):
		var p := Vector2(start.x, y)
		canvas.draw_circle(p, 6, Palette.PANEL)
		flower(canvas, p, id, 0.58)


static func set_place(root: Node, city: Dictionary, force := false) -> void:
	var id := str(city.get("culture", ""))
	if not force and root.get_meta("folio_region", "") == id:
		return
	root.set_meta("folio_region", id)
	for item in root.get_tree().get_nodes_in_group(&"illuminations"):
		if root.is_ancestor_of(item):
			item.queue_redraw()


static func region(node: Node) -> String:
	while node:
		if node.has_meta("folio_region"):
			return node.get_meta("folio_region")
		node = node.get_parent()
	return ""


static func emblem(width: float, secondary := false) -> Control:
	var result := new()
	result.name = "RegionalEmblem"
	result.set_meta("secondary", secondary)
	result.mouse_filter = MOUSE_FILTER_IGNORE
	result.custom_minimum_size.x = width
	return result


func _ready() -> void:
	add_to_group(&"illuminations")
	resized.connect(queue_redraw)


func _draw() -> void:
	var id := region(self)
	if UiScale.high_contrast or not REGIONS.has(id):
		return
	var box := Rect2(Vector2.ZERO, size)
	if get_meta("secondary", false) and MARGINS.has(id):
		place(self, MARGINS[id], box)
		return
	if id == "east_asia":
		place(self, BLOSSOM, Rect2(size * Vector2(0.37, 0.1), size * 0.84))
		box.size.x *= 0.65
	if id == "islamic":
		place(self, BOUGH, Rect2(Vector2.ZERO, size * 0.85), 0.90)
		box.position.x += size.x * 0.20
		box.position.y += size.y * 0.10
		box.size *= 0.90
	place(self, REGIONS[id][0], box)


static func place(canvas: Control, tex: Texture2D, box: Rect2, opacity := 1.0) -> void:
	var fit := box.size / tex.get_size()
	var extent := tex.get_size() * minf(fit.x, fit.y)
	canvas.draw_texture_rect(tex, Rect2((box.get_center() - extent * 0.5).round(), extent.round()),
		false, Color(Color.WHITE, opacity))


static func flower(canvas: Control, center: Vector2, id: String, scale_factor := 1.0) -> void:
	var motif: Array = REGIONS.get(id, REGIONS.islamic)
	var petals: int = motif[2]
	for i in petals:
		var axis := Vector2.UP.rotated(i * TAU / petals) * scale_factor
		var across := axis.orthogonal() * minf(3.2, 18.0 / petals)
		var end := 9 if i % 2 == 0 or petals % 2 == 1 else 7
		canvas.draw_colored_polygon(PackedVector2Array([center, center + axis * 5 + across,
			center + axis * end, center + axis * 5 - across]), motif[1])
	canvas.draw_circle(center, 3.0 * scale_factor, Palette.GOLD)
	canvas.draw_circle(center, 1.8 * scale_factor, Palette.VERMILION)


static func spread(canvas: Control, gutter: float) -> void:
	if gutter < 1:
		return
	var h := canvas.size.y
	var sheet := Rect2(22, 23, gutter - 44, h - 46)
	var fit := sheet.size / PLATE.get_size()
	var extent := PLATE.get_size() * minf(fit.x, fit.y)
	var image := Rect2((sheet.get_center() - extent * 0.5).round(), extent.round())
	canvas.draw_rect(image.grow(5), Palette.LAPIS_DARK)
	canvas.draw_rect(image.grow(3), Palette.GOLD, false, 2)
	canvas.draw_texture_rect(PLATE, image, false)
	for x in range(-34, 35):
		var t := absf(x / 34.0)
		canvas.draw_line(Vector2(gutter + x, 1), Vector2(gutter + x, h - 1),
			Color("422619", 0.31 * pow(1.0 - t, 3.0)), 1)
	canvas.draw_line(Vector2(gutter, 1), Vector2(gutter, h - 1), Color("513e2b", 0.56), 1)
