extends SceneTree

const Games = preload("res://core/minigames/city_games.gd")
const Trial = Games.Trial
var failed := false
var main
var table
var elapsed := 0.0
var capture := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	call_deferred("_run")

func _process(dt: float) -> bool:
	elapsed += dt
	if elapsed > 165: quit(1)
	return false

func check(ok: bool, note: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ",note)

func press(id: String) -> void:
	var b := table.actions.find_child(id,true,false) as Button
	if b == null or b.disabled or not b.is_visible_in_tree():
		check(false,"button "+id+" in "+table.phase)
		return
	b.pressed.emit()

func shot(id: String) -> void:
	if not capture: return
	await create_timer(.35).timeout
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute("res://build/playtest/minigames")
	check(root.get_texture().get_image().save_png("res://build/playtest/minigames/"+id+".png") == OK,"capture "+id)

func _check_boundaries() -> void:
	var board = table.board
	var job: Trial = table.model.trial
	match job.kind:
		"reef":
			var old_cell := Vector2(112,130)
			check(board._hit(old_cell) == 0,"first channel available")
			table._job_act(0)
			check(board._hit(old_cell) == -1,"previous channel expires before redraw")
			table._job_undo()
		"bid":
			var cash: int = job.s.cash
			var id: int = board._hit(Vector2(260,150))
			check(id == 4,"inspection hit")
			table._touch_job(id)
			check(not job.s.checked and job.s.cash == cash,"touching silk is free")
			press("Play4")
			check(job.s.checked and job.s.cash == cash-1,"one inspection fee")
			check(board._hit(Vector2(260,150)) == -1,"inspected silk no longer clickable")
			table._job_begin(0)
		"jade":
			for side in [0,1,2]:
				for t in [.25,.5,1.0]:
					var angle: float = board.job_art.beam_angle(side,t)
					var right := Vector2.RIGHT.rotated(angle)
					var left := Vector2.LEFT.rotated(angle)
					check(signf(left.y-right.y) == [0,1,-1][side],"heavy pan descends")
		"echo":
			press("Play8")
			table._process(9.25*Trial.BEATS[0])
			var tap := table.actions.find_child("Play10",true,false) as Button
			check(tap != null and not tap.disabled,"reply after crossing beat eight in a single frame")
			table._job_begin(0)

func _run() -> void:
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin(main.db.get_record("merchant"))
	await process_frame
	main._dialog_layer.hide()
	main.state.active_event = ""
	main.state.pending_events.clear()
	table = main._city_table
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for city in Trial.JOBS:
			main.state.city = city
			main._open_city()
			await process_frame
			var entry: Button = main._city_view._game_btn
			check(entry.is_visible_in_tree() and root.get_visible_rect().encloses(entry.get_global_rect()),"entry "+city)
			entry.pressed.emit()
			if city == "zayton": press("Song")
			check(table.phase == "job_menu","lobby "+city)
			check(table.score.track_id == Trial.JOBS[city],"local score "+city)
			check(table.board.ground.texture != null and not table.board.live,"preview is passive")
			if capture: check(table.score.playing and table.score.stream.loop_end>0,"music playing "+city)
			var before: int = main.state.coins
			press("Stage0")
			await process_frame
			await process_frame
			_check_boundaries()
			if table.model.trial.kind == "jade":
				# Weigh the genuine stone on each pan using the real buttons.
				for heavy in [1,2]:
					var jade: Trial = table.model.trial
					for k in heavy: press("Play%d"%jade.genuine)
					for k in 3-heavy: press("Play%d"%((jade.genuine+1)%jade.s.pans.size()))
					press("Play9")
					check(jade.s.recent[1] == heavy,"pan and reading agree")
					if lang == "zh": await shot("balance-%d"%heavy)
					table._job_begin(0)
			for stage in 3:
				var job: Trial = table.model.trial
				check(job.level == stage,"stage")
				await process_frame
				if stage == 2: await shot(job.kind+"-"+lang)
				if job.kind == "tile" and stage == 0:
					# Feed a real table-space pointer, then undo via its keyboard equivalent.
					var before_tile: Array = job.s.tiles.duplicate()
					await process_frame
					var click := InputEventMouseButton.new()
					click.position = Vector2(148,107)*table.board.size/Vector2(520,436)
					click.pressed = true
					click.button_index = MOUSE_BUTTON_LEFT
					table.board._gui_input(click)
					check(job.s.turns == 1,"tile pivot uses the scaled hit area")
					press("StepBack")
					check(job.s.tiles == before_tile,"rotation reversible")
				match job.kind:
					"chase","reef":
						var path: String = ["0382","003337","00033282"][stage] if job.kind=="chase" else ["0212012","02031220","310121031"][stage]
						press("Play"+path[0])
						press("StepBack")
						for digit in path: press("Play"+digit)
					"tile":
						for i in 9:
							for j in 3:
								if job.s.tiles[i] != job.solution[i]: press("Play%d"%i)
					"bid":
						for lot in job.s.lots:
							var amount := int(lot[1])+1 if lot[2] >= 3 and not (stage == 1 and lot[1] == 1) else 3
							press("Play%d"%amount)
					"jade":
						for turn in 2:
							if job.s.possible.size() == 1: break
							var portion := ceili(job.s.possible.size()/3.0)
							for j in portion*2:
								var id := "Play%d"%job.s.possible[j]
								press(id)
								if j >= portion: press(id)
							press("Play9")
						if not job.s.guess: press("Play10")
						press("Play%d"%job.s.possible[0])
					"echo":
						press("Play9")
						if capture and stage == 0 and lang == "zh":
							await create_timer(6.1).timeout
						else: table._process(7.0)
						for i in 8:
							if Trial.RHYTHMS[stage][i] == "1": press("Play%d"%i)
						press("Play10")
				check(job.status == "won" and table.model.settled,"settle "+job.kind+str(stage))
				if stage < 2: press("Next")
			check(main.state.coins-before == (1200 if lang=="zh" else 0),"one wage per job "+city)
			press("Jobs")
			if city == "zayton":
				press("DiceTable")
				check(table.model.dice != null,"dice still open")
			table.close()
			print("JOBS ",lang," ",city)
	print("CITY JOBS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
