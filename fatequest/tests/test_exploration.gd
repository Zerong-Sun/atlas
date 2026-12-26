extends SceneTree

const Logbook = preload("res://core/world/voyage_log.gd")
const Guide = preload("res://core/world/journey_guide.gd")
var db := ContentDb.new()
var cond := ConditionEvaluator.new(db)
var exec := EffectExecutor.new()
var machine := EventMachine.new(db, cond, exec)
var travel := Travel.new(db, exec, cond)
var s: WorldState
var rng: Rng
var failures := 0
var natural := false


func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ", message)
		failures += 1


func start(city: String, role := "") -> void:
	s = WorldState.new()
	s.seed = "p0-" + city
	rng = Rng.new(s.seed)
	s.jdn = GameDate.from_gregorian(1292, 5, 1).jdn
	s.city = city
	s.visited.append(city)
	var arch := db.get_record(role)
	var origin: Dictionary = arch.get("regionalStart", {}) if role == "merchant" else arch
	s.character = {"archetype_id":role, "goal":origin.get("goal", {})}
	s.coins = arch.get("startKit", {}).get("coins", 100000)
	for id in origin.get("knownRoutes", []):
		s.revealed[id] = 1


func reload_state() -> void:
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state


func resolve_queue() -> void:
	for i in 30:
		if s.pending_events.is_empty():
			return
		var id := s.pending_events.pop_front() as String
		var event := db.get_record(id)
		# Purchase options are priced copies, so equality with the authored
		# dictionary cannot recover the index used by the dialog.
		var options := machine.choice_states(event, s)
		var index := options.find_custom(func(option: Dictionary) -> bool: return option.enabled)
		if index < 0:
			check(false, id + " has no available choice")
			return
		var result := machine.choose(event, index, s, rng, {"event_committed":true})
		check(result.resolved and result.rejected.is_empty(), id)
	check(false, "queue overflow")


func go(dest: String) -> void:
	for road in travel.routes_from(s.city):
		if travel.other_end(road, s.city) != dest or not travel.is_route_known(road, s):
			continue
		var days := travel.preparation_days(road, s)
		if days:
			exec.execute(s, [{"op":"day_work","value":CityLife.day_quote(s, days),"reason":"test"}])
		for mode in road.modes:
			if travel.availability(road, s, WorldClock.new(s.jdn).month(), mode).ok:
				var trip := travel.depart(road, mode, s, rng)
				check(trip.ok and s.city == dest, dest)
				print("leg ",road.id," ",mode," fare=",trip.cost," days=",trip.days," encounters=",trip.encounters)
				if natural:
					reload_state()
					resolve_queue()
				else:
					s.pending_events.clear()
				exec.execute(s, [{"op":"end_journey","value":true,"reason":"test"}])
				return
	check(false, "no road " + s.city + " -> " + dest)


func play(line: String, count: int) -> void:
	var scene := db.get_record("ev-voyage-" + line + "-1")
	for i in count:
		if scene.when.cities[0] != s.city:
			go(scene.when.cities[0])
		check(machine.choose(scene, 0, s, rng).resolved, scene.id)
		resolve_queue()
		reload_state()
		for active in Logbook.entries(s, db):
			if Logbook.first_id(active) == Logbook.first_id(scene):
				scene = active


func tip() -> Dictionary:
	var step := Guide.next_step(s, db.get_record(s.city), db, cond, travel, {}, WorldClock.new(s.jdn).month())
	print(s.seed," ",GameDate.new(s.jdn).to_gregorian()," ",s.city," coins=",s.coins," known=",s.revealed.keys(),
		" ",step.kind," ",step.get("site",step.get("destination","-"))," target=", step.get("target","-"))
	return step


