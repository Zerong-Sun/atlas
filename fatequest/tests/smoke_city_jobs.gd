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
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/playtest/minigames")
	root.get_texture().get_image().save_png("res://build/playtest/minigames/"+id+".png")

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
			var before: int = main.state.coins
			press("Stage0")
			for stage in 3:
				var job: Trial = table.model.trial
				check(job.level == stage,"stage")
				await process_frame
				if stage == 2: await shot(job.kind+"-"+lang)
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
			if failed: break
	print("CITY JOBS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
