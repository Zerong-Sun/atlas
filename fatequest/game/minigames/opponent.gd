extends VBoxContainer

## A small stage next to the board. The rig never advances the game clock.
const Leaf = preload("res://game/minigames/atelier.gd")
const Art = preload("res://game/ui/lesson_art.gd")
const INK = preload("res://game/shaders/portrait_ink.gdshader")
const EDGE = preload("res://game/shaders/portrait_edge.gdshader")
const NACRE = preload("res://game/shaders/portrait_pearl.gdshader")
const ROLES := {
	"venice":"npc-dock-chr", "ormus":"npc-scribe-isl",
	"zayton":"npc-dock-mazu", "tauris":"npc-job-translator-isl"
}
# Only keep the packed models that have been seen. The skeleton, pose and
# animation time always belong to the live instance on this particular desk.
static var _models: Dictionary = {}
var stage := TextureRect.new()
var role: Label
var line: Label
var viewport := SubViewport.new()
var actor: Node3D
var player: AnimationPlayer
var port := ""
var idle_elapsed := 0.0
var _still := false

static func wants_still() -> bool:
	return Motion.reduce_motion or Motion.duration_scale <= 0

func _ready() -> void:
	set_process(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	add_theme_constant_override("separation",10)
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage.custom_minimum_size.y = 246
	Leaf.mask(stage)
	add_child(stage)
	viewport.size = Vector2i(432,492)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.15
	camera.position = Vector3(0,1,4.5)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.texture = viewport.get_texture()
	var edge := ShaderMaterial.new()
	edge.shader = EDGE
	image.material = edge
	stage.add_child(image)
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	role = Panels.label("",20,Palette.accent())
	role.add_theme_font_override("font",Panels.title_font())
	line = Panels.label("",16,Palette.ink())
	for label in [role,line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
		if label == role: add_child(Panels.rule())
	visibility_changed.connect(_activity)

func seat(city: String, background: Texture2D, teaching := false) -> void:
	if (teaching and city not in Art.CAST) or (not teaching and city not in ROLES):
		hide()
		return
	if city != port:
		if actor:
			# A narrow table queues the new caption while the stage is hidden.
			# CityTable._enter already cleared the old one before layout.
			if visible: line.text = ""
			viewport.remove_child(actor)
			actor.queue_free()
		port = city
		if not _models.has(city):
			_models[city] = load("res://assets/minigames/players/"+city+".glb")
		var scene: PackedScene = _models[city]
		actor = scene.instantiate()
		var ink := ShaderMaterial.new()
		ink.shader = INK
		var drawing: Texture2D = Art.portrait(city) if teaching else load("res://assets/art/"+ROLES[city]+".webp")
		ink.set_shader_parameter("pigment",drawing)
		for part in actor.find_children("*","MeshInstance3D",true,false):
			match part.name:
				"Pearls":
					var nacre := ShaderMaterial.new()
					nacre.shader = NACRE
					part.material_override = nacre
				"Brocade":
					var silk := ink.duplicate() as ShaderMaterial
					silk.set_shader_parameter("pigment",load("res://assets/minigames/1942.1078.jpg"))
					part.material_override = silk
				_:
					part.material_override = ink
		viewport.add_child(actor)
		player = actor.find_child("AnimationPlayer",true,false) as AnimationPlayer
		player.animation_finished.connect(_finish)
		player.get_animation("Watch").loop_mode = Animation.LOOP_LINEAR
	stage.texture = null if UiScale.high_contrast else background
	stage.custom_minimum_size.y = 170 if teaching else 246
	for child in get_children():
		if child is Control and child != stage: child.visible = not teaching
	if not teaching: role.text = I18n.t("parlor."+city)
	if visible:
		_activity()
	else:
		show()  # visibility_changed starts the pose once the parent is visible.

func _activity() -> void:
	set_process(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not player: return
	player.stop()
	if not is_visible_in_tree(): return
	# Keep watching the preference while the stage is visible, even during
	# a gesture. A still portrait only requests a single draw.
	set_process(true)
	_still = wants_still()
	player.play("Watch")
	if _still:
		player.seek(0,true)
		player.pause()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_idle()

# A waiting pose changes slowly. Sample its viewport at 30 Hz while leaving
# the animation clock, input, drum beat and tabletop on the normal frame rate.
func _idle() -> void:
	idle_elapsed = 0.0
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(delta: float) -> void:
	if _still != wants_still():
		_activity()
		return
	if _still or player.current_animation != "Watch": return
	idle_elapsed += delta
	if idle_elapsed >= 1.0/30.0:
		idle_elapsed = fmod(idle_elapsed,1.0/30.0)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _finish(_clip: StringName) -> void:
	if not is_visible_in_tree(): return
	if wants_still():
		_activity()
		return
	player.play("Watch",.14)
	_idle()

func react(clip: String, copy: String) -> void:
	line.text = copy
	if not is_visible_in_tree() or not player: return
	if _still != wants_still(): _activity()
	if _still or not player.has_animation(clip): return
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	player.play(clip,.11)
