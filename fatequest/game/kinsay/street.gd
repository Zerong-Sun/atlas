extends Node3D

const District = preload("res://game/kinsay/district.gd")
const Figure = preload("res://game/kinsay/traveller.gd")
const Model = preload("res://game/kinsay/model.gd")
const Stories = preload("res://core/city/kinsay_stories.gd")
const LOCATIONS := {
	"potter": Vector3(4.53,0,6.7), "ming": Vector3(-.48,0,7.05),
	"qiao": Vector3(7.3,0,-9.22), "lan": Vector3(-23.7,0,-7.39),
	"reader": Vector3(-10.86,0,-12.05), "fang": Vector3(-11.4,0,9.7),
	"letter": Vector3(16.87,0,6.37), "rope": Vector3(13.82,0,5.15),
	"mat": Vector3(11.6,0,-19.82), "bell": Vector3(-23,0,11),
	"tea": Vector3(14,0,-9.14),
}
const FACING := {
	"potter":.5,"ming":1.21,"qiao":0.,"lan":1.86,
	"reader":.38,"fang":PI,"letter":-2.2,
}
const SPAWN := Vector3(6.75,.06,10.32)
var district: District
var camera: Camera3D
var lens := MeshInstance3D.new()
var focus := ShaderMaterial.new()
var body: CharacterBody3D
var player: Figure
var people := {}
var passers: Array[Figure] = []
var yaw := .72
var pitch := .22
var distance := 5.33
var talking := ""
var can_move := true
var nearest := ""
var elapsed := 0.0
var pace := 0.0
var target_y := 1.39
var arm := 5.33

func _ready() -> void:
	district = District.new()
	add_child(district)
	camera = Camera3D.new()
	camera.fov = 58
	camera.near = .055
	camera.far = 165
	add_child(camera)
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	lens.mesh = quad
	lens.layers = 2
	lens.position.z = -1.
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	focus.shader = preload("res://game/kinsay/portrait.gdshader")
	focus.render_priority = 90
	lens.material_override = focus
	camera.add_child(lens)
	lens.hide()
	body = CharacterBody3D.new()
	body.floor_snap_length = .44
	body.floor_constant_speed = true
	body.floor_max_angle = .85
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .291
	capsule.height = 1.82
	shape.shape = capsule
	shape.position.y = .91
	body.add_child(shape)
	body.position = SPAWN
	add_child(body)
	player = Figure.new()
	body.add_child(player)
	player.dress("player")
	player.rotation.y = PI+yaw
	var m := Model.new(self)
	for id: String in FACING:
		var fig := Figure.new()
		fig.position = LOCATIONS[id]
		fig.rotation.y = FACING[id]
		fig.dress(id)
		if id == "letter":
			fig.scale = Vector3.ONE*.83
		people[id] = fig
		add_child(fig)
		m.solid(fig.position+Vector3.UP*.8,Vector3(.52,1.6,.52),0,false)
	# The three physical clues are placed on the same map as their dialogue.
	m.place(LOCATIONS.rope)
	m.post(Vector3.UP*.47,.114,.94,District.BEAM)
	for j in 6:
		m.post(Vector3.UP*(.19+j*.084),.195,.072,District.RED if j in [2,3] else District.GOLD)
	m.beam(Vector3(0,.51,0),Vector3(1.17,-.51,-2.65),.11,District.OAK,.11,"post")
	m.place(LOCATIONS.bell)
	for s in 3:
		var p := Vector3((s-1)*.32,2.48-.135*(s%2),0)
		m.post(p+Vector3.UP*.39,.016,.74,District.GOLD)
		m.post(p,.127,.29,District.GOLD,"robe")
		m.box(p-Vector3.UP*.33,Vector3(.094,.35,.03),District.RED)
	m.finish()
	for i in 5:
		var walker := Figure.new()
		walker.dress(["ochre","indigo","sage"][i%3])
		walker.scale = Vector3.ONE*(.89+.026*i)
		passers.append(walker)
		add_child(walker)
	_aim(1.0)

func snapshot() -> Dictionary:
	var p := body.position
	# Canonical JSON hashes must survive parsing. Store millimetres and
	# milliradians as integers so float round-off cannot change the digest.
	return {"mm":[roundi(p.x*1000),roundi(p.y*1000),roundi(p.z*1000)],
		"yaw_mrad":roundi(wrapf(yaw,-PI,PI)*1000),"pitch_mrad":roundi(pitch*1000),
		"arm_mm":roundi(distance*1000)}

func restore_save(data: Dictionary) -> void:
	if not data.get("mm") is Array or data.mm.size() != 3:
		restore({})
		return
	var mm: Array = data.mm
	restore({"x":mm[0]*.001,"y":mm[1]*.001,"z":mm[2]*.001,
		"yaw":data.get("yaw_mrad",720)*.001,"pitch":data.get("pitch_mrad",220)*.001,
		"distance":data.get("arm_mm",5330)*.001})

func restore(data: Dictionary) -> void:
	var p := Vector3(data.get("x",SPAWN.x),data.get("y",SPAWN.y),data.get("z",SPAWN.z))
	if p.is_finite() and absf(p.z) < 24 and p.x > -26 and p.x < 28 and p.y >= -.1 and p.y < 2:
		body.position = p + Vector3.UP*.015
	body.velocity = Vector3.ZERO
	yaw = float(data.get("yaw",.72))
	pitch = clampf(data.get("pitch",.22),-.08,1.15)
	distance = clampf(data.get("distance",5.33),2.6,8.5)
	player.rotation.y = PI+yaw
	_aim(1)

