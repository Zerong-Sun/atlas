extends "res://tests/smoke_p1_exploration.gd"

const Rules = preload("res://core/retainer/companions.gd")
const COMPANION_ID := "npc-kinsay-interpreter"
const ROUTE := "rt-kinsay-zayton"


func click(parent: Node, key: String, id: String) -> void:
	await frames()
	for b in parent.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.get_meta(key, "") == id:
			b.pressed.emit()
			await frames()
			return
	check(false, "missing " + key + " " + id)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960, 640)
	for lang in ["zh", "en"]:
		main = load("res://game/screens/main.tscn").instantiate()
		root.add_child(main)
		await frames()
		I18n.load_lang(lang)
		Motion.reduce_motion = true
		main._begin(main.db.get_record("cartographer"))
		await frames()
		main.executor.execute(main.state, main._roster.hire_effects(main.db.get_record(COMPANION_ID)))
		main._open_party()
		await click(main._party.list, "promise", COMPANION_ID)
		check(Rules.status(main.state, COMPANION_ID) == "promised", "promise")
		main._party.layer.hide()
		main._close_city()
		await click(main._panel, "prepare", ROUTE)
		var before: int = main.state.coins
		await click(main._panel, "ask", ROUTE)
		check(main.state.coins == before - 50, "paid for road advice")
		var saved: Dictionary = SaveGame.read("auto")
		check(not saved.is_empty() and saved.state.flags.has("party.road." + ROUTE + ".ask"), "saved before ticket")
		await click(main._panel, "route_id", ROUTE)
		main._travel_confirm._confirm.pressed.emit()
		await drain()
		check(Rules.status(main.state, COMPANION_ID) == "done", "fulfilled on arrival")
		main._open_party()
		await frames()
		var secret := I18n.t("ui.company.secret.letter")
		check(main._party.list.find_children("*", "Label", true, false).any(func(n): return n.text == secret), "secret shown")
		check(I18n.missing_keys().is_empty(), "translations")
		main.queue_free()
		await frames()
	print("COMPANION_UI failures=", failures)
	quit(int(failures > 0))
