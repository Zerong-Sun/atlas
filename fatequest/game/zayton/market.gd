extends Control

## A visit is optional. Changing seats or leaving never resolves a story choice.
signal paid
const ASSETS := "res://assets/zayton/"
const PLACES := {
	"bazaar": ["南市", "South market", "胡饼刚出炉。沿着挑灯的曲廊往北走，能听到两处乐声。", "Fresh cakes by the quay. Two melodies carry down the lantern arcade."],
	"hall": ["乐坊 · 回袖", "Music hall · Turning sleeves", "长袖拂过台沿，弦声一收，舞人便转过身来。", "At the turn of the melody the dancer draws her sleeves across the stage."],
	"song": ["街头 · 候潮", "Street song · Waiting for the tide", "一声欸乃，一声答。唱曲人借船工的号子，哼起一支小调。", "A call from the boats, an answering voice. The singer hums the boatmen’s refrain."],
	"cakes": ["胡饼摊", "Sesame cakes", "“趁热掰开，芝麻才香。怕烫就先吃个橘子。”", "“Break the cake while it’s hot. Have a tangerine while it cools.”"],
	"silk": ["绸铺", "Silk shop", "掌柜把花绸往日头下一送。转个方向，暗纹便浮了出来。", "The shopkeeper turns the bolt in the light, bringing the woven pattern into view."],
}
var state: WorldState
var executor: EffectExecutor
var place := ""
var _bg: TextureRect
var _heading: Label
var _caption: Label
var _actions: HBoxContainer
var _nav: HFlowContainer
var _music: AudioStreamPlayer
var _stage: Control
var _actor: Node3D
var _shader: ShaderMaterial
var _paused := false
var _elapsed := 0.0
var _shadow: Polygon2D
var _director: Node
var _zh := true
var _serving := false

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Panels.soften(_bg)
	add_child(_bg)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(_repeat)
	add_child(_music)
	_director = get_node_or_null("/root/AudioDirector")
	var head := PanelContainer.new()
	head.set_anchors_preset(PRESET_TOP_WIDE)
	Panels.apply_card(head, "notice")
	add_child(head)
	_nav = HFlowContainer.new()
	head.add_child(_nav)
	var foot := PanelContainer.new()
	foot.set_anchors_preset(PRESET_BOTTOM_WIDE)
	foot.grow_vertical = GROW_DIRECTION_BEGIN
	Panels.apply_card(foot, "notice")
	add_child(foot)
	var col := VBoxContainer.new()
	foot.add_child(col)
	var row := HFlowContainer.new()
	col.add_child(row)
	_heading = Panels.label("", UiScale.title(), Palette.ink())
	row.add_child(_heading)
	_actions = HBoxContainer.new()
	row.add_child(_actions)
	_caption = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_caption)
	resized.connect(_position_stage)

func _make_stage() -> void:
	_shadow = Polygon2D.new()
	_shadow.color = Color(.048,.021,.012,.46)
	var points := PackedVector2Array()
	for i in 48:
		points.append(Vector2(cos(i*TAU/48.0), sin(i*TAU/48.0)))
	_shadow.polygon = points
	add_child(_shadow)
	move_child(_shadow,1)
	if OS.get_environment("FQ_3D") != "1":
		var pose := TextureRect.new()
		pose.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pose.mouse_filter = MOUSE_FILTER_IGNORE
		_stage = pose
		add_child(_stage)
		move_child(_stage,2)
		return
	_stage = SubViewportContainer.new()
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.stretch = true
	add_child(_stage)
	move_child(_stage,2)
	var view := SubViewport.new()
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	_stage.add_child(view)
	_actor = (load(ASSETS+"performer.glb") as PackedScene).instantiate()
	view.add_child(_actor)
	var mesh := _actor.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var source := mesh.get_active_material(0) as StandardMaterial3D
	_shader = ShaderMaterial.new()
	_shader.shader = preload("res://game/zayton/performance.gdshader")
	_shader.set_shader_parameter("pigment",source.albedo_texture)
	mesh.material_override = _shader
	mesh.extra_cull_margin = 1.0
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.42
	cam.position.z = 4
	view.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34,-36,0)
	key.light_color = Color("ffe0b6")
	key.light_energy = 1.42
	view.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28,141,0)
	rim.light_energy = 1.8
	rim.light_color = Color("ffc38a")
	view.add_child(rim)
	var world := Environment.new()
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color("ffe7d6")
	world.ambient_light_energy = .39
	cam.environment = world
	_position_stage()

func _position_stage() -> void:
	if not is_instance_valid(_stage):
		return
	var side := minf(size.x, size.y * .82)
	var feet := Vector2(size.x * (.416 if place == "song" else .5),size.y * .797)
	_stage.size = Vector2.ONE*side
	_stage.position = feet - Vector2(.5,.888)*side
	_shadow.position = feet
	_shadow.scale = Vector2(.15,.019)*side

