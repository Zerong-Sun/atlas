extends SceneTree

## A short real-time tour, including the timed (not recall) response in Zayton.
const Trial = preload("res://core/minigames/city_trial.gd")
var elapsed := 0.0
var table

func _process(dt: float) -> bool:
	elapsed += dt
	if elapsed > 70: quit(1)
	return false

func _initialize() -> void:
	call_deferred("_run")

func step(index: int, delay := .39) -> void:
	table._job_act(index)
	await create_timer(delay).timeout

func _run() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin(main.db.get_record("merchant"))
	await process_frame
	main._dialog_layer.hide()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.seed = "oars"
	I18n.load_lang("zh")
	table = main._city_table
	for city in ["cascar","tauris","samarcanda","cotan","maldive","zayton"]:
		main.state.city = city
		main._open_city()
		main._city_view._game_btn.pressed.emit()
		if city == "zayton": table._job_menu()
		await create_timer(1.2).timeout
		table._job_begin(2 if city in ["cotan","zayton","cascar"] else 0)
		await create_timer(.7).timeout
		var game: Trial = table.model.trial
		match game.kind:
			"chase":
				for digit in "00033282": await step(int(digit),.34)
			"bid":
				for lot in game.s.lots:
					if lot[2] == 4: await step(4,.75)
					await step(int(lot[1])+1 if lot[2] >= 3 else 3,.8)
			"tile":
				for i in 9:
					for j in 3:
						if game.s.tiles[i] != game.solution[i]: await step(i,.38)
			"jade":
				for turn in 2:
					var n: int = game.s.possible.size()/3
					for i in n*2:
						var stone: int = game.s.possible[i]
						await step(stone,.18)
						if i >= n: await step(stone,.18)
					await step(9,.75)
				await step(game.s.possible[0])
			"reef":
				for digit in "0212012": await step(int(digit),.43)
			"echo":
				table._job_act(8)
				while game.status == "play":
					var i := int(game.s.beat)-8
					if i in range(8) and Trial.RHYTHMS[2][i]=="1" and i not in game.s.hits and game.s.clock/Trial.BEATS[2]>=i+8.5:
						table._job_act(10)
					await process_frame
		print(game.kind," ",game.status)
		if game.status != "won":
			quit(1)
			return
		await create_timer(1.25).timeout
		table.close()
	main.queue_free()
	await process_frame
	if OS.has_feature("movie"):
		root.get_node("AudioDirector").queue_free()
		await create_timer(.55).timeout
	quit(0)
