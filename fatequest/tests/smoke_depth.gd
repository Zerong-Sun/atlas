extends "res://tests/smoke_street.gd"

const Visit = preload("res://core/city/story_visit.gd")
const Trail = preload("res://core/city/wayside.gd")


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	root.size = Vector2i(960,600)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	Motion.reduce_motion = true
	var locale := "en" if OS.get_environment("FQ_DEPTH_EN")=="1" else "zh"
	I18n.load_lang(locale)
	main._begin(Four.candidate(main.db,Rng.new("depth"),"east5"))
	await drain()
	await _enter_town()
	await test_street()
	main._street.back.pressed.emit()
	check(main._load("auto") and Trail.has(main.state,"bequeath"),"autosave after page")
	await frames()
	await test_milan()
	main._street.back.pressed.emit()
	check(main._load("auto") and Market.Freight.active(main.state).has("fitting_due"),"autosaved quote")
	await frames()
	await deliver()
	check(I18n.lang()==locale,"requested language survived reload")
	check(I18n.missing_keys().is_empty(),str(I18n.missing_keys()))
	print("DEPTH UI failures=",failures)
	quit(int(failures>0))


func test_street() -> void:
	var panel = main._street
	_press(panel.controls,"trail_tracks")
	var b := button(panel.controls,"work_action","trail_do_walk")
	if not b:
		return
	b.pressed.emit()
	b.pressed.emit()
	await frames()
	check(Trail.has(main.state,"ruts") and panel.instruction.text.length()>0,"found ramp")
	if not Trail.low(main.state.jdn):
		_press(panel.controls,"trail_do_wait")
	check(main.clock.date.jdn==main.state.jdn,"clock after waiting")
	_press(panel.controls,"trail_do_tell")
	_press(panel.controls,"street")
	_press(panel.controls,"place1")
	_press(panel.controls,"place0")
	_press(panel.controls,"trail_scout")
	await frames()
	var option: Button = panel.controls.get_child(0)
	check(option.text.length()>0 and option.get_meta("work_action","").begins_with("trail_do_"),"road offers")
	option.pressed.emit()
	_press(panel.controls,"street")
	_press(panel.controls,"trail_pass_on")
	_press(panel.controls,"trail_do_bequeath")
	check(Trail.Help.question(main.state)=="caiju","chose home")
	check(panel.panel.get_global_rect().end.x <= panel.get_viewport_rect().end.x+1,"fits width")


func test_milan() -> void:
	var s: WorldState = main.state
	s.city = "milan"
	s.coins = 30000
	s.cargo_slots = 5
	s.revealed["rt-milan-genoa"] = 1
	s.flags["field.work.coast1.proof"] = true
	s.once_fired["ev-voyage-coast1-2a"] = true
	var panel = main._street
	panel.explore(main.db,s,main.executor,"")
	for key in ["story_visit","visit_near","visit_far","visit_one","trial","ink"]:
		_press(panel.controls,key)
	await frames()
	check(I18n.t("depth.retry") in panel.instruction.text,"retry")
	check(I18n.t("depth.yes") in panel.speech.text,"preview")
	var day := s.jdn
	s.flags["field.trail.beans"] = true
	s.memory_days["field.trail.beans"] = s.days_elapsed - Trail.MARKET_DAY
	for key in ["hand","rethink","trial","tailor"]:
		_press(panel.controls,key)
	check(s.jdn==day,"cancel leaves time unchanged")
	check(panel.speech.text.contains(I18n.t("trail.miss_by") % 1),"warn of missed meeting before fitting")
	var confirm := button(panel.controls,"work_action","visit_fit")
	if confirm:
		await frames()
		panel.scroll.ensure_control_visible(confirm)
		await frames()
		check(panel.scroll.get_global_rect().has_point(confirm.get_global_rect().get_center()),"reachable confirm")
		click_at(confirm.get_global_rect().get_center())
		check(s.jdn==day+1,"pointer click commits the fitting")
		if is_instance_valid(confirm):
			confirm.pressed.emit()
	check(s.jdn==day+1 and s.goods.get("glass-bead",0)==1,"one sleeve")
	check(panel.title.text == I18n.t("ui.field.visit.coast1.fitted.title"),"receipt")


func deliver() -> void:
	var contract := Market.Freight.active(main.state)
	if contract.is_empty():
		check(false,"shipment survived")
		return
	var base: int = main.state.coins
	await ride("rt-milan-genoa","horse")
	var s: WorldState = main.state
	check(s.city=="genoa" and s.coins==base-500,"arrive by horse at quoted fare")
	if Market.Freight.active(s).is_empty():
		check(false,"intact test shipment")
		return
	main._open_market()
	await frames()
	var sale := button(main._market_view._freight,"trade_action","deliver")
	if sale == null:
		return
	var bid: Dictionary = main._market.proceeds(main.db.get_record(Visit.BEAD),main.db.get_record(s.city),s.jdn,s.seed,s.purchases[Visit.BEAD].band)
	var expected := maxi(bid.net,contract.net+Market.Freight.FITTING)
	var balance := s.coins
	sale.pressed.emit()
	sale.pressed.emit()
	await frames()
	check(s.coins==balance+expected and not s.goods.has(Visit.BEAD),"one delivery at best price")
	check(main._load("auto") and Market.Freight.active(main.state).is_empty(),"delivery saved")
	check(main.state.flags.has(Visit.key("coast1","accepted")),"clerk signed")
	print("CUFF ",I18n.lang()," days=",main.state.jdn-contract.issued," fare=500 payout=",expected)
