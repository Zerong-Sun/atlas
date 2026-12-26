extends "res://game/fx/ambient_layer.gd"
## Only the two people in each original row have cutouts. Documents, objects,
## outcome illustrations and all other sheets retain their full composition.
const SHEET = preload("res://assets/art/motion/cast.png")
const Art = preload("res://game/ui/field_art.gd")
# Water on the river and coast, soft reflected sand in the caravan portraits.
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
	var src := Rect2((actor % 3) * 512, 512 if actor >= 3 else 0, 512, 512)
	var daylight := .14 + .045*sin(t*1.72+actor)
	var desert := actor in [2,3]
	draw_texture_rect_region(Art.AIR,Rect2(-5,32,520,416),Rect2(1,99,625,392) if desert else Art.SHINE, Color(1,1,1,.42))
	draw_texture_rect_region(SHEET,Rect2(0,0,512,512),src)
	if moving and JEWEL[actor] != Vector2.ZERO:
		var p: Vector2 = JEWEL[actor]
		draw_texture_rect_region(Art.AIR,Rect2(p-Vector2(23,26),Vector2(46,52)),Art.GLOW,Color(1,1,1,daylight))
