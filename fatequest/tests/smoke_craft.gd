extends SceneTree
const Four = preload("res://core/character/first_four.gd")
const Book = preload("res://core/world/travelogue.gd")
var main
var desk
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool,description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",description)

func frame(tag := "") -> void:
	for i in 4: await process_frame
	if not tag.is_empty() and OS.get_environment("CRAFT_CAPTURE") != "":
		await create_timer(.48).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("CRAFT_CAPTURE")+"/"+tag+".png")
	if desk.layer.visible:
		var view := root.get_visible_rect().size
		check(desk.panel.size.x<=view.x and desk.panel.size.y<=view.y,"fit "+tag+str(view)+str(desk.panel.size))

func press(id: String) -> void:
	for node in desk.list.find_children("*","Button",true,false):
		if node.text == I18n.t("craft."+id) and not node.disabled:
			node.pressed.emit()
			return
	check(false,"missing "+id)

func get_tree_timeout() -> void:
	create_timer(50).timeout.connect(func():
		printerr("FAIL workshop timeout")
		quit(1))

func run() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._begin(Four.candidate(main.db,Rng.new("commission"),"east5"))
	get_tree_timeout()
	desk = main._craft
	await frame()
	main._hide_transit()
	main._dialog_layer.hide()
	var s: WorldState = main.state
	check(main.events.choose(main.events.site("ev-voyage-east5-1",s),1,s,main.rng).resolved,"opening")
	main._open_city()
	await frame("workcity")
	check(main._city_view.craft_button.visible,"discoverable job")
	main._city_view.craft_button.pressed.emit()
	await frame("workchart")
	check(main._top_modal()==desk.layer,"active workshop")
	var turns: int = desk.q.turns
	for i in 4-turns: press("rotate")
	press("dir."+str((desk.q.direction+1)%8))
	check(desk.work.direction==-1,"wrong bearing")
	press("dir."+str(desk.q.direction))
	await frame("workpins")
	var sheet: Control = desk.sheet
	for i in [2,0,1,2]:
		var pos: Vector2 = sheet.get_global_transform_with_canvas() * sheet._points()[i]
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		root.push_input(motion,true)
		for down in [true,false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = down
			mouse.position = pos
			root.push_input(mouse,true)
		if i == 2 and desk.work.pins.is_empty():
			check(sheet.pins==0,"out of order pins refused")
	check(desk.work.pins==[0,1,2],"actual pointer path")
	if desk.work.pins.size()!=3:
		quit(1)
		return
	await frame("workfee")
	var button: Button = desk.list.get_child(-2)
	var before: int = main.state.coins
	button.pressed.emit()
	button.pressed.emit()
	check(main.state.coins==before+150,"share only once")
	desk.close()
	var trip: Dictionary = main.travel.depart(main.db.get_record(Travel.Wayside.FERRY),"ship",s,main.rng)
	check(trip.ok,"depart")
	main.executor.execute(s,[{"op":"end_journey","reason":"fixture"}])
	s.pending_events.clear()
	main._open_city()
	main._city_view.craft_button.pressed.emit()
	await frame("workmeet")
	press("ticket")
	check(Travel.Craft.credit(s),"use promised passage")
	desk.close()
	var merchant := s.duplicate_state()
	for path in ["2b","3b","4b","5bd"]:
		var id: String = "ev-voyage-east5-"+path
		var dest: String = main.db.get_record(id).when.cities[0]
		if dest != s.city:
			var links: Array = main.travel.routes_from(s.city).filter(func(r): return main.travel.other_end(r,s.city)==dest)
			var mode := "camel" if path=="3b" else "riverboat"
			var price: int = main.travel.fare(links[0],mode,s)
			if path=="3b": check(price==150,"three silver off camel fare")
			var paid: Dictionary = main.travel.depart(links[0],mode,s,main.rng)
			check(paid.ok and paid.cost==price,id+" departure")
			main.executor.execute(s,[{"op":"end_journey","reason":"fixture"}])
			s.pending_events.clear()
		check(main.events.choose(main.events.site(id,s),2 if path=="2b" else int(path=="4b"),s,main.rng).resolved,id)
	main._open_city()
	desk.open_book()
	await frame("workbook")
	press("tab.1")
	await frame("workpeople")
	press("tab.2")
	await frame("workchoices")
	var marks: Array = desk.list.find_children("*","Button",true,false).filter(func(b): return b.has_meta("regret"))
	marks[0].pressed.emit()
	press("tab.3")
	await frame("workregrets")
	var filename := "user://travel-test.html"
	if OS.get_environment("CRAFT_CAPTURE") != "":
		filename = OS.get_environment("CRAFT_CAPTURE")+"/sample.html"
	press("tab.0")
	press("save")
	await frame()
	var dialog: FileDialog = desk.layer.find_children("*","FileDialog",true,false).back()
	check(dialog.visible and dialog.current_file.ends_with(".html"),"save dialog")
	dialog.hide()
	dialog.file_selected.emit(filename.trim_suffix(".html"))
	await frame()
	check(FileAccess.file_exists(filename),"export with implicit suffix")
	var copy := FileAccess.get_file_as_string(filename)
	check(copy.contains("童九") and copy.contains("遗憾") and copy.contains("<svg") and copy.contains("苏州"),"readable history")
	check(desk.book.regrets.size()==1,"player annotation")
	check(copy.contains(I18n.t(desk.book.choices.back().followup)),"personal ending exported")
	const Printer = preload("res://game/ui/travelogue_print.gd")
	check(not Printer.write_copy("user://travel-test.txt","invalid"),"only HTML files")
	check(desk.save_copy(filename) and FileAccess.get_file_as_string(filename)==copy,"existing copy replaced")
	desk.close()
	main.state = merchant
	merchant.character.archetype_id = "merchant"
	main._open_city()
	main._city_view.craft_button.pressed.emit()
	await frame()
	desk._choose_lot()
	check(desk.work.selected==-1,"reject unbalanced parcel")
	press("more_weight")
	press("more_weight")
	for i in 3: desk._inspect(i)
	desk._inspect(desk.q.sound)
	await frame("workgoods")
	press("confirm_lot")
	await frame("workbid")
	var price: int = desk.q.ask-desk.q.limit
	desk._offer(desk.q.limit)
	desk.list.get_child(-3).pressed.emit()
	desk.open_book()
	var trade: Dictionary = desk.book.choices.back()
	check(trade.row.get("deal")==price and desk._entry_text(trade).contains(Panels.money(price)),"merchant price in book")
	desk.close()
	main.state = s
	root.content_scale_size = Vector2i(960,640)
	root.size = Vector2i(960,640)
	UiScale.step = UiScale.Size.LARGE
	I18n.load_lang("en")
	main._restyle_all()
	desk.open_book(Book.chapters(s).back())
	await frame("worken")
	check(desk.close_button.text=="Close","translated close after switching language")
	for i in 4:
		desk._turn(i)
		await frame()
	desk.close()
	s.character.archetype_id = "healer"
	desk.open_job()
	await frame("workorder")
	desk._place(1)
	check(desk.work.order.is_empty(),"order matters")
	for i in 3: desk._place(i)
	await frame()
	check(I18n.missing_keys().is_empty(),str(I18n.missing_keys()))
	print("CRAFT UI failures=",failures)
	quit(int(failures>0))
