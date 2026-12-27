extends SceneTree

const Plan = preload("res://core/city/passage_plan.gd")
const Games = preload("res://core/minigames/city_games.gd")
const Logbook = preload("res://core/world/voyage_log.gd")
var executor := EffectExecutor.new()
var db := ContentDb.new()
var travel := Travel.new(db, executor)
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ", what)
		failures += 1


func fresh() -> WorldState:
	var s := WorldState.new()
	s.city = "accon"
	s.seed = "passage"
	s.start_city = "accon"
	s.jdn = GameDate.from_gregorian(1291, 12, 31).jdn
	s.revealed["rt-accon-damascus"] = 1
	return s


func preparation() -> void:
	var road := db.get_record("rt-accon-damascus")
	for role in ["", "merchant"]:
		var s := fresh()
		s.character.archetype_id = role
		var days := travel.preparation_days(road, s)
		var fare := travel.usable_fare(road, s)
		var earn := CityLife.days_to_earn(s, fare)
		check(days == 92 and earn > 0 and earn < days, "shortfall + leap year " + role)
		var work := Plan.quote(s, db, days)
		var shift := Plan.quote(s, db, earn)
		var wait := Plan.quote(s, db, days, true)
		var team := Plan.quote(s, db, (fare * 30 + CityLife.TEAM_PAY - 1) / CityLife.TEAM_PAY, false, true)
		check(shift.balance >= fare and shift.balance < work.balance and team.balance >= fare, "alternative fares")
		print("PASSAGE ",role," days=",days," fare=",fare," earn=",earn," crew=",team.days," work=",work.balance," wait=",wait.balance)
		check(Plan.commit(s, db, executor, wait) and s.coins == 0 and CityLife.work_history(s).is_empty(), "no forced work")
		check(not Plan.commit(s, db, executor, work), "no stale shift")
		s = fresh()
		s.character.archetype_id = role
		check(Plan.commit(s, db, executor, work) and s.coins == work.balance, "exact income")
		check(not Plan.commit(s, db, executor, work), "double click")
		var saved: WorldState = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
		check(travel.depart(road, "foot", saved, Rng.new("passage")).ok, "actual ticket")
	for change in ["health", "pay", "party", "event", "funds"]:
		var s := fresh()
		var plan := Plan.quote(s, db, 5)
		match change:
			"health": s.life.vitality = 21
			"pay": s.character.archetype_id = "scribe"
			"party": s.retainers.append({"id":"other"})
			"event": s.pending_events.append("ev-zayton-entry")
			"funds": s.coins += 1
		check(not Plan.commit(s, db, executor, plan) and s.jdn == plan.start, "pause on " + change)
	var s := fresh()
	db.by_id["annual-fixture"] = {"yearly":[{"year":1292, "deltas":{"company":2}}]}
	s.retainers = [{"id":"annual-fixture", "mood":11}]
	var first := Plan.quote(s, db, 92)
	check(first.days == 1 and Plan.commit(s, db, executor, first), "stop on annual companion change")
	check(s.retainers[0].mood == 13 and not Plan.commit(s, db, executor, first), "annual change once")
	s = fresh()
	s.city_life.debt = {"due_jdn":s.jdn + 3}
	check(Plan.quote(s, db, 4).days == 3, "stop when loan falls due")
	s.city_life.debt = {}
	s.city = "fuju"
	s.flags["field.port.post"] = true
	s.memory_days["field.port.post"] = 0
	s.days_elapsed = 10
	check(Plan.quote(s, db, 30).days == 2, "stop when letter arrives")
	s.coins = EffectExecutor.COIN_MAX
	check(Plan.quote(s, db, 1).is_empty(), "no phantom wages above purse cap")
	check(not Plan.quote(s, db, 1, true).is_empty(), "waiting still possible")


func discoveries() -> void:
	var s := fresh()
	s.city = "zayton"
	for i in 2:
		var table := Games.new()
		check(table.start_job(s, 0), "start echo")
		table.trial.status = "won"
		check(table.settle(s, executor) and (table.discovery != "") == (i == 0), "echo paid once")
		var dice := Games.new()
		check(dice.start(s, "practice"), "no wager")
		for turn in 6:
			dice.dice.play(0, turn % 3, false)
		dice.dice.fleet = [[2,3],[4,5],[5,6]]
		dice.dice.rival = [[6,6],[6,6],[6,6]]
		check(dice.settle(s, executor) and dice.result == 1, "friendly captain")
	check(s.flags.has("field.journey.sailing") and s.flags.has("field.journey.echo") and s.notebook.size() == 2 and s.coins == Games.WAGES[0], "one receipt per fact")
	for id in ["", "port.", "other.fake", "port...mat", "east./note"]:
		check(not executor.execute(s, [{"op":"field_note", "id":id, "reason":"test"}]).rejected.is_empty(), "bad fact " + id)
	var saved: WorldState = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	check(saved.notebook == s.notebook, "saved facts")


