extends SceneTree
## Sample the actual imported skins and their game material at two points.
const Stage = preload("res://game/minigames/opponent.gd")
const OUT := "res://build/playtest/portraits/"

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Portrait capture requires a rendering display")
		quit(1)
		return
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	I18n.load_lang("zh")
	var desk := Stage.new()
	root.add_child(desk)
	await process_frame
	var subjects := OS.get_cmdline_user_args()
	if subjects.is_empty():
		subjects.append_array(Stage.ROLES.keys())
		subjects.append_array(Stage.Art.CAST.keys())
	for id in subjects:
		var teaching := id not in Stage.ROLES
		if teaching and id not in Stage.Art.CAST:
			printerr("Unknown character ",id)
			quit(1)
			return
		desk.seat(id,null,teaching)
		var count := 0
		for part in desk.actor.find_children("*","MeshInstance3D",true,false):
			count += 1
			print(id," ",part.name," ",part.get_aabb().size)
		if count < 4:
			quit(2)
			return
		var first := PackedByteArray()
		for i in 2:
			desk.player.play("Explain" if teaching else "Offer")
			desk.player.seek((.57 if teaching else .30)*i,true)
			desk.player.pause()
			desk.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			for frame in 3: await RenderingServer.frame_post_draw
			var im := desk.viewport.get_texture().get_image()
			var bounds := im.get_used_rect()
			if bounds.size.x < 200 or bounds.size.y < 340 or im.get_data() == first:
				printerr("Empty or unchanged pose ",id," frame ",i)
				quit(4)
				return
			if i==0: first = im.get_data()
			if im.save_png(OUT+id+str(i)+".png") != OK:
				quit(3)
				return
	desk.queue_free()
	await process_frame
	print("PORTRAITS PASS")
	quit(0)
