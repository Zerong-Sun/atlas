extends SceneTree
func _init() -> void:
	var output := FileAccess.open("res://build/steam-test/Godot-Notices.txt", FileAccess.WRITE)
	output.store_line(Engine.get_license_text())
	output.store_line(JSON.stringify(Engine.get_copyright_info(), "  "))
	for name in Engine.get_license_info():
		output.store_line(name + "\n" + Engine.get_license_info()[name])
	output.close()
	quit()
