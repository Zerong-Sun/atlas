extends "res://tests/smoke_folio.gd"

func plate(id: String) -> void:
	await settle()
	if DisplayServer.get_name() != "headless":
		await capture(id)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	phase = "map"
	root.size = Vector2i(1280,720)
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
	main.state.revealed.clear()
	main.state.unlocked_routes.clear()
	main._refresh_hud()
	main._open_city()
	main._close_city()
	var map = main._map
	map.reset_local_view()
	await plate("coast")
	check(map._town_hits.has("zayton"),"current port has art")
	check(not map._town_hits.has("fuju"),"unheard city hidden")
	check(not map._label_hits.any(func(h): return h.id == "fuju"),"no unknown labels")
	var box: Rect2 = map._town_hits.zayton
	map._pick(map.to_map(box.get_center()))
	check(main._city_detail_layer.visible,"clicking the rooftop opens the card")
	key(KEY_ESCAPE)
	var card = main._city_detail_card
	for lang in ["en","zh"]:
		I18n.load_lang(lang)
		for city in main.db.cities():
			var heard: String = card._local_notes(city,2)
			check(not heard.is_empty() and not heard.contains(I18n.t("ui.city.intro_unknown")),lang+" heard "+city.id)
			var notes: String = card._local_notes(city,3)
			check(not notes.is_empty(),lang+" visited "+city.id)
			check(not notes.contains(I18n.t("ui.city.intro_unknown")),lang+" notes "+city.id)
			check(card._local_notes(city,1) == I18n.t("ui.map.rumour"),"unknown customs "+city.id)
		check(I18n.missing_keys().is_empty(),"translated customs in "+lang)
	var unique := {}
	for city in main.db.cities():
		var texture: AtlasTexture = map.Atlas.town(city.id)
		check(texture!=null and not unique.has(texture.region),city.id)
		unique[texture.region] = true
		main.state.revealed[city.id] = 3
	for route in main.db.get_table("routes"):
		var trace: PackedVector2Array = map._passages[route.from+">"+route.to]
		check(trace[0]==map._city_pos[route.from] and trace[-1]==map._city_pos[route.to],route.id)
		if route.get("reverse",false):
			var reverse: PackedVector2Array = trace.duplicate()
			reverse.reverse()
			check(map._passages[route.to+">"+route.from] == reverse, "reverse "+route.id)
		if route.from == "zayton" or route.to == "zayton":
			main.state.revealed[route.id] = 2
	main._refresh_hud()
	main._show_roads()
	await plate("ports")
	var button: Button
	for c in main._panel.get_children():
		if c is Button and c.text.contains(I18n.t("transport.ship.name")) and not c.is_queued_for_deletion():
			button = c
			break
	check(button != null,"ship route listed")
	if button:
		button.mouse_entered.emit()
	check(map._preview_key == "zayton>chamba","hover follows available road")
	await plate("crossing")
	check(not main.state.revealed.has("rt-chamba-fuju"),"no implicit second passage")
	main._on_city_clicked(main.db.get_record("chamba"))
	check(card._plans.get_child_count() == 2,"only the direct passage is known")
	key(KEY_ESCAPE)
	main.state.revealed["rt-chamba-fuju"] = 1
	main._refresh_hud()
	main._on_city_clicked(main.db.get_record("chamba"))
	await page("detour",card)
	var via: Button
	for item in card._plans.get_children():
		if item.get_meta("first_stop","") == "fuju":
			via = item
	check(via != null, "known transfer via Fuzhou")
	if via:
		var coins: int = main.state.coins
		via.pressed.emit()
		check(main._travel_confirm_layer.visible and main._travel_confirm._route.id=="rt-fuju-zayton", "review first leg only")
		check(coins==main.state.coins and main.state.city=="zayton" and main.state.active_journey.is_empty(),"preview free of side effects")
		key(KEY_ESCAPE)
	main._on_depart(main.db.get_record("rt-chamba-zayton"), "ship")
	await page("passage",main._travel_confirm)
	key(KEY_ESCAPE)
	map.clear_preview()
	for place in ["venice","samarcanda","melibar","kinsay"]:
		main.state.city = place
		main._refresh_hud()
		main._show_roads()
		map.reset_local_view()
		await plate(place)
	map.set_zoom(1,main._map_centre(),false)
	await plate("world")
	map.set_zoom(5,main._map_centre(),false)
	map.center_at(Vector2(82,34))
	await plate("himalaya")
	map.set_zoom(7.5,main._map_centre(),false)
	map.center_at(Vector2(108,53))
	await plate("baikal")
	map.center_at(Vector2(24,22))
	await plate("desert")
	map.set_zoom(12,main._map_centre(),false)
	map.center_on("kinsay")
	await plate("canal")
	main._on_city_clicked(main.db.get_record("zayton"))
	await page("port-leaf",main._city_detail_card)
	key(KEY_ESCAPE)
	I18n.load_lang("en")
	root.content_scale_size = Vector2i(960,640)
	root.size = Vector2i(960,640)
	main._restyle_all()
	map.reset_local_view()
	await plate("compact")
	main.state.city = "zayton"
	main._refresh_hud()
	main._open_city()
	await plate("town")
	main._close_city()
	await settle()
	Motion.reduce_motion = false
	main._perform_depart(main.db.get_record("rt-chamba-zayton"),"ship")
	if main._transit_tween != null and main._transit_tween.is_running():
		main._transit_tween.pause()
		main._set_transit_day(.53)
	check(main._transit_chart.visible and main._transit_chart._progress > 0,"live transit on inset")
	check(main._transit_layer.get_index() > main._panel_wrap.get_index()
		and main._dialog_layer.get_index() > main._transit_layer.get_index(),"travel overlays docks below stories")
	# The story event normally covers the travelling plate until dismissed.
	main._dialog_layer.hide()
	await plate("transit")
	print("ATLAS failures ",failures)
	quit(1 if failures else 0)
