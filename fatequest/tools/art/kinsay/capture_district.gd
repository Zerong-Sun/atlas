extends SceneTree
## Flatten the current mesh batches for the offline Blender lighting scene.
## The live streets remain the source of placements. Never opens a campaign.
const Street = preload("res://game/kinsay/street.gd")
const Figure = preload("res://game/kinsay/traveller.gd")
const DEST := "res://build/kinsay/"
var out: FileAccess
var mesh_names := {}
var count := 0

func _initialize() -> void:
	await process_frame
	var street := Street.new()
	root.add_child(street)
	street.district.evening = true
	street.district.dusk = 1
	street.district._process(0)
	street._process(.01)
	street.process_mode = Node.PROCESS_MODE_DISABLED
	for tick in 12:
		await process_frame
	for key: String in Figure.pieces:
		mesh_names[Figure.pieces[key].mesh] = key
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	out = FileAccess.open(DEST+"District.meshdata",FileAccess.WRITE)
	if not out:
		quit(1)
		return
	_collect(street,"Clues")
	out.close()
	print("Captured ", count, " mesh groups for Blender.")
	# Let the asynchronous stone grain finish before releasing the renderer.
	var paint: ShaderMaterial = preload("res://game/kinsay/model.gd")._mat
	var grain: NoiseTexture2D = paint.get_shader_parameter("paper")
	if grain.get_image() == null:
		await grain.changed
	paint.set_shader_parameter("paper",null)
	grain = null
	street.queue_free()
	for i in 5:
		await process_frame
	quit(0 if count > 150 else 1)

func _collect(node: Node, category: String) -> void:
	if node is Node3D and not node.visible:
		return
	if node.name in [&"Quays",&"Crossings",&"NorthBank",&"SouthBank",&"LakePavilion",&"Shops",
			&"Orchards",&"PepperMat",&"CarpentersChalk",&"BeyondTheWalls"]:
		category = String(node.name)
	if node is MultiMeshInstance3D:
		var multi: MultiMesh = node.multimesh
		if node.name == &"aura" or multi.mesh is QuadMesh:
			return
		var rows := PackedFloat32Array()
		for i in multi.instance_count:
			_append(rows,node.global_transform*multi.get_instance_transform(i),multi.get_instance_color(i))
		var label := String(node.name)
		if category == "Clues" and label in ["Hull","Frame","Silk","lit","post"]:
			category = "Boats and river lights"
		_store(multi.mesh,rows,category,label)
	elif node is MeshInstance3D and node.name != &"Contact":
		var rows := PackedFloat32Array()
		_append(rows,node.global_transform,Color.WHITE)
		var label: String = mesh_names.get(node.mesh,"Water" if node.mesh is PlaneMesh else "Eaves")
		if mesh_names.has(node.mesh):
			category = "Orchards" if label.begins_with("Willow") or label.begins_with("Peach") else "Cast"
		_store(node.mesh,rows,category,label)
	for child in node.get_children():
		_collect(child,category)

func _append(data: PackedFloat32Array, pose: Transform3D, tint: Color) -> void:
	for v: Vector3 in [pose.basis.x,pose.basis.y,pose.basis.z,pose.origin]:
		data.append_array(PackedFloat32Array([v.x,v.y,v.z]))
	data.append_array(PackedFloat32Array([tint.r,tint.g,tint.b]))

func _store(mesh: Mesh, transforms: PackedFloat32Array, group: String, label: String) -> void:
	for surface in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		if arr[Mesh.ARRAY_COLOR] != null:
			colors = arr[Mesh.ARRAY_COLOR]
		if arr[Mesh.ARRAY_INDEX] != null:
			indices = arr[Mesh.ARRAY_INDEX]
		out.store_line(JSON.stringify([group,label,points.size(),indices.size(),colors.size(),
			transforms.size(),mesh_names.has(mesh)]))
		out.store_buffer(points.to_byte_array())
		out.store_buffer(indices.to_byte_array())
		out.store_buffer(colors.to_byte_array())
		out.store_buffer(transforms.to_byte_array())
		count += 1
