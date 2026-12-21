extends SceneTree

const Trades = preload("res://core/character/trade_stories.gd")
const Main = preload("res://game/screens/main.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var events := EventMachine.new(db, ConditionEvaluator.new(db), executor)
var rng := Rng.new("contracts")
var failures := 0
var checks := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", message)

func _init() -> void:
	call_deferred("_run")

func _case(role: String, branch: int, settle: int) -> bool:
	var s := WorldState.new()
	s.seed = "trade"
	s.city = "tauris"
	s.jdn = GameDate.from_gregorian(1292, 6, 1).jdn
	s.character = {"archetype_id": role}
	var start := Trades.offer(s)
	check(start.title == "trade." + role + ".open.title", role)
	s.character.archetype_id = "none"
	check(not events.choose(start, branch, s, rng).resolved, "other role blocked")
	s.character.archetype_id = role
	check(events.choose(start, branch, s, rng).resolved, "open")
	check(s.coins == [400,100][branch] and s.days_elapsed == branch + 1, "advance")
	check(Trades.offer(s).is_empty() and not events.choose(start, branch, s, rng).resolved, "no double pay")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	executor.execute(s, [{"op":"goto","value":"baldacum","reason":"test"}])
	var follow := Trades.offer(s)
	check(events.prior_response(follow, s) == start.choices[branch].resultText, role + " recall")
	check(MapArt.event_portrait(follow, "") is AtlasTexture, role + " object")
	check(follow.title == "trade." + role + [".cash.title",".share.title"][branch], "terms carried")
	if branch == 1 and settle == 0:
		check(_exchange(s.duplicate_state(), follow, role), "exchange " + role)
	check(events.choose(follow, settle, s, rng).resolved, "settle")
	check(s.coins == ([600,900][branch] if settle == 0 else [400,100][branch]), "balance")
	check(s.reputation("city",s.city) == settle * 2, "local credit")
	var work := Trades.offer(s)
	var quote: Array = Trades.TERMS[role]
	check(work.choices[1].fee == quote[1] + settle * 100 + (200 if role == "scribe" and settle == 1 else 0), "rate")
	if branch == 0 and settle == 0:
		var skilled := s.duplicate_state()
		match role:
			"polo": skilled.goods["dates"] = 1
			"merchant": skilled.best_trade = {"profit": 100}
			"steppe": skilled.retainers.append({"id":"guide"})
			"translator": skilled.languages.assign(["arabic", "turkic", "persian"])
			"scribe": skilled.city_reputation[s.city] = 2
			"healer": skilled.days_elapsed = 90
			"cartographer": skilled.journey_legs.resize(4)
			"battuta": skilled.visited.assign(["tauris","baldacum","ormus","kinsay"])
			"pilgrim-scholar": skilled.learned_divinations.append("iching")
		var offer := Trades.offer(skilled)
		check(offer.choices[1].fee == quote[1] + 200, role + " premium")
		check(not events.choose(work, 1, skilled, rng).resolved, "stale terms rejected")
		check(events.choose(offer, 1, skilled, rng).resolved and skilled.coins == s.coins + quote[1] + 200, "premium paid")
	for ev in [start, follow, work]:
		check(I18n.has(ev.title) and I18n.has(ev.body), ev.id)
		for choice in ev.choices:
			check(I18n.has(choice.label) and I18n.has(choice.resultText), choice.label)
	var coins := s.coins
	var day := s.jdn
	check(events.choose(work, branch, s, rng).resolved, "contract")
	check(s.coins == coins + work.choices[branch].fee and s.jdn == day + (1 if branch == 0 else quote[2]), "fee and duration")
	check(Trades.offer(s).is_empty(), "one per city")
	executor.execute(s, [{"op":"goto","value":"tauris","reason":"test"}])
	check(not Trades.offer(s).is_empty(), "fresh city contract")
	executor.execute(s, [{"op":"goto","value":"baldacum","reason":"test"}])
	check(Trades.offer(s).is_empty(), "return cannot refresh")
	return true

func _exchange(s: WorldState, follow: Dictionary, role: String) -> bool:
	check(events.choose(follow, 2, s, rng).resolved and s.coins == 100, "barter instead of silver")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	check(s.flags.has("trade.skill." + role) and not s.flags.has("trade.network"), role)
	var travel := Travel.new(db, executor)
	var base := s.duplicate_state()
	base.flags.erase("trade.skill." + role)
	match role:
		"polo": return s.cargo_slots == 5
		"translator": return "arabic" in s.languages and s.fate.rapport == 17
		"steppe":
			return travel.cargo_capacity(s, {}, {"kind":"land"}) == 6 and travel.cargo_capacity(s, {}, {"kind":"sea"}) == 4
		"scribe", "battuta", "pilgrim-scholar":
			var jobs := {"scribe":"copying", "battuta":"inn", "pilgrim-scholar":"teaching"}
			var work := preload("res://core/city/city_life.gd")
			return work.work_quote(s, jobs[role], 1).income - work.work_quote(base, jobs[role], 1).income == (2000 if role == "battuta" else 600)
		"healer":
			for sample in [s, base]:
				executor.execute(sample, Mortality.exposure_effects(sample, 35, 1, [], Rng.new("health"), "test"))
			return s.life.vitality == base.life.vitality + 2
		"merchant":
			var market := Market.new(db)
			var spoiled := []
			for sample in [s, base]:
				sample.goods["dates"] = 500
				var losses := market.travel_losses(sample, {"id":"sample"}, 120, Rng.new("dates"))
				spoiled.append(losses.filter(func(effect): return effect.reason == "spoiled-on-the-road").size())
			return spoiled[0] > 0 and spoiled[0] < spoiled[1]
		"cartographer":
			var route := db.get_record("rt-tauris-baldacum")
			s.revealed[route.id] = 1
			s.coins = 100000
			s.city = "tauris"
			var trip := travel.depart(route, "foot", s, rng)
			if not trip.ok: return false
			for road in travel.routes_from("baldacum"):
				var neighbor := travel.other_end(road, "baldacum")
				if neighbor != "tauris" and s.revealed.has(neighbor): return true
	return false

func _run() -> void:
	db.load_all()
	for lang in ["en","zh"]:
		I18n.load_lang(lang)
		for role in db.get_table("archetypes"):
			for branch in 2:
				for settle in 2:
					check(_case(role.id, branch, settle), role.id)
	check(await _scene(), "scene completed")
	print("TRADE_STORIES checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func _scene() -> bool:
	var main := Main.new()
	root.add_child(main)
	await process_frame
	main._begin(main.db.get_record("scribe"))
	await process_frame
	for page in 20:
		if not main._dialog_layer.visible:
			break
		var next: Button = main._dialog._choices.get_child(0)
		next.pressed.emit()
		await process_frame
	main._open_city()
	await process_frame
	var offer := Trades.offer(main.state)
	var card: Button
	for item in main._city_view._figures.get_children():
		if item.get_meta("event_id", "") == offer.id:
			card = item
			break
	check(card != null and card.is_visible_in_tree(), "visible contract")
	if card == null:
		main.queue_free()
		return false
	card.pressed.emit()
	await process_frame
	check(main._dialog_layer.visible and main._dialog._event == offer, "site opens")
	var share: Button = main._dialog._choices.get_child(1)
	var before := main.state.coins
	share.pressed.emit()
	await process_frame
	check(main.state.coins == before + 100, "advance applied")
	check(main._load("auto"), "restore")
	check(main._dialog._result_key == offer.choices[1].resultText and main.state.coins == before + 100, "response restored once")
	main._on_event_dismissed()
	main.state.city = "tauris" if main.state.city != "tauris" else "baldacum"
	var follow := Trades.offer(main.state)
	main._show_event(follow)
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		main._dialog.restyle()
		var expected := I18n.t(offer.choices[1].resultText).get_slice("\n\n", 0)
		check(main._dialog._body.text.contains(expected), lang + " recalled promise")
		check(main._dialog._portrait.texture is AtlasTexture, lang + " trade object on screen")
	main._show_event(main.db.get_record("ev-voyage-east1-1"))
	check(main._dialog._previous_response.is_empty(), "no memory leaking into another story")
	main.queue_free()
	await process_frame
	return true
