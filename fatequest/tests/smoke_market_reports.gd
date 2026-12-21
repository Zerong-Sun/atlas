extends "res://tests/smoke_exploration.gd"


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang("zh")
	main._begin_kinsay()
	await frames()
	var state: WorldState = main.state
	var market: Market = main._market
	main._open_market()
	await frames()
	var view = main._market_view
	view._tabs.current_tab = 2
	await frames()
	var target: String = market.correspondents(state).front()
	var good: String = view._price_good
	var coins := state.coins
	for action in ["guess_low", "ask", "request"]:
		var btn := button(view._reports, "report", action + "/" + target)
		if btn == null:
			quit(1)
			return
		btn.pressed.emit()
		btn.pressed.emit()
		await frames()
	check(state.coins == coins - Market.POSTAGE, "single charge")
	check(Market.latest(state, target, good, Market.PRICED).is_empty(), "no precise rumours")
	check(not market.inquire(state, target, good, "request"), "duplicate blocked")
	check(not market.inquire(state, target, good, "inspect"), "cannot inspect remotely")
	var back := SaveGame.deserialize(SaveGame.read("auto"))
	check(not back.is_empty() and back.state.notebook == state.notebook and back.state.coins == state.coins, "post saved")
	main._leave_market()
	await frames()
	state.jdn += Market.LETTER_DELAY
	state.active_journey = {"to": target}
	check(market.deliver_letters(state) == 0, "no letter in transit")
	state.active_journey = {}
	main._refresh_hud()
	var reply := Market.latest(state, target, good, Market.PRICED)
	check(reply.get("medium") == "letter" and market.deliver_letters(state) == 0, "one reply")
	if reply.is_empty():
		quit(1)
		return
	check(reply.choice == market.sell_price(main.db.get_record(good), main.db.get_record(target), state.jdn, state.seed), "actual counter")
	state.jdn += Market.QUOTE_DAYS
	check(not Market.fresh(reply, state.jdn), "old price expired")
	state.city = target
	main._refresh_hud()
	main._open_notebook()
	await frames()
	var before := SaveGame.serialize(state, main.clock)
	for query in ["个人推测", "他人转述", "已过期"]:
		main._bag.search.text = query
		main._bag.search.text_changed.emit(query)
		await frames()
		check(button(main._bag.list, "entry", good) != null, query)
	check(SaveGame.serialize(state, main.clock) == before, "reading preserves state")
	var note := button(main._bag.list, "entry", good)
	note.pressed.emit()
	await frames()
	var verify := button(main._bag.list.get_child(note.get_index() + 1), "verify", good)
	if verify != null:
		verify.pressed.emit()
		await frames()
	check(Market.latest(state, target, good).medium == "verified", "counter verification")
	check(not market.inquire(state, target, good, "inspect"), "no repeated check")
	I18n.load_lang("en")
	main._open_notebook()
	main._bag.search.text = "Verified"
	main._bag.search.text_changed.emit("Verified")
	await frames()
	check(button(main._bag.list, "entry", good) != null, "English evidence")
	check(I18n.missing_keys().is_empty(), str(I18n.missing_keys()))
	print("MARKET_REPORTS failures=", failures)
	quit(int(failures > 0))
