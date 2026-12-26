extends SceneTree

const Games = preload("res://core/minigames/city_games.gd")
const SOLUTIONS := ["001322110023","211100321232330011210333211","3013300121223010323011221103331110333"]
var failed := false
var elapsed := 0.0
var main
var table
var capture := DisplayServer.get_name() != "headless"

func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 110:
		printerr("City games timeout")
		quit(1)
	return false

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, msg: String) -> void:
	if not condition:
		failed = true
		printerr("FAIL: "+msg)

func shot(id: String) -> void:
	if not capture: return
	await create_timer(.8).timeout
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute("res://build/playtest/minigames")
	check(root.get_texture().get_image().save_png("res://build/playtest/minigames/"+id+".png") == OK,"capture "+id)

func settle_motion() -> void:
	if not capture: return
	while table.board.progress < 1.0: await process_frame

func press(id: String) -> void:
	var b := table.actions.find_child(id,true,false) as Button
	if not b or b.disabled or not b.is_visible_in_tree():
		check(false,"missing enabled button "+id)
		return
	b.pressed.emit()

func click_button(button: Button) -> void:
	for i in 5: await process_frame
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func escape() -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.pressed = down
		root.push_input(key,true)
	await create_timer(.32).timeout

func enter(city: String) -> void:
	main.state.city = city
	main._open_city()
	await process_frame
	check(main._city_view._game_btn.is_visible_in_tree(),"city button "+city)
	await click_button(main._city_view._game_btn)
	if capture: await create_timer(.5).timeout
	await process_frame
	check(main._top_modal() == table, "game owns modal")
	check(table.score.track_id == ("quay" if city == "kinsay" else city),"local music "+city)
	if capture: check(table.score.playing and table.score.stream.loop,"looping "+city)
	check(table.title.text.begins_with(I18n.t(Games.entry(city))),"localized table")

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
	for locale in ["zh","en"]:
		I18n.load_lang(locale)
		main.state.jdn += 1
		main.state.coins = 2000
		main.state.goods = {"pearls":1}
		await enter("venice")
		table.guide.pressed.emit()
		check(table.phase == "rules","rules open")
		press("Back")
		press("Tale")
		await shot("tale-"+locale)
		press("Order0")
		press("Practice")
		await settle_motion()
		press("Tip")
		check(table.advice.visible and table.model.dice.turn == 0,"advice is optional")
		check(table.model.promised == 0 and table.board.promised == 0,"delivery marked on the chosen ship")
		if locale == "zh": await shot("promised")
		await click_button(table.actions.get_node("Flip"))
		await settle_motion()
		await click_button(table.actions.find_child("Ship0",true,false))
		check(table.model.dice.flipped,"flip spent")
		# Simulate a rapid second click during the first pair's flight, even headless.
		table.board.progress = .1
		table._pick(1)
		table._load_ship(2)
		check(table.board.selected == 0 and table.model.dice.turn == 1,"no new selection or load during delivery")
		table.board.stop_motion()
		for i in [1,2,0,2,1]:
			await settle_motion()
			press("Ship%d"%i)
		check(table.model.settled and main.state.coins == 2000,"practice settles without cost")
		press("Again")
		press("large")
		check(table.actions.get_node("Reserve").text.contains(Panels.money(800)),"remaining silver before confirmation")
		await shot("reserve-"+locale)
		press("Cancel")
		check(main.state.coins == 2000,"cancel")
		await click_button(table.actions.find_child("small",true,false))
		await click_button(table.actions.get_node("Accept"))
		for i in 3:
			await settle_motion()
			press("Ship%d"%i)
			if i == 0:
				table.board.progress = .1
				table._flip()
				check(not table.board.flip,"no flip during delivery")
				table.board.stop_motion()
		await settle_motion()
		table.guide.pressed.emit()
		table.close()
		check(table.model.dice.turn == 3 and table.phase == "turn","rules retain wager and dice")
		await shot("dice-"+locale)
		await escape()
		check(table.quitting and main.state.coins == 2000,"Escape requests confirmation before surrender")
		press("Resume")
		table.close()
		press("Concede")
		check(main.state.coins == 1700 and not Games.available(main.state,"small"),"surrender and day cap")
		table.close()
		await enter("ormus")
		if locale == "zh":
			press("Tale")
			await shot("birds")
			press("Return")
			press("pearls")
			await shot("pearls")
			press("Accept")
			table.close()
			press("Concede")
			check(not main.state.goods.has("pearls") and main.state.flags.has("pearl-lost"),"pearl loss")
		table.close()
		await enter("kinsay")
		var before: int = main.state.coins
		for level in 3:
			press("Shift%d"%level)
			if level == 0:
				var q = table.model.quay
				var start: Vector2i = q.porter
				var click := InputEventMouseButton.new()
				click.position = table.board._position(start+Vector2i.UP)*table.board.size/Vector2(520,436)
				click.pressed = true
				click.button_index = MOUSE_BUTTON_LEFT
				table.board._gui_input(click)
				check(q.porter == start+Vector2i.UP,"tap neighbouring plank")
				press("Undo")
				check(q.porter == start,"undo direct step")
			press("Hint")
			check(table.move_hint.visible,"hint is visible")
			if level == 2: await shot("quay-"+locale)
			for digit in SOLUTIONS[level]:
				press("Move"+digit)
			check(table.model.settled,"warehouse %d"%level)
			press("Again")
		check(main.state.coins == before + (1200 if locale == "zh" else 0),"first clear wages")
		table.close()
		main.state.city = "samara"
		main._open_city()
		check(not main._city_view._game_btn.visible,"no table elsewhere")
		main._practice_annex_method("tarot")
		await process_frame
		var lesson = main._lesson_ui._challenge_view
		if capture:
			await create_timer(.98).timeout
			for rank in lesson.engine.state.cards:
				check(lesson._board._faces.get(MapArt.tarot_path("major-%d"%rank)) is Texture2D,"dealt face loaded")
		lesson._act("ask")
		check(lesson._dialogue.text == I18n.t("reading.clue0") and lesson.engine.moves == 0,"ask a guest")
		lesson._act("cell",lesson.engine.state.answer[0])
		await shot("reading-"+locale)
		lesson._act("leave")
		main._annex_layer.hide()
		await process_frame
	# A load in the same city must discard any old forfeit prompt and stop its score.
	main.state.jdn += 1
	main.state.coins = 2000
	await enter("venice")
	check(main._save("manual"),"save before a wager")
	press("small")
	press("Accept")
	var old: Games = table.model
	table.close()
	check(table.quitting and main._load("manual"),"restore with a pending wager")
	await process_frame
	check(not table.visible and table.model == null and not table.score.playing,"discard stale controls and music")
	check(not old.settle(main.state,main.executor,true) and main.state.coins == 2000,"no stale debit")
	await enter("venice")
	press("small")
	press("Accept")
	check(table.model.dice.pair == old.dice.pair,"paid roll persists after reload")
	table.close()
	press("Concede")
	check(main._load("auto"),"read the real autosave after settlement")
	check(main.state.coins == 1700 and not Games.available(main.state,"small"),"purse and daily limit persisted")
	print("CITY GAMES ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