func examples() -> void:
	start("kinsay", "cartographer")
	play("east6", 1)
	go("zayton")
	go("chamba")
	check(machine.choose(db.get_record("ev-chamba-a"), 0, s, rng).resolved, "grass")
	resolve_queue()
	reload_state()
	check(s.goods.get("sandalwood",0)==1 and s.pending_events.is_empty(),"Chamba purchase saved once")
	check(tip().get("destination") == "zayton", "return to Tanpiju")
	check(not cond.evaluate(db.get_record("ev-voyage-east6-5ac").when, s), "no early finale")
	start("merva")
	play("inner3", 4)
	play("inner5", 1)
	check(tip().get("destination") == "yarcan", "retain Yarcan")
	start("malindi","merchant")
	play("coast8", 5)
	check(Guide.achieved(s, s.character.goal), "arrived")
	check(tip().get("destination") == "kilwa", "return via Kilwa")
	start("caiju")
	play("east5", 5)
	check(tip().get("site") == "ev-voyage-east6-1", "invite Alo")
	check(not s.once_fired.has("ev-voyage-east6-1"), "never auto accept")


func compatibility() -> void:
	start("caiju")
	play("east5", 4)
	go("kinsay")
	var opening := "ev-voyage-east6-1"
	check(Logbook.investigate(s, travel, opening, "record"), "read local account before finale")
	check(machine.choose(db.get_record("ev-voyage-east5-5ac"), 0, s, rng).resolved, "end at Kinsay")
	reload_state()
	check(s.leads[opening].get("kinsay") == "record", "handoff keeps first local source")
	check(s.notebook.filter(func(row): return row.kind == "lead" and row.id == opening).size() == 1,
		"handoff does not duplicate the same local account")
	check(machine.choose(db.get_record(opening), 0, s, rng).resolved, "accept local handoff")
	reload_state()
	check(s.pursuit.get("id") == opening and tip().target == "tanpiju", "track accepted handoff after finale")
	start("malindi", "merchant")
	s.character.erase("goal")
	s.character.start_city = s.city
	exec.execute(s, [Logbook.bookmark("wish", "sofala")])
	reload_state()
	Guide.reconcile(s, db, exec)
	check(Guide.goal_for(s, db).target == "sofala" and s.pursuit.kind == "wish", "recover regional merchant wish")
	play("coast8", 1)
	check(s.pursuit.kind == "wish" and tip().target == "sofala", "wish survives another opening")
	start("caiju")
	exec.execute(s, [Logbook.bookmark("free")])
	play("east5", 5)
	check(tip().kind == "free" and s.leads.has(opening), "free travel records an invitation silently")
	play("east6", 1)
	check(tip().kind == "free", "accepting a handoff preserves free travel")
	start("merva")
	play("inner3",4)
	var old := SaveGame.serialize(s,WorldClock.new(s.jdn))
	old.state.erase("pursuit")
	old.state.erase("leads")
	s = SaveGame.deserialize(SaveGame._seal(old)).state
	check(tip().target == "yarcan", "single legacy suggestion")
	play("inner5",1)
	check(tip().target == "yarcan", "preserve legacy")
	var both := s.duplicate_state()
	s.pursuit = {}
	check(tip().kind == "choose", "do not guess old preference")
	s.pursuit = {"id":"ev-voyage-missing-1","kind":"voyage"}
	Guide.reconcile(s, db, exec)
	check(s.pursuit.kind == "none" and Logbook.entries(s,db).size() == 2, "invalid bookmark")
	s = both
	exec.execute(s,[Logbook.bookmark("voyage","ev-voyage-inner5-1")])
	check(tip().target == "cotan", "track hat")
	go("cotan")
	check(tip().site == "ev-voyage-inner5-2a", "meet in Cotan")
	check(machine.choose(db.get_record(tip().site),0,s,rng).resolved, "advance second")
	reload_state()
	check(tip().target == "pein", "other promise advances")
	exec.execute(s,[Logbook.bookmark("voyage","ev-voyage-inner3-1")])
	reload_state()
	check(tip().target == "yarcan" and tip().destination == "yarcan", "resume first promise")
	go("yarcan")
	check(machine.choose(db.get_record(tip().site),0,s,rng).resolved, "first ending")
	check(tip().target == "pein", "handoff resumes hat")
	start("malindi","merchant")
	play("coast8",5)
	check(machine.choose(db.get_record("ev-thread-sofala"),0,s,rng).resolved, "rope")
	resolve_queue()
	check(tip().destination == "kilwa", "after local story")
	s.coins = 0
	check(tip().kind == "prepare" and not tip().work.is_empty(), "empty purse")
	go("kilwa")
	check(s.city == "kilwa", "can pay for return")
	start("malindi","merchant")
	play("coast8",4)
	exec.execute(s,[Logbook.bookmark("city","mombasa")])
	go("sofala")
	check(machine.choose(db.get_record("ev-voyage-coast8-5aa"),0,s,rng).resolved, "other ending")
	check(tip().target == "mombasa", "other goal wins")
	start("kinsay","cartographer")
	exec.execute(s,[Logbook.bookmark("free")])
	play("east6",1)
	check(tip().kind == "free", "no automatic change in free travel")
	for era in db.get_table("campaign_eras"):
		var d: Dictionary = era.startDate
		start("kinsay","cartographer")
		s.jdn = GameDate.from_gregorian(d.year,d.month,d.day).jdn
		reload_state()
		check(tip().site == "ev-voyage-east6-1", era.id)
		print("ERA ", era.id, " ", db.get_record(s.city).name," ",travel.routes_from(s.city).size()," exits")
		var port := s.duplicate_state()
		port.city = "zayton"
		var road := db.get_record("rt-chamba-zayton")
		port.revealed[road.id] = 1
		var passage := travel.availability(road, port, d.month, "ship")
		check(passage.ok == (d.month == 4), "opening season at Zayton " + era.id)
		check(cond.evaluate(db.get_record("ev-zayton-entry").when, port), "pepper encounter " + era.id)
		print("PORT ", era.id, " ", db.get_record(port.city).name, " ship=", passage.ok, " ", passage.reasons)
	s.jdn = GameDate.from_gregorian(1453,12,28).jdn
	go("zayton")
	go("kinsay")
	reload_state()
	check(WorldClock.new(s.jdn).year() == 1454 and tip().kind == "explore", "after 1453")
	exec.execute(s,[{"op":"retire_journey","value":"settled","reason":"test"}])
	check(CityLife.retired(s) and tip().kind == "resume", "close voluntarily")


