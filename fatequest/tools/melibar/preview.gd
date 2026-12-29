extends SceneTree
## Only the preview traveller's origin differs from a normal start.
func _initialize() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-Melibar-Preview"):
		quit(2)
		return
	await process_frame
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var traveller: Dictionary = main.db.get_record("cartographer").duplicate(true)
	traveller.start = "melibar"
	main._begin(traveller)
	print("Melibar preview: ", main.state.city)
