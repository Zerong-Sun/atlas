extends "res://tests/smoke_folio.gd"

func action(box: Control, kind: String, gid := "") -> Button:
	for b in box.find_children("*","Button",true,false):
		if b.get_meta("trade_action","") == kind and not b.disabled and (gid.is_empty() or b.get_meta("good_id") == gid):
			return b
	return null


func click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	phase = "views"
	root.content_scale_size = Vector2i(1280,720)
	root.size = root.content_scale_size
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	Motion.reduce_motion = true
	main._begin(main.db.get_record("merchant"))
	await settle()
	main._hide_transit()
	clear_modals()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.city = "zayton"
	main.state.coins = 100000
	main.state.goods.clear()
	main.state.purchases.clear()
	main.state.cargo_slots = 12
	main._open_city()
	main._open_market()
	var view = main._market_view
	await page("list",view)
	check(not view._gallery and view._stock_box.columns==1,"default list")
	click(view._switch)
	await page("gallery",view)
	check(view._stock_box.columns >= 3, "wide gallery")
	var slots := {}
	for good in main.db.get_table("goods"):
		var art := MapArt.goods_icon(good.id) as AtlasTexture
		check(art != null, "painted goods atlas for "+good.id)
		if art == null:
			continue
		check(not slots.has(art.region), "unique art for "+good.id)
		slots[art.region] = true
		var mark := Panels.goods_mark(good.id, art, I18n.t(good.name), Metrics.icon_lg())
		check(mark is TextureRect and mark.texture == art, "bag uses painting for "+good.id)
		mark.free()
	var stock = view._stock_box
	var hold = view._hold_box
	var buy := action(stock,"buy")
	var gid: String = buy.get_meta("good_id")
	var before: int = main.state.coins
	var inspect := action(stock,"inspect",gid)
	var neighbor := action(stock,"buy","tea")
	var neighbor_y := neighbor.global_position.y
	click(inspect)
	await page("detail",view)
	check(inspect.button_pressed and main.state.coins == before,"inspect opens without buying")
	check(is_equal_approx(neighbor_y,neighbor.global_position.y),"neighboring buttons stay still")
	buy.grab_focus()
	buy.pressed.emit()
	buy.pressed.emit()
	await settle()
	check(main.state.coins < before and main.state.goods[gid]==1,"buy once")
	check(root.gui_get_focus_owner().get_meta("good_id","")==gid,"trade focus restored")
	check(action(stock,"inspect",gid).button_pressed,"details preserved")
	action(stock,"inspect",gid).button_pressed = false
	for other in ["tea","hangzhou-fan","sugar"]:
		var btn := action(stock,"buy",other)
		if btn:
			btn.pressed.emit()
			await settle()
	view._tabs.current_tab = 1
	await page("hold",view)
	var count: int = main.state.goods[gid]
	var coins: int = main.state.coins
	action(hold,"abandon",gid).pressed.emit()
	await settle()
	click(view._switch)
	await settle()
	check(view._tabs.current_tab == 1 and hold.columns==1,"switch within hold")
	check(view._armed_good==gid and main.state.coins==coins and main.state.goods[gid]==count,"switch never trades")
	click(view._switch)
	await settle()
	action(hold,"abandon",gid).pressed.emit()
	await settle()
	check(main.state.goods.get(gid,0)==count-1 and main.state.coins==coins,"abandon only after confirmation")
	action(hold,"sell").pressed.emit()
	await settle()
	check(main.state.coins>coins, "sell in gallery")
	UiScale.step = UiScale.Size.LARGE
	I18n.load_lang("en")
	root.content_scale_size = Vector2i(640,480)
	root.size = root.content_scale_size
	view.restyle()
	await page("hold-compact",view)
	view._tabs.current_tab = 0
	await page("compact",view)
	check(stock.columns==2, "compact grid")
	check(stock.get_parent().get_global_rect().encloses(action(stock,"buy").get_global_rect()), "first compact buy button fully visible")
	check(view._switch.text==I18n.t("ui.market.list"),"translated switch")
	check(stock.size.x<=stock.get_parent().size.x,"no horizontal overflow")
	var scroll := stock.get_parent() as ScrollContainer
	var target := stock.get_child(4) as Control
	var anchor: String = target.get_meta("good_id")
	scroll.scroll_vertical = roundi(target.position.y)
	await settle()
	click(view._switch)
	await settle()
	check(not view._gallery and scroll.get_global_rect().intersects(action(stock,"buy",anchor).get_global_rect()),"same goods visible in list")
	click(view._switch)
	await settle()
	check(view._gallery and scroll.get_global_rect().intersects(action(stock,"inspect",anchor).get_global_rect()),"same goods visible in gallery")
	var prefs := ConfigFile.new()
	prefs.load(UiScale.CFG)
	check(prefs.get_value("ui","market_gallery",false),"saved layout")
	var fresh := preload("res://game/screens/market_view.gd").new()
	fresh.setup(main.db, view.market)
	check(fresh._gallery, "a new market reads the saved preference")
	fresh.queue_free()
	# Both tabs change layout. The tab that was hidden should still show its
	# previous first visible good when the player returns to it.
	view._tabs.current_tab = 1
	await settle()
	click(view._switch)
	await settle()
	view._tabs.current_tab = 0
	await settle()
	check(scroll.get_global_rect().intersects(action(stock,"buy",anchor).get_global_rect()), "inactive tab keeps its goods")
	click(view._switch)
	await settle()
	# A stale button may still deliver a queued signal before queue_free.
	view._tabs.current_tab = 1
	await settle()
	var stale := action(hold,"abandon")
	var saved_goods: Dictionary = main.state.goods.duplicate()
	stale.pressed.emit()
	stale.pressed.emit()
	await settle()
	check(main.state.goods == saved_goods, "old abandon button cannot confirm its own request")
	var old_buy := action(stock, "buy")
	var empty_city: Dictionary = main.db.get_record("zayton").duplicate(true)
	empty_city.market.goods = []
	view.open(empty_city, main.state, main.state.jdn)
	var saved_coins: int = main.state.coins
	old_buy.pressed.emit()
	await settle()
	check(main.state.coins == saved_coins, "discarded row cannot buy from a new market")
	view._buy(main.db.get_record("ginger"))
	await settle()
	check(main.state.coins == saved_coins, "cannot buy an unlisted good")
	check(stock.columns == 1 and stock.get_child(0) is Label, "empty gallery uses full width")
	if DisplayServer.get_name() == "headless":
		for place in main.db.get_table("cities"):
			if not place.has("market"):
				continue
			view.open(place,main.state,main.state.jdn)
			for frame in 6:
				await process_frame
			check(root.get_visible_rect().grow(1).encloses(view.get_global_rect()), "compact market "+place.id)
			check(stock.size.x <= scroll.size.x and scroll.size.y >= 90,"compact gallery "+place.id)
	check(I18n.missing_keys().is_empty(),"clean translations")
	print("MARKET LAYOUT failures=",failures)
	quit(1 if failures else 0)
