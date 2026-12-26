extends "res://tools/art/tables/capture.gd"

## Record the nine live rigs in the room, then a complete alternate channel.
func _record() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	I18n.load_lang("zh")
	main._open_parlor()
	var room = main._parlor
	room._page(1)
	await hold(30)
	for id in ["iching","fengshui","jiaobei","geomancy","western","runes","dream","coffee","tarot"]:
		room._study(id)
		var view = room.lesson._challenge_view
		await process_frame
		await hold(20)
		if id == "tarot":
			# Open the second set just as a player would, through the first
			# three reports. Only the demonstration of the new set is filmed.
			for guest in 3:
				for i in view.engine.state.answer: view._act("cell",i)
				view._act("submit")
			view._act("fresh")
			await hold(31)
			view._act("ask")
			await hold(36)
			for i in view.engine.state.answer:
				view._act("cell",i)
				await hold(20)
			view._act("submit")
			await hold(30)
		else:
			view._mentor.inspect()
			await hold(18)
			for i in 3:
				var step: Dictionary = view.engine.suggestion()
				view._act(step.action,step.get("index",0))
				await hold(13)
		room.close()
		await process_frame
	room._page(0)
	room.grid.get_node("maldive").pressed.emit()
	var table = room.table
	table._page(1)
	await hold(28)
	table._job_begin(2)
	await hold(24)
	table._job_hint()
	await hold(24)
	for turn in 9:
		if table.phase!="job": break
		table._job_act(table.model.trial.next_move())
		await hold(13)
	await hold(32)
	main.queue_free()
	await process_frame
	print("Captured ",frame," frames")
	quit(0)
