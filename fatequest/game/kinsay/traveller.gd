extends Node3D
## Mesh origins come from the Blender joints. Keep the resource library shared
## across passers-by, but give each person their own pose.
const CAST := preload("res://assets/kinsay/kinsay.glb")
static var pieces := {}
static var paint := ShaderMaterial.new()
static var fabric := ShaderMaterial.new()
static var contact := ShaderMaterial.new()
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var upper := Node3D.new()
var head: Node3D
var phase := 0.0
var clock := 0.0
var stride := 0.0
var scarf: Node3D
var lute := false
var gesture := 0.0

static func kit(piece: String) -> Dictionary:
	if pieces.is_empty():
		paint.shader = preload("res://game/kinsay/pigment.gdshader")
		fabric.shader = paint.shader
		fabric.set_shader_parameter("weave",preload("res://assets/kinsay/scans/rough_linen_diff_1k.jpg"))
		fabric.set_shader_parameter("threads",preload("res://assets/kinsay/scans/rough_linen_nor_gl_1k.jpg"))
		fabric.set_shader_parameter("fabric",true)
		contact.shader = preload("res://game/kinsay/contact.gdshader")
		var library := CAST.instantiate()
		for model in library.get_children():
			for child: MeshInstance3D in model.get_children():
				pieces[String(child.name)] = {"mesh":child.mesh,"pivot":child.transform}
		library.free()
	return pieces[piece]

func _attach(parent: Node3D, piece: String) -> MeshInstance3D:
	var cut := kit(piece)
	var node := MeshInstance3D.new()
	node.mesh = cut.mesh
	node.transform = cut.pivot
	node.material_override = paint if piece.ends_with("_Head") else fabric
	node.layers = 2
	node.lod_bias = 3.0 if piece.ends_with("_Head") else 1.
	parent.add_child(node)
	return node

func dress(kind: String) -> void:
	add_child(upper)
	lute = kind == "lan"
	_attach(upper,kind+"_Body")
	head = _attach(upper,kind+"_Head")
	for side: String in ["L","R"]:
		arms.append(_attach(upper,kind+"_Arm"+side))
		legs.append(_attach(self,kind+"_Leg"+side))
	if kind == "player":
		scarf = _attach(upper,"player_Scarf")
	var shade := MeshInstance3D.new()
	shade.mesh = PlaneMesh.new()
	shade.scale = Vector3(.85,1,.69)
	shade.layers = 2
	shade.position.y = .019
	shade.name = "Contact"
	shade.material_override = contact
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	phase = float(kind.hash()%1000)*.002
	clock = phase

func animate(delta: float, speed: float, speaking: bool) -> void:
	clock += delta
	stride = move_toward(stride,clampf(speed*.27,0,1),delta*6)
	phase += speed*delta*2.8
	gesture = move_toward(gesture,float(speaking),delta*3.3)
	var swing := sin(phase)*stride
	upper.position.y = sin(clock*2.3)*.009+absf(swing)*.042
	upper.rotation.y = swing*.11
	upper.rotation.x = stride*.088
	head.rotation.x = sin(clock*1.7)*.033+sin(clock*5)*.069*gesture
	for i in 2:
		var s := 1 if i == 0 else -1
		legs[i].rotation.x = .63*s*swing
		legs[i].position.y = .701-.084*absf(swing)+maxf(0,cos(phase)*s)*stride*.099
		arms[i].rotation.z = -.102*s
		arms[i].rotation.x = -.54*s*swing-.128+.042*sin(clock*2+i)
	if lute:
		arms[0].rotation = Vector3(-.84,.54,.16+sin(clock*5)*.047)
		arms[1].rotation = Vector3(-1.58,.19,.12)
	else:
		arms[0].rotation.x -= (.54+sin(clock*4)*.102)*gesture
	if scarf:
		scarf.rotation.x = stride*.48+.16*sin(clock*3.3)