func _clear(row: Container) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()

func visit(id: String, world: WorldState, effects: EffectExecutor) -> void:
	if not PLACES.has(id) or world.city != "zayton":
		return
	state = world
	executor = effects
	_zh = I18n.lang() == "zh"
	_clear(_nav)
	for key: String in PLACES:
		var tab := Panels.styled_button(PLACES[key][0 if _zh else 1],_switch.bind(key))
		tab.name = key
		_nav.add_child(tab)
	_nav.add_child(Panels.primary_button("返回刺桐港" if _zh else "Return to port",close))
	show()
	_switch(id)

func _switch(id: String) -> void:
	place = id
	_elapsed = 0
	_paused = false
	_music.stop()
	_clear(_actions)
	_bg.texture = load(ASSETS+id+".png")
	_heading.text = PLACES[id][0 if _zh else 1] + "   "
	_caption.text = PLACES[id][2 if _zh else 3]
	for tab: Button in _nav.get_children():
		tab.disabled = tab.name == id
	var performing := id in ["hall","song"]
	if performing and not is_instance_valid(_stage):
		_make_stage()
	if is_instance_valid(_stage):
		_stage.visible = performing
		_shadow.visible = performing
		_position_stage()
	if is_instance_valid(_director):
		_director.set_port_performance(performing)
	if performing:
		if _stage is TextureRect:
			_stage.texture = load(ASSETS+"pose_"+id+".png")
		else:
			_shader.set_shader_parameter("singing",id == "song")
		_music.stream = load(ASSETS+("ballad.wav" if id == "song" else "sleeves.wav"))
		_music.play()
		_actions.add_child(Panels.styled_button("暂停" if _zh else "Pause",_pause))
		_actions.add_child(Panels.styled_button("再听一遍" if _zh else "Replay",_repeat))
	elif id == "cakes":
		_actions.add_child(Panels.styled_button("胡饼 · 1 银" if _zh else "Cake · 1 silver",_buy.bind(100)))
		_actions.add_child(Panels.styled_button("橘子 · 0.5 银" if _zh else "Tangerine · 0.5 silver",_buy.bind(50)))
	elif id == "silk":
		_actions.add_child(Panels.styled_button("看织纹" if _zh else "Examine weave",_inspect_silk))
	if _actions.get_child_count():
		_actions.get_child(0).grab_focus()
	else:
		_nav.get_child(1).grab_focus()
	Motion.crossfade_in(_bg)

func _inspect_silk() -> void:
	_bg.texture = load(ASSETS+"weave.png")
	_caption.text = "两层经纬交错，四瓣小花在斜光下连成一片。" if _zh else "Four-petal motifs catch the light between crossing threads."
	_actions.get_child(0).disabled = true

func _buy(price: int) -> void:
	if _serving or place != "cakes" or not visible:
		return
	if state.coins < price:
		_caption.text = "银钱不够，摊主把纸包放回了笼屉。" if _zh else "Not enough silver. The vendor puts the parcel back."
		return
	_serving = true
	var result := executor.execute(state,[{"op":"coins","value":-price,"reason":"zayton-snack"}])
	if result.rejected.is_empty():
		var line := "薄脆的饼皮一裂，芝麻便落在纸上。" if price == 100 else "橘皮一剥，指尖都是清香。"
		if not _zh:
			line = "Sesame seeds scatter onto the paper." if price == 100 else "Your fingers smell of fresh citrus."
		_caption.text = line + ("  余银 " if _zh else "  Silver left: ") + Panels.money(state.coins)
		paid.emit()
	_serving = false

func _pause() -> void:
	_paused = not _paused
	_music.stream_paused = _paused
	_actions.get_child(0).text = ("继续" if _zh else "Resume") if _paused else ("暂停" if _zh else "Pause")

func _repeat() -> void:
	if not visible or place not in ["hall","song"]:
		return
	if _paused:
		_pause()
	_elapsed = 0
	_music.play()

func _process(delta: float) -> void:
	if not _actor or not visible or _paused or place not in ["hall","song"]:
		return
	_elapsed += delta
	var t := _elapsed
	_shader.set_shader_parameter("beat",t)
	var dance := place == "hall"
	_actor.rotation.y = .21*sin(t*1.047) + (TAU*smoothstep(8.,11.,t)+TAU*smoothstep(19.,22.,t) if dance else -.25)
	_actor.position.x = (.185 if dance else .025)*sin(t*.524)
	_shadow.position.x = _stage.position.x + _stage.size.x * (.5+_actor.position.x/2.42)

func close() -> void:
	_music.stop()
	_music.stream = null
	if is_instance_valid(_director):
		_director.set_port_performance(false)
	hide()
