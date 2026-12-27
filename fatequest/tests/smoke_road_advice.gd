extends SceneTree

## Exercise the actual road list without starting a save or loading a player slot.
const Advice = preload("res://game/ui/road_advice.gd")
const MainScreen = preload("res://game/screens/main.gd")
const Confirm = preload("res://game/ui/travel_confirm.gd")
var failures := 0
var elapsed := 0.0

func _init() -> void:
	call_deferred("_run")

func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 30:
		printerr("ROAD_ADVICE watchdog")
		quit(1)
	return false

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", description)

func _run() -> void:
	var main := MainScreen.new()
	main.db.load_all()
	main.conditions = ConditionEvaluator.new(main.db)
	main.events = EventMachine.new(main.db, main.conditions, EffectExecutor.new())
	main.travel = Travel.new(main.db, EffectExecutor.new(), main.conditions)
	main._city_view = Control.new()
	main._panel = VBoxContainer.new()
	main._panel.size = Vector2(440, 720)
	root.add_child(main._panel)
	var card := Confirm.new()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	center.add_child(card)
	card.setup(main.db, main.travel)
	var route := main.db.get_record("rt-accon-damascus")
	UiScale.step = UiScale.Size.LARGE
	for locale in ["zh", "en"]:
		I18n.load_lang(locale)
		card.theme = Panels.ui_theme()
		main._panel.theme = Panels.ui_theme()
		var s := WorldState.new()
		s.city = route.from
		s.revealed[route.id] = 1
		s.character.archetype_id = "merchant"
		s.jdn = GameDate.from_gregorian(1291, 12, 31).jdn
		s.coins = 50
		s.life.stage = "dying"
		s.life.vitality = 9
		s.life.stage_since_jdn = s.jdn
		main.state = s
		main.clock = WorldClock.new(s.jdn)
		main._show_roads()
		await process_frame
		for frame in 5:
			await process_frame
		var summary := main._road_budget([route])
		check(summary.contains("11.5") and summary.contains("38"), "exact care gap and ledger wage")
		check(summary.contains(I18n.t("ui.road_advice.passable") % 0), "closed road")
		var care_index := -1
		var first_road := -1
		var found_gap := false
		for b in main._panel.get_children():
			if b is Button and b.text == I18n.t("ui.life.seek_care") % [12, 5]:
				check(b.disabled, "unaffordable care disabled")
				care_index = b.get_index()
			if b is Button and b.text.contains(I18n.t("city.damascus.name")):
				if first_road == -1:
					first_road = b.get_index()
				check(b.disabled and b.text.contains(I18n.t("ui.road_advice.opens") % [4, 92]), "next season across leap year")
				found_gap = found_gap or b.text.contains(I18n.t("ui.road_advice.short") % "0.5")
		check(main._panel.size.x <= 441, "route labels fit the narrow panel")
		check(found_gap and care_index >= 0 and first_road > care_index, "shortfall and early care")
		s.jdn = GameDate.from_gregorian(1292, 4, 1).jdn
		main.clock = WorldClock.new(s.jdn)
		s.coins = 1250
		check(main._road_budget([route]).contains(I18n.t("ui.road_advice.passable") % 1), "multiple modes count as one")
		var quote := main.travel.availability(route, s, 4, "foot")
		check(quote.ok, "route open")
		card.open(route, "foot", s.city, s, MainScreen.TREATMENT_COST)
		for frame in 5:
			await process_frame
		check(card._facts.text.contains("11.5") and card._facts.text.contains("0.5"), "fare balance and care gap")
		check(card._facts.text.contains(I18n.t("ui.road_advice.fatal")), "overdue warning")
		check(root.get_visible_rect().grow(1).encloses(card.get_global_rect()), "card fits viewport")
		check(card.get_global_rect().encloses(card._confirm.get_global_rect()), "button in card")
		check(card._scroll.size.y >= UiScale.body() * 2, "intro still readable")
		check(card._facts.get_global_rect().end.y <= card._scroll.get_global_rect().position.y, "no overlap")
		s.life.stage_since_jdn = s.jdn
		check(Advice.confirmation(s, quote, 1200).contains(I18n.t("ui.road_advice.critical")), "risk without certainty")
		var mild := main.travel.availability(route, s, 4, "caravan")
		check(not Advice.confirmation(s, mild, 1200).contains(I18n.t("ui.road_advice.critical")), "low-risk short journey")
		check(s.coins == 1250 and s.city == route.from and s.life.vitality == 9, "quotes have no side effects")
		s.life.stage = "stable"
		s.life.vitality = 100
		s.coins = quote.cost
		main._show_roads()
		card.open(route, "foot", s.city, s, MainScreen.TREATMENT_COST)
		for frame in 5:
			await process_frame
		check(card._facts.text.contains(I18n.t("ui.road_advice.after") % "0"), "fare exactly covered")
		check(not card._facts.text.contains(I18n.t("life.stage.dying")), "no stale warning on reopen")
		var enabled := 0
		for b in main._panel.get_children():
			if b is Button and b.text.contains(I18n.t("city.damascus.name")) and not b.disabled:
				enabled += 1
		check(enabled == 1, "only affordable mode enabled")
		var boat := main.db.get_record(Travel.Wayside.FERRY)
		s.city = "caiju"
		s.revealed[boat.id] = 1
		s.flags["field.trail.ruts"] = true
		s.goods["sugar"] = 1
		s.jdn += s.jdn % 2
		s.coins = 900
		main.clock = WorldClock.new(s.jdn)
		main._show_roads()
		var expected := I18n.t("ui.route_button_fmt") % [I18n.t("city.chinghianfu.name"),I18n.t("ferry.crossing"),1,"9"]
		var found := false
		for b in main._panel.get_children():
			if b.get_meta("route_id","")==boat.id:
				found = not b.disabled and b.text.begins_with(expected) and not b.text.contains("9.5") and not b.tooltip_text.contains("9.5")
		check(found,"actual low-water price on boarding button and tooltip")
		s.days_elapsed = Travel.Wayside.MARKET_DAY
		s.flags["field.trail.beans"] = true
		s.memory_days["field.trail.beans"] = 0
		card.open(boat,"ship",s.city,s,MainScreen.TREATMENT_COST)
		check(Advice.scenery(boat, main.db.get_record("ship")) == "river", "local ferry uses the river scene")
		check(MapArt.transit_scene({"kind":"river","band":"china","mode":"ship"}) == MapArt.tex("scene-region-con"), "river crossing before generic ship")
		check(MapArt.transit_scene({"kind":"land","band":"china"}) == MapArt.tex("scene-band-china-yamen"), "single landscape on land")
		check(card._intro.text.contains(I18n.t("trail.miss_by") % 1),"appointment expires during voyage")
		check(I18n.missing_keys().is_empty(), str(I18n.missing_keys()))
	main._panel.free()
	main._city_view.free()
	main.free()
	center.free()
	print("ROAD_ADVICE languages=2 failures=", failures)
	quit(1 if failures else 0)
