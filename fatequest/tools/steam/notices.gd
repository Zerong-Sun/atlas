extends SceneTree
func _init() -> void:
	var folder := "steam-p2" if OS.get_environment("FQ_EDITION") == "P2" else "steam-test"
	var output := FileAccess.open("res://build/%s/Godot-Notices.txt" % folder, FileAccess.WRITE)
	if output == null:
		printerr("Cannot write engine notices")
		quit(1)
		return
	output.store_line(Engine.get_license_text())
	output.store_line(JSON.stringify(Engine.get_copyright_info(), "  "))
	for name in Engine.get_license_info():
		output.store_line(name + "\n" + Engine.get_license_info()[name])
	output.close()
	quit()
