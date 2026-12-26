extends "res://tests/smoke_exploration.gd"

const Book = preload("res://core/world/notebook.gd")
const View = preload("res://game/ui/journey_notebook.gd")
const Four = preload("res://core/character/first_four.gd")
const Mail = preload("res://core/narrative/letters.gd")


func _notes() -> void:
	var honest := {Four.UNLOAD: true}
	for suffix in ["5bc","5bd"]:
		var id: String = "ev-voyage-east5-" + suffix
		var old := I18n.t("ui.notebook.brief." + id)
		var entry := Book.entry("event",id,"kinsay",main.state.jdn,0)
		main.state.flags[Four.UNLOAD] = true
		var settled := View.brief(main,"event",id,0)
		check(settled != old and settled != "" and I18n.has("ferry."+suffix+".brief"),"unload ending "+suffix)
		entry.archive_flags = {}
		check(View._summary(main,entry).contains(old),"heir cannot change old outcome "+suffix)
		main.state.flags.erase(Four.UNLOAD)
		entry.archive_flags = honest
		var archived := View._summary(main,entry)
		check(archived.contains(settled) and not archived.contains(old),"old unload preserved "+suffix)
		check(View.brief(main,"event",id,0) == old,"legacy "+suffix)
	var dock := Book.entry("event",Four.DOCK,"chinghianfu",main.state.jdn,1)
	dock.archive_flags = {"first.east5.2b":true}
	main.state.flags[Four.UNLOAD] = true
	check(View._summary(main,dock).contains(I18n.t("ui.notebook.brief."+Four.DOCK+".1")),"professional dock archive")
	dock.archive_flags = honest
	main.state.flags.erase(Four.UNLOAD)
	check(View._summary(main,dock).contains(I18n.t("ferry.brief")),"public dock archive")


func _old_mail() -> void:
	for kind in Mail.REPLIES:
		var id: String = Mail.PREFIX+kind+":hawk"
		var letter := Mail.page(id)
		for index in 2:
			var old_key := "letter.accept."+str(kind)+".result" if index == 0 else "letter.give.result"
			var page := {"event":id,"choice":index,"result":old_key}
			main.state.once_fired.erase(id)
			check(not main._resume_reading(page),"no unplayed mail")
			main.state.once_fired[id] = true
			var before := SaveGame.serialize(main.state,main.clock)
			check(main._resume_reading(page),"old checkpoint "+old_key)
			var current: String = letter.choices[index].resultText
			check(main._dialog._result_key == current and main._reading_checkpoint.get("result") == current,"new reading "+current)
			check(before == SaveGame.serialize(main.state,main.clock),"effects not repeated")
			page.result = "letter.give.result" if index == 0 else "letter.accept.private.result"
			check(not main._resume_reading(page),"mismatched reply rejected")
			if index == 0:
				page.result = "letter.accept.private.result" if kind == "copies" else "letter.accept.copies.result"
				check(not main._resume_reading(page), "wrong fee class rejected")


func _run() -> void:
	root.size = Vector2i(960,600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	main._begin(main.db.get_record("cartographer"))
	await drain()
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		_notes()
		_old_mail()
	main.queue_free()
	await frames()
	print("STORY REGRESSION failures=",failures)
	quit(int(failures>0))
