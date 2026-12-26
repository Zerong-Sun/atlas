extends SceneTree

## Render the same panels used in the game, including resting positions of
## independent props. These optional frames go in the portable review reader.
const Work = preload("res://core/narrative/scene_work.gd")
const Sheet = preload("res://core/narrative/field_sheets.gd")
const Plate = preload("res://game/ui/evidence_plate.gd")
const OUTPUT := "/tmp/fq-story-plates/"

func _init() -> void:
	call_deferred("_render")


func _render() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run the gallery export with --gui")
		quit(1)
		return
	I18n.load_lang("zh")
	Motion.reduce_motion = true
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var view := SubViewport.new()
	view.size = Vector2i(384,384)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var plate := Plate.new()
	view.add_child(plate)
	plate.board.custom_minimum_size = Vector2.ONE * 384
	plate.size = Vector2(404,500)
	var ids := Sheet.LOCAL.keys()
	for line in Work.LINES + Work.PAIRS:
		for arm in ["a","b"]:
			ids.append("ev-voyage-"+line+"-3"+arm)
	var count := 0
	for id in ids:
		plate.open(id,{})
		plate.restyle()
		await process_frame
		await process_frame
		plate.position -= plate.board.global_position
		for after in [false,true]:
			if after:
				if plate._item < 0:
					continue
				plate.sync({"field."+plate.key:true})
				await process_frame
				await process_frame
			RenderingServer.force_draw()
			var frame := view.get_texture().get_image()
			if frame.is_empty() or frame.save_webp(OUTPUT+id+("-after" if after else "")+".webp",true,.90) != OK:
				printerr("Unable to render ", id)
				quit(1)
				return
			count += 1
	print("GALLERY scenes=",ids.size()," frames=",count)
	quit(int(count != 84))
