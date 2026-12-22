extends "res://tests/smoke_exploration.gd"


func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("/tmp/fq-freight-" + label + ".png")


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960, 600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	I18n.load_lang("zh")
	main._begin(main.db.get_record("cartographer"))
	await frames()
	var view = main._market_view
	main._open_market()
	await frames()
	view._tabs.current_tab = 3
	await frames()
	capture("board")
	var rows := Market.Freight.offers(main._market, main.state)
	var sign := button(view._freight, "trade_action", "sign")
	if sign == null or rows.is_empty():
		quit(1)
		return
	var start: int = main.state.coins
	var row: Dictionary = rows.front()
	print("RUN ", row)
	sign.pressed.emit()
	sign.pressed.emit()
	check(main.state.coins == start - row.cost, "single charge")
	await frames()
	capture("signed")
	check(Market.Freight.active(main.state) == row, "sign")
	var back := SaveGame.deserialize(SaveGame.read("auto"))
	check(not back.is_empty() and Market.Freight.active(back.state) == row, "terms saved")
	main._leave_market()
	await frames()
	main._open_notebook()
	await frames()
	var summary := preload("res://game/ui/freight_board.gd").summary(main.db, row)
	check(main._bag.list.get_children().any(func(n): return n is Label and n.text == summary), "pinned note")
	main._bag.layer.hide()
	await ride(row.route, row.mode)
	await frames()
	check(main.state.city == row.target and Market.Freight.active(main.state) == row, "arrived after reload")
	# A gift of the same kind must not make the paid unit undeliverable.
	main.executor.execute(main.state, [{"op":"goods","id":row.id,"value":1,"reason":"local-gift"}])
	I18n.load_lang("en")
	main._open_market()
	check(view._tabs.current_tab == 3, "arriving opens the contract")
	await frames()
	capture("delivery")
	var deliver := button(view._freight, "trade_action", "deliver")
	if deliver == null:
		quit(1)
		return
	var before: int = main.state.coins
	deliver.pressed.emit()
	deliver.pressed.emit()
	await frames()
	check(main.state.coins >= before + row.net and Market.Freight.active(main.state).is_empty(), "delivered")
	check(main.state.goods.get(row.id) == 1, "paid unit consumed")
	view._sell(main.db.get_record(row.id))
	check(main.state.goods.get(row.id) == 1, "gift stays locked")
	print("DELIVERED payout=", main.state.coins - before, " margin=", main.state.coins - before - row.cost - row.fare)
	check(main._load("auto") and main.state.coins >= before + row.net and Market.Freight.active(main.state).is_empty(), "settled save")
	check(main.state.purchases[row.id].granted.get(row.target) == 1, "gift provenance persisted")
	check(I18n.missing_keys().is_empty(), "bilingual terms")
	print("FREIGHT UI failures=", failures)
	quit(int(failures > 0))
