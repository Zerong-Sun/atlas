extends RefCounted

## Shared drawing materials, in the local coordinates of each physical board.
const Art = preload("res://game/ui/illumination.gd")
const GROUND := preload("res://assets/folio/leaf.png")
const MASK := preload("res://game/shaders/miniature.gdshader")
const SHADOW := preload("res://assets/minigames/atelier/shadow.svg")
const SLIP := preload("res://assets/minigames/atelier/slip.svg")
const LABEL := preload("res://assets/minigames/atelier/wash.svg")
const ROSE := preload("res://assets/minigames/atelier/rosette.svg")
const ARROW := preload("res://assets/minigames/atelier/arrow.svg")
const BONE := preload("res://assets/minigames/atelier/bone.svg")
const PEARL := preload("res://assets/minigames/atelier/pearl.svg")
enum Layer { SCENE, SURFACE, PORTRAIT }

static func mask(image: TextureRect, layer := Layer.SCENE) -> void:
	var brush := ShaderMaterial.new()
	brush.shader = MASK
	brush.set_shader_parameter("ground", GROUND)
	brush.set_shader_parameter("layer", layer)
	image.material = brush
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.resized.connect(_resize_mask.bind(image))
	_resize_mask(image)

static func _resize_mask(image: TextureRect) -> void:
	# In KEEP_ASPECT_CENTERED mode portrait vertices exclude the side margins.
	var extent := image.size
	if image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and image.texture:
		var dim := image.texture.get_size()
		extent = dim * minf(extent.x/dim.x, extent.y/dim.y)
	image.material.set_shader_parameter("bounds", extent)
	image.material.set_shader_parameter("offset", (image.size-extent)*.5)

## Paint the room around the playable manuscript. The existing scrim
## still catches outside clicks, and the board stays legible on paper.
static func room(layer: Control, scene: Texture2D) -> void:
	var view := layer.get_node_or_null("RoomPainting") as TextureRect
	if not view:
		view = TextureRect.new()
		view.name = "RoomPainting"
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		view.set_meta("decorative_panel_art",true)
		layer.add_child(view)
		layer.move_child(view,0)
	view.texture = scene
	view.visible = not UiScale.high_contrast and scene != null


static func surface(canvas: Control, scene: Texture2D) -> TextureRect:
	var paper := TextureRect.new()
	paper.name = "PaintedGround"
	paper.texture = scene
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.show_behind_parent = true
	paper.visible = not UiScale.high_contrast
	paper.set_meta("decorative_panel_art", true)
	mask(paper, Layer.SURFACE)
	canvas.add_child(paper)
	return paper

static func relief(canvas: Control, texture: Texture2D, box: Rect2, lift := 0.0, tint := Color.WHITE) -> void:
	var face := box
	face.position.y -= lift
	if not UiScale.high_contrast:
		var drop := box.grow(1.0+lift*.15)
		drop.position += Vector2(1.0+lift*.13,3.0+lift*.16)
		canvas.draw_texture_rect(texture, drop, false, Color(.22,.11,.04,.29*tint.a))
	canvas.draw_texture_rect(texture,face,false,tint)

static func shade(canvas: Control, point: Vector2, extent: Vector2, alpha := .6) -> void:
	if UiScale.high_contrast: return
	canvas.draw_texture_rect(SHADOW,Rect2(point-extent*.5,extent),false,Color(1,1,1,alpha))

static func binding(canvas: Control, extent: Vector2, culture: String) -> void:
	if UiScale.high_contrast: return
	var inset := Rect2(Vector2(8,8),extent-Vector2(16,16))
	var accent := Art.pigment(culture)
	canvas.draw_rect(inset,Color(Palette.EDGE,.64),false,1)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner := extent*.5 + Vector2(x,y)*inset.size*.5
			canvas.draw_line(corner,corner-Vector2(x*27,0),accent,2)
			canvas.draw_line(corner,corner-Vector2(0,y*27),accent,2)
			Art.flower(canvas,corner-Vector2(x*4,y*4),culture,.78)

static func dress(button: Button) -> Button:
	button.set_meta("manuscript", true)
	if UiScale.high_contrast: return button
	var primary := bool(button.get_meta("primary_action",false))
	var colors := {
		"normal": Color("4b6386") if primary else Color("ffffffcc"),
		"hover": Color("536e98") if primary else Color.WHITE,
		"pressed": Color("3e4961") if primary else Color("e1c7a4"),
		"disabled": Color("f5e9da64"),
	}
	for state in colors:
		var paper := StyleBoxTexture.new()
		paper.texture = LABEL if primary else SLIP
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
			paper.set_texture_margin(side, 12 if side in [SIDE_LEFT,SIDE_RIGHT] else 8)
			paper.set_content_margin(side, 10 if side in [SIDE_LEFT,SIDE_RIGHT] else 5)
		paper.modulate_color = colors[state]
		button.add_theme_stylebox_override(state,paper)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("ffedbb") if primary else Palette.RED
	focus.border_width_bottom = 2
	focus.set_expand_margin_all(-3)
	button.add_theme_stylebox_override("focus",focus)
	return button

## Paint a feathered pointer in place of the font glyph. The native button
## still owns focus, its accessible name, disabled state and key activation.
class CompassArrow extends Control:
	var bearing: float
	var sprint: bool

	func _draw() -> void:
		var button := get_parent() as Button
		var tint := Color.WHITE if not button.disabled else Color(1,1,1,.36)
		var width := minf(size.y-9,35.0)
		for i in (2 if sprint else 1):
			var center := size*.5
			if sprint:
				center += Vector2.DOWN.rotated(bearing)*(i-.5)*10
			draw_set_transform(center,bearing)
			draw_texture_rect(ARROW,Rect2(-width*.5,-5,width,10),false,tint)

static func direction(button: Button, glyph: String) -> void:
	if UiScale.high_contrast: return
	var bearings := {"↑":-PI/2,"←":PI,"↓":PI/2,"→":0,"↗":-PI/4,"↘":PI/4}
	var mark := CompassArrow.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.bearing = bearings[glyph[0]]
	mark.sprint = glyph.length()>1
	button.accessibility_name = glyph
	button.text = ""
	button.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
