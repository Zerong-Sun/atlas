extends SceneTree

## Silent in-engine acting reel. Run at --fixed-fps 30 with the Dummy audio driver.
const OUT := "res://build/playtest/parlor/frames/"
var frame := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	call_deferred("_record")

func hold(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_jpg(OUT+"%04d.jpg"%frame,.96) != OK:
			quit(1)
			return
		frame += 1

func _record() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	I18n.load_lang("zh")
	main._open_parlor()
	var room = main._parlor
	var table = room.table
	for i in 4: await process_frame
	await hold(36)
	for city in ["venice","zayton","ormus","tauris"]:
		room.grid.get_node(city).pressed.emit()
		table.world.seed = "table-reel"
		if city == "tauris":
			table._job_begin(0)
			await hold(25)
			table._job_act(4)
			await hold(42)
			table._job_act(2)
			await hold(45)
		else:
			table._start("practice")
			await hold(32)
			if city == "venice":
				table._advise()
				await hold(44)
			for i in (6 if city=="venice" else 2):
				var move: Dictionary = table.model.dice.advice()
				table._pick(move.index)
				if move.flip:
					table._flip()
					await hold(11)
				await hold(12)
				table._load_ship(move.ship)
				await hold(30)
			await hold(28)
		table.close()
		await process_frame
	main.queue_free()
	await process_frame
	print("Captured ",frame," frames")
	quit(0)