func early_arrivals() -> void:
	var towns := {}
	var sources := 0
	for town in db.get_table("cities"):
		var s := fresh()
		s.city = town.id
		var openings := Logbook.local_leads(s, db)
		towns[openings.size()] = towns.get(openings.size(), 0) + 1
		for first in openings:
			var item := db.get_record(first)
			for source in ["person", "record"]:
				var visitor := s.duplicate_state()
				check(Logbook.investigate(visitor, travel, first, source), town.id + first + source)
				check(not Logbook.investigate(visitor, travel, first, source), "repeat")
				check(visitor.once_fired.is_empty() and visitor.leads[first][town.id] == source and visitor.revealed.has(item.when.cities.front()), "lead only")
				check(I18n.has("ui.track.clue." + first.get_slice("-", 2)), "local clue")
				sources += 1
	print("EARLY language=", I18n.lang(), " cities by lines=", towns, " clues=", sources)
	check(towns == {1:133, 2:19, 3:3}, "coverage " + str(towns))


## Deliberately reveal each road and supply its permits to isolate quote
## parity. Normal discovery, shortfall and locks are separate regressions.
# A mixed route must sell both passages in either direction. A free seat
# belongs to a story decision, never to the road's ordinary price.
func mixed_routes() -> void:
	var canal_count := 0
	for road in db.get_table("routes"):
		if road.has("riverDays"):
			canal_count += 1
		elif road.id not in ["rt-constantinopolis-smyrna", "rt-constantinopolis-ephesus"]:
			continue
		var boat := "riverboat" if road.has("riverDays") else "ship"
		var water := "river" if boat == "riverboat" else "sea"
		for city in [road.from, road.to]:
			var s := fresh()
			s.city = city
			s.coins = 100000
			s.unlocked_routes.append(road.id)
			s.jdn = GameDate.from_gregorian(1292, 6, 1).jdn
			for mode in ["foot", boat]:
				var quote := travel.availability(road, s, 6, mode)
				var kind := Travel.movement_kind(road, db.get_record(mode))
				check(quote.ok and quote.cost > 0, road.id + " " + mode + " ordinary fare")
				check(kind == ("land" if mode == "foot" else water), road.id + " scenery " + mode)
				if mode == "riverboat":
					check(quote.days == road.riverDays, road.id + " canal duration")
	check(canal_count >= 16, "canal passages")


func every_road() -> void:
	var covered := 0
	var tickets := 0
	for road in db.get_table("routes"):
		var sales := 0
		for mode in road.modes:
			var s := fresh()
			s.city = road.from
			s.start_city = road.from
			s.unlocked_routes.append(road.id)
			s.coins = 1000000
			for item in db.get_record(mode).get("needs", []):
				s.items.append(item)
			var months: Array = road.get("season", {}).get("open", [])
			var month := int(months.front()) if not months.is_empty() else 5
			s.jdn = GameDate.from_gregorian(1292, month, 1).jdn
			var quote := travel.availability(road, s, month, mode)
			if not quote.ok:
				continue
			var opening := s.jdn
			var trip := travel.depart(road, mode, s, Rng.new("all-roads"))
			check(trip.ok and s.coins == 1000000 - quote.cost and s.jdn == opening + quote.days and s.city == quote.destination, "sale " + road.id)
			var saved: WorldState = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
			check(saved.active_journey.opening_coins == 1000000 and saved.active_journey.risk == quote.risk, "reload " + road.id)
			sales += 1
		check(sales > 0, "no valid ticket " + road.id)
		covered += int(sales > 0)
		tickets += sales
	check(covered == 301, "entire network")
	print("ROADS covered=", covered, " tickets=", tickets)


func _init() -> void:
	db.load_all()
	every_road()
	mixed_routes()
	preparation()
	discoveries()
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		early_arrivals()
	print("PASSAGE checks=", checks, " failures=", failures)
	quit(int(failures > 0))
