extends "res://tests/smoke_exploration.gd"

const Drum := "ev-voyage-inner3-1"
const Hat := "ev-voyage-inner5-1"


func choose(id: String) -> void:
	var b := button(main._city_view._figures, "event_id", id)
	if b == null:
		return
	b.pressed.emit()
	await frames()
	check(main._current_event.id == id,"entered " + id)
	main._dialog._numbers[0].pressed.emit()
	await frames()
	main._dialog._choices.get_child(0).pressed.emit()
	await frames()
	await drain()


func next_leg() -> void:
	for i in 10:
		var step: Dictionary = main._step()
		if step.kind == "ask":
			var before: int = main.state.revealed.size()
			main._city_view.guide_button.pressed.emit()
			await frames()
			check(main.state.revealed.size() > before, "enquiry found a new road")
			continue
		if step.kind in ["depart","prepare"]:
			await ride(step.route,step.mode)
			check(main.state.city == step.destination, "first leg " + step.destination)
			return
		break
	check(false,"no onward passage in " + main.state.city)


func _run() -> void:
	Motion.reduce_motion = true
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	main._begin(main.db.get_record("translator"))
	await drain()
	var balance: int = main.state.coins
	main._city_view.news_button.pressed.emit()
	await frames()
	button(main._bag.list,"investigate",Drum + "/record").pressed.emit()
	await frames()
	check(main.state.coins == balance and not main.state.once_fired.has(Drum),"no cost, no promise")
	main._bag.switch_view.pressed.emit()
	var lead := button(main._bag.list, "entry", Drum)
	lead.pressed.emit()
	var details: Control = main._bag.list.get_child(lead.get_index() + 1)
	check(details.get_child(1).text == I18n.t("ui.track.clue.inner3"), "clue without unread scene")
	button(details, "opening", Drum).pressed.emit()
	await frames()
	check(main._load("auto") and main.state.pursuit.kind == "lead", "rumour before promise")
	for i in 2:
		await next_leg()
		check(main.state.pursuit.id == Drum, "retain lead on the way to Merv")
	check(main.state.city == "merva", "arrived at the source")
	check(main._step().site == Drum, "meet drummer at source")
	await choose(Drum)
	for act in ["2a","3a","4a"]:
		await next_leg()
		await choose("ev-voyage-inner3-" + act)
	check(main._step().target == "yarcan", "drummer before hat")
	await choose(Hat)
	check(main._load("auto") and main._step().target == "yarcan", "Yarcan stays pinned")
	main._open_bag()
	button(main._bag.list,"opening",Hat).pressed.emit()
	await frames()
	await next_leg()
	check(main.state.city == "cotan","Cotan")
	await choose("ev-voyage-inner5-2a")
	check(main._load("auto") and main._step().target == "pein","hat saved")
	main._open_bag()
	button(main._bag.list,"opening",Drum).pressed.emit()
	await frames()
	await next_leg()
	await choose("ev-voyage-inner3-5ac")
	check(main._step().target == "pein","resume instead of restarting")
	print("KASHGAR seed=",main.state.seed," coins=",main.state.coins," year=", main.clock.year())
	main.queue_free()
	await frames()
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	var merchant: Dictionary = main.CharacterGeneratorCore.regional_role(main.db.get_record("merchant"))
	merchant.start_date = main.db.get_record("era-1325").startDate
	main._begin(merchant)
	await drain()
	await choose("ev-voyage-coast8-1")
	for act in ["2a","3a","4a","5aa"]:
		await next_leg()
		await choose("ev-voyage-coast8-" + act)
	check(main.state.city == "sofala" and main._step().destination == "kilwa", "ship back")
	main._city_view.guide_button.pressed.emit()
	await frames()
	button(main._panel,"sounding","copy").pressed.emit()
	await frames()
	check(main.state.flags.has("soundings.copy"), "get the copy before buying passage")
	await next_leg()
	main._open_bag()
	button(main._bag.list,"sounding","lines").pressed.emit()
	await frames()
	button(main._bag.list,"sounding","checked").pressed.emit()
	await frames()
	check(main._load("auto") and main.state.flags.has("soundings.checked"),"Kilwa findings")
	main._open_notebook()
	var finding := button(main._bag.list, "entry", "checked")
	finding.pressed.emit()
	check(main._bag.list.get_child(finding.get_index()+1).get_child(0).text.contains(I18n.t("ui.soundings.checked.result")), "review checked evidence")
	print("SOFALA seed=",main.state.seed," coins=",main.state.coins," year=",main.clock.year())
	print("JUNCTIONS failures=",failures)
	quit(int(failures > 0))