func update_story(state: WorldState) -> void:
	district.rail_marker.visible = Stories.stage(state,"bridge") == 3
	district.drying.visible = Stories.stage(state,"pepper") < 2
	district.evening = state.flags.has("kinsay.lit")

func _axis(pos: Key, neg: Key) -> float:
	return float(Input.is_physical_key_pressed(pos))-float(Input.is_physical_key_pressed(neg))

func _physics_process(delta: float) -> void:
	var move := Vector3.ZERO
	if can_move and talking.is_empty():
		var turn := clampf(_axis(KEY_Q,KEY_E) + _axis(KEY_LEFT,KEY_RIGHT),-1.,1.)
		yaw += turn*delta*2
		pitch = clampf(pitch+_axis(KEY_DOWN,KEY_UP)*delta,-.08,1.15)
		move = Vector3(_axis(KEY_D,KEY_A),0,_axis(KEY_S,KEY_W)).normalized().rotated(Vector3.UP,yaw)
		move *= 6.35 if Input.is_key_pressed(KEY_SHIFT) else 3.46
	var velocity := body.velocity.move_toward(move,delta*26)
	if not can_move or not talking.is_empty():
		velocity = Vector3.ZERO
	velocity.y = -.75 if body.is_on_floor() else body.velocity.y-delta*18
	body.velocity = velocity
	body.move_and_slide()
	pace = Vector2(body.velocity.x,body.velocity.z).length()
	if body.position.y < -1.2:
		restore({})
	if not move.is_zero_approx():
		player.rotation.y = lerp_angle(player.rotation.y,atan2(move.x,move.z),minf(1,delta*12))
	elif not talking.is_empty():
		var offset: Vector3 = LOCATIONS[talking]-body.position
		player.rotation.y = lerp_angle(player.rotation.y,atan2(offset.x,offset.z),minf(1,delta*10))
	var reach := 2.86
	nearest = ""
	for id: String in LOCATIONS:
		var dist := body.position.distance_to(LOCATIONS[id])
		if dist < reach:
			reach = dist
			nearest = id

func _aim(delta: float) -> void:
	target_y = lerpf(target_y,body.position.y+1.39,minf(1,delta*14))
	var target := Vector3(body.position.x,target_y,body.position.z)
	var viewing := not talking.is_empty()
	var portrait := viewing and people.has(talking)
	if viewing:
		target = target.lerp(LOCATIONS[talking]+Vector3.UP*1.08,.57)
		if portrait:
			target = LOCATIONS[talking]+Vector3.UP*(1.357 if talking!="letter" else 1.12)
	var dir := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var zoom := distance
	if viewing:
		var relative: Vector3 = body.position - LOCATIONS[talking]
		var angle := atan2(relative.x,relative.z)
		# Pick the clearer shoulder for an unobstructed view of the speaker.
		var best := -INF
		for side: int in [-1,1]:
			var axis := angle+side*(.33 if portrait else 1.05)
			var candidate := Vector3(sin(axis),.127 if portrait else .23,cos(axis)).normalized()
			var sight := PhysicsRayQueryParameters3D.create(target,target+candidate*3.84,2)
			var result := get_world_3d().direct_space_state.intersect_ray(sight)
			var space := 3.84 if result.is_empty() else target.distance_to(result.position)
			if space > best:
				best = space
				dir = candidate
		zoom = 1.45 if portrait else clampf(relative.length()*1.2+1,2.73,3.82)
	var query := PhysicsRayQueryParameters3D.create(target,target+dir*(zoom+.27),2)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		zoom = clampf(target.distance_to(hit.position)-.29,.43,zoom)
	arm = minf(zoom,lerpf(arm,zoom,minf(1,delta*8)))
	player.visible = arm > 1.08 and not portrait
	lens.visible = portrait
	if portrait:
		focus.set_shader_parameter("focus",arm)
	camera.look_at_from_position(target+dir*arm,target)
	district.reflect_view(camera)

func _process(delta: float) -> void:
	elapsed += delta
	player.animate(delta,pace,false)
	for id: String in people:
		var fig: Figure = people[id]
		var offset := body.position - fig.position
		var facing: float = atan2(offset.x,offset.z) if offset.length()<3.45 else FACING[id]
		fig.rotation.y = lerp_angle(fig.rotation.y,facing,minf(1,delta*4))
		fig.animate(delta,0,talking == id)
	for i in passers.size():
		var fig := passers[i]
		var t := elapsed*(.105+i*.006)+i*2.75
		var span: float = [4.,3.5,5.,7.,7.][i]
		fig.position = Vector3([-1.,-1.,-11.,1.,8.][i]+sin(t)*span,0,[13.55,10.23,-8.2,-22.45,-7.35][i])
		# Give the player room and keep pedestrians out of the dialogue shot.
		var separation := fig.position.distance_to(body.position)
		if separation < 1.12:
			fig.position.z += (1.12-separation)*(1 if fig.position.z>=body.position.z else -1)
		fig.visible = talking.is_empty() or separation > 5.5
		fig.rotation.y = lerp_angle(fig.rotation.y,PI*.5*signf(cos(t)),minf(1,delta*6))
		fig.animate(delta,maxf(.22,absf(cos(t))*1.47),false)
	_aim(delta)
