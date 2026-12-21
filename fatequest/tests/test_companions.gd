extends SceneTree

const Rules = preload("res://core/retainer/companions.gd")
var db := ContentDb.new()
var ex := EffectExecutor.new()
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	db.load_all()
	var roster := Roster.new(db)
	var travel := Travel.new(db, ex)
	var count := 0
	for rec in db.get_table("retainers"):
		if rec.has("teaches"):
			continue
		count += 1
		var pair := Rules.errand(rec)
		check(pair.size() == 2, rec.id)
		if pair.is_empty():
			continue
		var s := WorldState.new()
		s.city = rec.origin.city
		s.jdn = 2193000
		s.coins = 100000
		s.seed = "company"
		ex.execute(s, roster.hire_effects(rec))
		check(Rules.answer(s, ex, roster, travel, rec.id, true), "accept " + rec.id)
		check(not Rules.answer(s, ex, roster, travel, rec.id, false), "no second answer")
		var route_found := false
		for r in travel.routes_from(s.city):
			if travel.other_end(r, s.city) == pair[0] and travel.is_route_known(r, s):
				route_found = true
		check(route_found, "reachable " + rec.id)
		var detour: WorldState = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
		ex.execute(s, [{"op":"goto","value":pair[0],"reason":"test"}])
		check(Rules.arrive(s, ex, roster).size() == 1 and Rules.status(s, rec.id) == "done", "honoured " + rec.id)
		check(Rules.arrive(s, ex, roster).is_empty() and s.reputation("city", s.city) == 1 and s.retainers[0].seal == 2, "single reward")
		ex.execute(detour, [{"op":"goto","value":"accon","reason":"test"}])
		Rules.arrive(detour, ex, roster)
		check(Rules.arrive(detour, ex, roster).is_empty() and Rules.status(detour, rec.id) == "warned", "one warning")
		ex.execute(detour, [{"op":"goto","value":"damascus","reason":"test"}])
		Rules.arrive(detour, ex, roster)
		check(not roster.has(detour, rec.id) and Rules.leaving_reason(detour, rec.id) == "broken", "left")
		check(rec not in roster.candidates(detour, rec.origin.city, "open"), "no instant rehire")
	check(count == 41, "41 candidates")
	var s := WorldState.new()
	s.city = "kinsay"
	s.jdn = GameDate.from_gregorian(1292, 4, 11).jdn
	s.seed = "preparation"
	var rid := "npc-kinsay-interpreter"
	ex.execute(s, roster.hire_effects(roster.record(rid)))
	s.city = "venice"
	check(not Rules.answer(s, ex, roster, travel, rid, true), "no impossible promise")
	s.city = "kinsay"
	check(Rules.answer(s, ex, roster, travel, rid, false), "decline")
	check(Rules.status(s, rid) == "declined" and s.city == "kinsay", "no unintended travel")
	var road := db.get_record("rt-kinsay-zayton").duplicate(true)
	road.risk = 5
	s.revealed[road.id] = 1
	s.coins = travel.usable_fare(road, s)
	check(not Rules.prepare(s, ex, travel, road, "ask"), "fare held")
	s.coins = 100000
	check(not Rules.prepare(s, ex, travel, road, "supplies"), "cargo required")
	s.goods["silk"] = 1
	var closed := road.duplicate(true)
	closed.season = {"open":[1]}
	check(not Rules.prepare(s, ex, travel, closed, "supplies"), "closed route")
	check(not Rules.prepare(s, ex, travel, road, "unknown"), "unknown action")
	for action in Rules.PRICES:
		check(Rules.prepare(s, ex, travel, road, action), "buy " + action)
		check(not Rules.prepare(s, ex, travel, road, action), "no duplicate " + action)
	check(s.coins == 99700, "paid half-silver fees")
	check(Rules.risk(s, {}, 3) == 3, "another route unaffected")
	check(Rules.risk(s, road, 1) == 0, "hazards never negative")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	check(not travel.depart(road, "none", s, Rng.new("co")).ok and Rules.ready(s, road, "ask"), "bad departure keeps supplies")
	var mode: String = road.modes[0]
	var quote := travel.availability(road, s, 4, mode)
	check(quote.risk == travel.total_risk(road, mode) - 2, "safer road")
	var trip := travel.depart(road, mode, s, Rng.new("co"))
	check(trip.ok and trip.risk == quote.risk and trip.supplies and s.active_journey.risk == quote.risk, "actual risk matches")
	check(Rules.consume(s, road).is_empty(), "consumed once")
	var market := Market.new(db)
	s.goods = {"dates":100}
	var bare := s.duplicate_state()
	bare.active_journey.supplies = false
	var losses := market.travel_losses(bare, road, 120, Rng.new("cargo"))
	var packed := market.travel_losses(s, road, 120, Rng.new("cargo"))
	check(losses.size() > 1 and packed == losses.slice(1), "save exactly the first endangered lot")
	s.active_journey.route = "another-route"
	check(market.travel_losses(s, road, 120, Rng.new("cargo")) == losses, "cannot use another road's cover")
	print("COMPANIONS people=",count," failures=",failures)
	quit(int(failures > 0))
