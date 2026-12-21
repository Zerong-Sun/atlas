extends SceneTree

const Port = preload("res://core/world/port_inquiry.gd")
const View = preload("res://game/ui/port_inquiry.gd")

class Page:
	var _bag := {"section":"port"}
	var state: WorldState
	var executor := EffectExecutor.new()
	var refreshes := 0

	func _note(list: VBoxContainer, text: String) -> void:
		var label := Label.new()
		label.text = text
		list.add_child(label)

	func _action(list: VBoxContainer, text: String, callback: Callable) -> Button:
		var button := Button.new()
		button.text = text
		button.pressed.connect(callback)
		list.add_child(button)
		return button

	func _field_changed(section: String) -> void:
		if section == "port":
			refreshes += 1


var db := ContentDb.new()
var executor := EffectExecutor.new()
var checks := 0
var failures := 0


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", why)


func fresh(role := "", year := 1292) -> WorldState:
	var s := WorldState.new()
	s.seed = "port-study"
	s.city = "zayton"
	s.character = {"archetype_id":role}
	s.jdn = GameDate.from_gregorian(year, 5, 1).jdn
	s.revealed["rt-fuju-zayton"] = 1
	return s


func reload_state(s: WorldState) -> WorldState:
	return SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state


func act(s: WorldState, actions: Array) -> void:
	for key in actions:
		check(Port.act(s, executor, key), s.city + " " + key)


func study() -> WorldState:
	var s := fresh()
	s.pursuit = {"kind":"free","id":""}
	var start := s.jdn
	check(not Port.act(s, executor, "porter"), "no back door")
	act(s, ["mark", "shop", "fuju", "seller"])
	check(not Port.act(s, executor, "pay") and s.coins == 0, "no overdraft")
	act(s, ["wait"])
	check(s.jdn == start + 2 and s.coins == 0, "no skills or money")
	check(not Port.act(s, executor, "review"), "missing evidence")
	s = reload_state(s)
	act(s, ["mat", "unknown", "unset", "review", "zayton", "dehua", "unknown"])
	check(Port.choice(s, Port.ORIGINS) == "unknown" and Port.choice(s, Port.LOADINGS) == "zayton", "two independent columns")
	check(Port.seen(s, "revised") and s.notebook.filter(func(n): return n.id == "port.revised").size() == 1, "one revision record")
	check(not Port.act(s, executor, "review") and not Port.act(s, executor, "wait"), "no repeats")
	check(s.once_fired.is_empty() and s.pursuit.kind == "free", "independent port story")
	check(not View.context_key(s, "ev-zayton-harbour", true).is_empty(), "conditional coda")
	check(View.context_key(s, "ev-voyage-east6-1", true).is_empty(), "no other story")
	return reload_state(s)


func shortcuts() -> bool:
	var methods := {"merchant":"ledger","polo":"ledger","translator":"interpret","cartographer":"chart"}
	for role in methods:
		var s := fresh(role)
		var start := s.jdn
		var method: String = methods[role]
		act(s, ["mark","mat",method,"seller","unknown","zayton","review"])
		check(s.jdn == start and s.coins == 0 and Port.choice(s, Port.METHODS) == method, "profession " + role)
	var s := fresh()
	act(s, ["mark"])
	for key in Port.METHODS:
		check(Port.can(s, key) == (key == "wait"), "ordinary access " + key)
	var paid := s.duplicate_state()
	paid.coins = Port.FEE
	act(paid, ["pay"])
	check(paid.coins == 0 and paid.jdn == s.jdn and not Port.can(paid,"wait"), "hire relief")
	var market := Market.new(db)
	var city := db.get_record(s.city)
	var good := db.get_record("dehua-porcelain")
	var trader := s.duplicate_state()
	trader.coins = 20000
	check(market.can_buy(good, city, trader, trader.jdn).ok, "porcelain in trade")
	executor.execute(trader, market.buy_effects(good, city, trader.jdn, trader.seed))
	act(trader, ["sample"])
	check(trader.goods[good.id] == 1, "sample retained")
	var crew := s.duplicate_state()
	executor.execute(crew, [{"op":"recruit","value":"guide","reason":"test"}])
	crew.retainers[0].present = false
	check(not Port.can(crew,"crew"), "absent retainer")
	crew.retainers[0].present = true
	act(crew, ["crew"])
	var trusted := s.duplicate_state()
	trusted.city_reputation["zayton"] = 2
	act(trusted, ["trust"])
	var player := s.duplicate_state()
	executor.execute(player, [{"op":"field_note", "id":"port.crate", "reason":"test"}])
	act(player, ["crate_help"])
	check(not Port.can(s, "cups"), "no unlearned cast")
	var outcomes := {}
	for i in 64:
		var oracle := s.duplicate_state()
		oracle.seed = "port-cups-" + str(i)
		oracle.learned_divinations.append("jiaobei")
		act(oracle, ["cups"])
		for key in Port.OMENS:
			if Port.seen(oracle, key):
				outcomes[key] = true
				check(oracle.jdn - s.jdn == int(key == "laugh"), "cast cost " + key)
		check(not Port.can(oracle,"cups") and not Port.seen(oracle,"porter"), "omen cannot replace evidence")
		if outcomes.size() == 3:
			break
	check(outcomes.size() == 3, "all three casts")
	var across := fresh("", 1278)
	act(across, ["mark", "song"])
	check(not Port.can(across, "yuan"), "no future civic date")
	executor.execute(across, [{"op":"days", "value":366, "reason":"test"}])
	across = reload_state(across)
	act(across, ["yuan"])
	check(Port.seen(across,"song") and Port.seen(across,"yuan"), "old copy remains after crossing years")
	for year in [1253, 1292, 1325, 1405]:
		var prior := fresh("", year)
		act(prior, ["mark", "song" if year < 1279 else "yuan", "workshop"])
		check(not Port.can(prior, "yuan") and not Port.can(prior, "song"), "date gate " + str(year))
	return true


