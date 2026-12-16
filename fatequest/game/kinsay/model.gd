extends RefCounted
## A palette of instanced wooden, masonry and turned shapes. Each batch is local
## to a moving part or a static district, never one scene node per roof tile.

var root: Node3D
var frame := Transform3D.IDENTITY
var batches := {}
var _surfaces := SurfaceTool.new()
var _has_faces := false
static var _mat := ShaderMaterial.new()
static var finishes := {}
static var ridges := ShaderMaterial.new()
static var halo := ShaderMaterial.new()
var _light := StandardMaterial3D.new()
const UP := Vector3.UP
const Figure = preload("res://game/kinsay/traveller.gd")

func _init(parent: Node3D) -> void:
	root = parent
	if _mat.shader == null:
		_mat.shader = preload("res://game/kinsay/street_material.gdshader")
		ridges.shader = preload("res://game/kinsay/ridges.gdshader")
		halo.shader = preload("res://game/kinsay/halo.gdshader")
		var noise := FastNoiseLite.new()
		noise.frequency = .085
		noise.fractal_octaves = 5
		var grain := NoiseTexture2D.new()
		grain.width = 256
		grain.height = 256
		grain.seamless = true
		grain.noise = noise
		_mat.set_shader_parameter("paper",grain)
		var keys := ["block","paving","masonry","plaster","tiles"]
		var scans := ["rough_wood","monastery_stone_floor","japanese_stone_wall","white_plaster_rough_01","grey_roof_tiles"]
		for i in keys.size():
			var mat := _mat if i == 0 else _mat.duplicate() as ShaderMaterial
			var path: String = "res://assets/kinsay/scans/"+scans[i]+"_"
			var suffix := "_2k.jpg" if i==1 else "_1k.jpg"
			mat.set_shader_parameter("surface_type",i)
			mat.set_shader_parameter("albedo_tex",load(path+"diff"+suffix))
			mat.set_shader_parameter("relief",load(path+"nor_gl"+suffix))
			if i in [1,2]:
				mat.set_shader_parameter("arm",load(path+"arm"+suffix))
			finishes[keys[i]]=mat
	_light.vertex_color_use_as_albedo = true
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_surfaces.begin(Mesh.PRIMITIVE_TRIANGLES)

func place(p: Vector3, angle := 0.0) -> void:
	frame = Transform3D(Basis(UP, angle), p)

func part(kind: String, p: Vector3, size: Vector3, color: Color, axis := Basis.IDENTITY) -> void:
	if not batches.has(kind):
		batches[kind] = []
	batches[kind].append([frame * Transform3D(axis.scaled_local(size), p), color])

func box(p: Vector3, size: Vector3, c: Color, axis := Basis.IDENTITY) -> void:
	part("block", p, size, c, axis)

func oval(p: Vector3, size: Vector3, c: Color, axis := Basis.IDENTITY) -> void:
	part("oval", p, size, c, axis)

func post(p: Vector3, r: float, h: float, c: Color, kind := "post") -> void:
	part(kind, p, Vector3(r * 2, h, r * 2), c)

func beam(a: Vector3, b: Vector3, w: float, c: Color, depth := 0.0, kind := "block") -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.95 else UP).normalized()
	part(kind, (a+b)*0.5, Vector3(w, a.distance_to(b), depth if depth > 0 else w), c,
		Basis(x, y, x.cross(y)))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_has_faces = true
	var n := (c - a).cross(b - a).normalized()
	if n.y < 0:
		n = -n
	_surfaces.set_normal(frame.basis * n)
	_surfaces.set_color(col)
	for p: Vector3 in [a,b,c,a,c,d]:
		_surfaces.add_vertex(frame * p)

func solid(p: Vector3, size: Vector3, angle := 0.0, camera_block := true, camera_only := false) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 2 if camera_only else (3 if camera_block else 1)
	body.transform = frame * Transform3D(Basis(Vector3.RIGHT, angle),p)
	var shape := CollisionShape3D.new()
	var rect := BoxShape3D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	root.add_child(body)

func _shape(kind: String) -> Mesh:
	if kind in ["Frame","Silk","Hull","Woven"]:
		return Figure.kit(kind).mesh
	if kind == "aura":
		var q := QuadMesh.new()
		q.size = Vector2(1.86,1.86)
		return q
	if kind in finishes or kind == "lit":
		return BoxMesh.new()
	if kind in ["oval","glow","leaf","bud"]:
		var ball := SphereMesh.new()
		ball.height = 1
		ball.radius = 0.5
		ball.radial_segments = {"leaf": 6, "bud": 4}.get(kind, 9)
		ball.rings = {"leaf": 2, "bud": 1}.get(kind, 5)
		return ball
	var cylinder := CylinderMesh.new()
	cylinder.height = 1
	cylinder.radial_segments = 8 if kind != "cone" else 20
	cylinder.rings = 0
	cylinder.bottom_radius = 0.5
	cylinder.top_radius = {"cone": 0.0, "robe": 0.3, "pot": 0.65}.get(kind, 0.5)
	return cylinder

func finish() -> void:
	for kind: String in batches:
		var group: Array = batches[kind]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = _shape(kind)
		mesh.instance_count = group.size()
		for i in group.size():
			mesh.set_instance_transform(i, group[i][0])
			mesh.set_instance_color(i, group[i][1])
		var node := MultiMeshInstance3D.new()
		node.name = kind
		node.multimesh = mesh
		if kind in ["bud","lit","glow","Frame","Silk"] or root.name == "BeyondTheWalls":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind in ["bud","post","pot","robe","cone","oval"]:
			node.layers = 2
		if root.name == &"BeyondTheWalls":
			node.material_override = ridges
		elif kind == "aura":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override = halo
		elif kind in ["Frame","Hull","Woven"]:
			node.material_override = Figure.paint
		elif kind == "Silk":
			var silk := ShaderMaterial.new()
			silk.shader = preload("res://game/kinsay/silk.gdshader")
			node.material_override = silk
		else:
			node.material_override = _light if kind in ["glow","lit"] else finishes.get(kind,_mat)
		root.add_child(node)
	if _has_faces:
		var node := MeshInstance3D.new()
		node.mesh = _surfaces.commit()
		node.material_override = ridges if root.name == &"BeyondTheWalls" else finishes["masonry" if root.name == &"Crossings" else "tiles"]
		root.add_child(node)
	batches.clear()
