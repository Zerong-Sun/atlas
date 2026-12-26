extends VBoxContainer

## A small stage next to the board. The rig never advances the game clock.
const Leaf = preload("res://game/minigames/atelier.gd")
const ROLES := ["venice","ormus","zayton","tauris"]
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
	camera.size = 2.23
	camera.position = Vector3(.84,1.75,4.5)
	camera.look_at(Vector3(0,.99,0))
	var light := DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-35,-35,0)
	light.light_color = Color("fff0d8")
	light.light_energy = 1.04
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe7d2")
	env.ambient_light_energy = .52
	camera.environment = env
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.texture = viewport.get_texture()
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
	if not teaching and city not in ROLES:
		hide()
		return
	if city != port:
		if actor:
			viewport.remove_child(actor)
			actor.queue_free()
		port = city
		if not _models.has(city):
			_models[city] = load("res://assets/minigames/players/"+city+".glb")
		var scene: PackedScene = _models[city]
		actor = scene.instantiate()
		viewport.add_child(actor)
		player = actor.find_child("AnimationPlayer",true,false) as AnimationPlayer
		player.animation_finished.connect(_finish)
	stage.texture = null if UiScale.high_contrast else background
	stage.custom_minimum_size.y = 170 if teaching else 246
	for child in get_children():
		if child is Control and child != stage: child.visible = not teaching
	if not teaching: role.text = I18n.t("parlor."+city)
	show()
	_activity()

func _activity() -> void:
	set_process(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not player: return
	player.stop()
	if not is_visible_in_tree(): return
	player.play("Watch")
	if Motion.reduce_motion or Motion.duration_scale <= 0:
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
	set_process(true)

func _process(delta: float) -> void:
	idle_elapsed += delta
	if idle_elapsed >= 1.0/30.0:
		idle_elapsed = fmod(idle_elapsed,1.0/30.0)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _finish(_clip: StringName) -> void:
	if not is_visible_in_tree(): return
	player.play("Watch",.14)
	_idle()

func react(clip: String, copy: String) -> void:
	line.text = copy
	if is_visible_in_tree() and player and not Motion.reduce_motion and Motion.duration_scale>0:
		set_process(false)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		player.play(clip,.11)