func move(s: WorldState) -> void:
	var road := db.get_record("rt-fuju-zayton")
	var trip := Travel.new(db, executor).depart(road, "caravan", s, Rng.new(s.seed))
	check(trip.ok and not Port.available(s), "no inquiry during trip")
	s.pending_events.clear()
	executor.execute(s, [{"op":"end_journey","value":true,"reason":"test"}])


func letters() -> bool:
	var s := study()
	var no := s.duplicate_state()
	act(no, ["decline"])
	check(not Port.can(reload_state(no), "post"), "final refusal")
	var island := s.duplicate_state()
	island.city = "kilwa"
	act(island, ["island"])
	check(not Port.can(island,"reunion"), "unrelated island")
	s.coins = 10000
	act(s, ["post"])
	s = reload_state(s)
	check(Port.letter_age(s) == 0 and not Port.can(s, "answer"), "post once in Zayton")
	move(s)
	check(s.city == "fuju", "travel to Fuzhou")
	act(s, ["names","wrong"])
	check(not Port.can(s,"answer") and not Port.can(s,"late"), "namesake and early arrival")
	var missing := s.duplicate_state()
	missing.notebook.clear()
	check(Port.letter_age(missing) == Port.letter_age(s), "reading archive does not control delivery")
	missing.memory_days.clear()
	for bad in [null, -1, missing.days_elapsed + 1, 0.5, "yesterday"]:
		missing.memory_days["field.port.post"] = bad
		check(Port.letter_age(missing) < 0, "bad delivery date")
	check(not Port.can(missing, "answer"), "no date, no early reward")
	act(missing, ["repost"])
	check(Port.letter_age(reload_state(missing)) == 0, "reissue missing date")
	for delay in [12, 30, 31]:
		var branch := s.duplicate_state()
		executor.execute(branch, [{"op":"days","value":delay - Port.letter_age(branch),"reason":"test"}])
		branch = reload_state(branch)
		check(Port.can(branch, "answer") == (delay <= 30), "arrival window " + str(delay))
		act(branch, ["answer" if delay <= 30 else "late"])
		check(not Port.can(branch, "reunion"), "must return")
		move(branch)
		act(branch, ["reunion"])
		branch = reload_state(branch)
		check(branch.reputation("city", "zayton") == 1 and not Port.act(branch, executor, "reunion"), "single reward")
	return true


func ports() -> bool:
	var years := {1253:"old_port", 1292:"old_port", 1300:"crossing", 1325:"new_port", 1405:"new_port"}
	for year in years:
		var s := fresh("", year)
		s.city = "ormus"
		var key := View.context_key(s, "ev-ormus-entry", false)
		check(key == "ui.port.context." + years[year] and I18n.has(key), "Hormuz " + str(year))
		check(View.context_key(s, "ev-ormus-entry", true).is_empty(), "single observation")
	for year in [1253, 1292, 1325, 1405]:
		var s := fresh("", year)
		act(s, ["mark", "wait", "memory"])
		check(not Port.can(s, "date_office"), "needs both witnesses")
		act(s, ["song" if year < 1279 else "yuan", "date_receipt"])
		s = reload_state(s)
		act(s, ["date_office"])
		check(not Port.can(s, "date_receipt") and not Port.can(s, "date_office"), "dated only once")
	var ordinary := fresh()
	check(View.context_key(ordinary, "ev-kilwa-entry", false).is_empty(), "no reference to unread cargo sheet")
	for town in ["zayton","fuju","aden"]:
		ordinary.city = town
		check(I18n.has(View.context_key(ordinary, "ev-" + town + "-entry", false)), "port " + town)
	return true


func ui() -> bool:
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		check(ports(), "local dates " + lang)
		var page := Page.new()
		page.state = fresh("merchant")
		page.state.coins = 500
		page.executor.execute(page.state, [{"op":"field_note", "id":"port.crate", "reason":"test"}])
		for action in ["mark","mat","ledger","seller","unknown","zayton","review","post"]:
			var list := VBoxContainer.new()
			root.add_child(list)
			View.add(page, list)
			if action == "mat":
				check(list.get_children().any(func(child): return child.get_meta("port_action", "") == "crate_help"),
					"warehouse clue offers a shortcut")
			var old := page.refreshes
			for child in list.get_children():
				if child.get_meta("port_action","") == action:
					child.pressed.emit()
					break
			check(page.refreshes == old + 1, "button " + lang + " " + action)
			list.free()
		check(I18n.missing_keys().is_empty() and I18n.untranslated_keys().is_empty(), "translations " + lang + str(I18n.missing_keys()))
	return true


func _init() -> void:
	call_deferred("run")


func run() -> void:
	db.load_all()
	DivinationBootstrap.register_all()
	DivinationData.bind(db)
	for test in ["shortcuts", "letters", "ui"]:
		check(call(test) == true, "completed " + test)
	print("PORT_INQUIRY checks=", checks, " failures=", failures)
	quit(int(failures > 0))