func budget() -> void:
	# A winter departure with the ordinary cartographer's purse. Seven
	# caravan and two camel fares leave less than the price of passage.
	start("kinsay","cartographer")
	s.jdn = GameDate.from_gregorian(1292,1,1).jdn
	play("east6",1)
	for i in 9:
		var mode := "caravan" if i < 7 else "camel"
		check(travel.depart(db.get_record("rt-kinsay-zayton"),mode,s,rng).ok, "paid leg " + str(i))
		resolve_queue()
		exec.execute(s,[{"op":"end_journey","value":true,"reason":"test"}])
	var road := db.get_record("rt-chamba-zayton")
	var quote := travel.availability(road,s,WorldClock.new(s.jdn).month(),"ship")
	check("travel.closed_season" in quote.reasons and s.coins < quote.cost, "short and closed")
	var days := travel.preparation_days(road,s)
	var job := CityLife.day_quote(s,days)
	print("BUDGET ",s.coins," ",quote.reasons," ",job)
	exec.execute(s,[{"op":"day_work","value":job,"reason":"test"}])
	reload_state()
	go("chamba")
	check(tip().target == "tanpiju", "detour after earning")


func _init() -> void:
	db.load_all()
	examples()
	natural = true
	examples()
	compatibility()
	budget()
	print("EXPLORATION failures=", failures)
	quit(int(failures > 0))
