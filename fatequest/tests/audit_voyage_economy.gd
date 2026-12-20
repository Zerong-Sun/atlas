extends SceneTree

## Headless kernel simulation. No main scene, save slots or authored data are written.
const Logbook = preload("res://core/world/voyage_log.gd")
const Life = preload("res://core/city/city_life.gd")
const Health = preload("res://core/life/mortality.gd")
var db := ContentDb.new()
var exec := EffectExecutor.new()
var cond := ConditionEvaluator.new(db)
var events := EventMachine.new(db, cond, exec)
var travel := Travel.new(db, exec, cond)
var market := Market.new(db)
var roads := {}
var s: WorldState
var rng: Rng
var stats: Dictionary
var policy: String
var broken := 0
var completed := 0
var bought := 0

func _init() -> void:
	run_scenarios([{}])


func run_scenarios(pasts: Array) -> void:
	db.load_all()
	for city in db.get_table("cities"):
		roads[city.id] = travel.routes_from(city.id)
	var starts: Array = []
	for ev in db.get_table("events"):
		if ev.id.begins_with("ev-voyage-") and ev.id.ends_with("-1"):
			starts.append(ev)
	if starts.size() != 36:
		printerr("Expected 36 voyage starts, got ", starts.size())
		quit(1)
		return
	var roles := ["merchant", "scribe", "battuta"]
	var policies := ["cash", "work", "trade", "care", "passage"]
	for arch in roles:
		var a := db.get_record(arch)
		var people := db.get_table("character_names").filter(func(p: Dictionary) -> bool:
			return p.culture == a.culture and p.faith == a.faith)
		for past in pasts:
			var candidate := CharacterGenerator.generate_candidate(a, db.get_record("era-1292"),
				Rng.new("economy:" + arch), 0, people.front(), past)
			for play in policies:
				policy = play
				for start in starts:
					simulate(candidate, start)
	if completed != roles.size() * policies.size() * starts.size() * pasts.size() or bought == 0:
		printerr("Missing simulations or purchases")
		broken += 1
	print("ECONOMY runs=", completed, " invariant failures=", broken)
	quit(1 if broken else 0)

func simulate(a: Dictionary, start: Dictionary) -> void:
	# Match main._begin for the three selected backgrounds (all have known roads).
	s = WorldState.new()
	s.city = a.start
	s.seed = "fatequest:%s" % a.candidate_id
	s.coins = a.startKit.coins
	s.items.assign(a.startKit.items)
	s.languages.assign(a.startKit.languages)
	s.faith = a.faith
	s.fate = a.fate.duplicate()
	s.character = {"archetype_id": a.id, "background":a.culture, "faith":a.faith,
		"start_city":a.start, "era_id":a.era_id, "age_at_start":a.birth.age}
	s.birthdate_jdn = GameDate.from_gregorian(a.birth.year, a.birth.month, a.birth.day).jdn
	s.jdn = GameDate.from_gregorian(a.start_date.year, a.start_date.month, a.start_date.day).jdn
	rng = Rng.new("run:%s:%d" % [a.candidate_id, s.jdn])
	stats = {"arch":a.id, "age":a.birth.age, "policy":policy, "id":start.id,
		"day0":s.jdn, "start":s.coins, "low":s.coins, "fare":0, "legs":0,
		"months":0, "season":0, "short":0, "medical":0, "wages":0, "care":0,
		"trades":0, "spent":0, "sales":0, "encounters":0, "reached":false,
		"status":"ok", "path":[s.city]}
	if a.has("opening_past"):
		var past: Dictionary = a.opening_past
		stats.past = past.id
		s.character.opening_past = past.duplicate()
		apply([{"op":"cargo_slots","value":past.cargo}])
	apply([{"op":"reveal_city","value":s.city,"level":3}])
	for dest in a.knownCities:
		apply([{"op":"reveal_city","value":dest,"level":1}])
	for rid in a.knownRoutes:
		apply([{"op":"reveal_route","value":rid,"level":1}])
	arrival()
	var goal: String = start.when.cities[0]
	for hop in 50:
		if s.city == goal or stats.status != "ok":
			break
		leg(next_hop(goal))
	if stats.status == "ok" and s.city != goal:
		fail("no approach")
	if stats.status == "ok":
		stats.reached = true
		stats.approach_days = s.jdn - int(stats.day0)
		stats.approach_fare = stats.fare
		stats.approach_months = stats.months
		var scene := start
		for stage in 5:
			if not events.choose(scene, 0, s, rng, context()).resolved:
				fail("scene " + scene.id)
				break
			if stage == 4:
				if Logbook.entries(s, db, true) != [scene]:
					fail("ending")
				break
			var next := Logbook.entries(s, db)
			if next.size() != 1:
				fail("missing followup")
				break
			scene = next.front()
			leg(scene.when.cities[0])
			if stats.status != "ok":
				break
	if stats.status == "ok" and (stats.legs < 4 or stats.low < 0 or not s.active_journey.is_empty() or s.life.deceased):
		fail("state invariant")
	if policy in ["care", "passage"] and stats.status != "ok":
		printerr("Recovery failed ", start.id, " ", a.id, " ", stats.status)
		broken += 1
	completed += 1
	bought += stats.trades
	stats.days = s.jdn - int(stats.day0)
	stats.end = s.coins
	stats.health = s.life.vitality
	stats.stop = s.city
	print("SIM ", JSON.stringify(stats))

func fail(message: String) -> void:
	stats.status = message
	broken += 1

func context() -> Dictionary:
	var clock := WorldClock.new(s.jdn)
	return {"jdn":s.jdn, "year":clock.year(), "month":clock.month(),
		"band":db.get_record(s.city).band, "rng":rng, "event_id":"economy"}

func apply(fx: Array) -> void:
	if not fx.is_empty():
		for e in fx:
			if not e.has("reason"):
				e.reason = "economy-audit"
		exec.execute(s, fx, context())
		stats.low = mini(stats.low, s.coins)

func next_hop(goal: String) -> String:
	# Fewest legs. Only the current exit has to be known before setting out.
	var todo := [s.city]
	var first := {}
	while not todo.is_empty():
		var here: String = todo.pop_front()
		for road in roads[here]:
			if here == s.city and not first.has(here) and not travel.is_route_known(road, s):
				continue
			var dest := travel.other_end(road, here)
			if first.has(dest):
				continue
			first[dest] = first.get(here, dest)
			if dest == goal:
				return first[dest]
			todo.append(dest)
	return ""

func resolve(ev: Dictionary, committed: bool) -> void:
	var ctx := context()
	ctx.event_committed = committed
	var options := events.choice_states(ev, s, ctx)
	for i in options.size():
		if options[i].enabled:
			if not events.choose(ev, i, s, rng, ctx).resolved:
				fail("rejected " + ev.id)
			stats.low = mini(stats.low, s.coins)
			return
	stats.status = "no choice " + ev.id

func drain() -> void:
	for count in 30:
		if s.pending_events.is_empty() or stats.status != "ok":
			return
		var id := s.pending_events[0]
		apply([{"op":"dequeue_event","value":id}])
		stats.encounters += 1
		resolve(db.get_record(id), true)
	fail("queue loop")

func arrival() -> void:
	travel.ensure_way_out(s, WorldClock.new(s.jdn).month())
	if s.city != "kinsay":
		var ev := events.pick("entry", s, rng, context())
		if not ev.is_empty():
			resolve(ev, false)
			drain()
	if policy == "trade":
		var city := db.get_record(s.city)
		if city.has("market"):
			for gid in s.goods.keys():
				for unit in int(s.goods[gid]):
					var before := s.coins
					apply(market.sell_effects(db.get_record(gid), city, s.jdn, s.seed,
						s.purchases.get(gid, {})))
					stats.sales += s.coins - before

func shop(road: Dictionary, mode: String, dest: String) -> void:
	var city := db.get_record(s.city)
	var target := db.get_record(dest)
	if not target.has("market"):
		return
	var best := {}
	var margin := 0
	for good in market.stock(city):
		var offer := market.can_buy(good, city, s, s.jdn)
		if not offer.ok or offer.price + travel.total_cost(road, mode) > s.coins:
			continue
		if travel.cargo_used(s) + int(good.get("bulk", 1)) > travel.cargo_capacity(s, db.get_record(mode), road):
			continue
		# Optimistic information advantage. Quote today, settle on arrival.
		var spread := market.sell_price(good, target, s.jdn, s.seed) - int(offer.price)
		if spread > margin:
			best = good
			margin = spread
	if not best.is_empty():
		var before := s.coins
		apply(market.buy_effects(best, city, s.jdn, s.seed))
		stats.spent += before - s.coins
		stats.trades += 1

func leg(dest: String) -> void:
	var road := {}
	for candidate in roads[s.city]:
		if travel.other_end(candidate, s.city) == dest and travel.is_route_known(candidate, s):
			road = candidate
			break
	if road.is_empty():
		stats.status = "unknown " + dest
		return
	var mode := ""
	for attempt in 25:
		if s.life.deceased:
			stats.status = "death"
			return
		if policy in ["care", "passage"] and s.life.stage != "stable" and s.coins < 1200:
			if not earn("medical", road):
				return
		if s.life.stage != "stable" and s.coins >= 1200:
			var condition_id := "" if s.life.conditions.is_empty() else String(s.life.conditions[0].id)
			var fx := [{"op":"coins","value":-1200},{"op":"days","value":5}]
			fx.append_array(Health.treatment_effects(s, 24, condition_id, "local-treatment"))
			apply(fx)
			stats.care += 1
		var price := 99999999
		var closed := false
		var poor := false
		for option in road.modes:
			var q := travel.availability(road, s, WorldClock.new(s.jdn).month(), option)
			if q.ok and q.cost < price:
				price = q.cost
				mode = option
			for reason in q.reasons:
				closed = closed or reason == "travel.closed_season"
				poor = poor or reason.begins_with("travel.cannot_afford:")
		if mode != "":
			break
		var issue := "season" if closed else ("short" if poor else "blocked")
		if policy == "cash" or issue == "blocked" or attempt == 24:
			stats.status = issue + " " + road.id
			return
		if not earn(issue, road):
			return
	if policy == "trade":
		shop(road, mode, dest)
	var purse := s.coins
	var trip := travel.depart(road, mode, s, rng)
	if not trip.ok or s.city != dest or s.coins != purse - int(trip.cost):
		fail("departure " + road.id)
		return
	stats.low = mini(stats.low, s.coins)
	stats.fare += trip.cost
	stats.legs += 1
	stats.path.append(dest)
	apply(Health.exposure_effects(s, trip.days, trip.risk, trip.hazards,
		rng.fork("mortality:" + road.id), road.id))
	if s.life.deceased:
		stats.status = "death"
		return
	apply(market.travel_losses(s, road, trip.days, rng.fork("cargo")))
	drain()
	if stats.status == "ok":
		apply([{"op":"end_journey","value":true}])
		arrival()

func earn(issue: String, road: Dictionary) -> bool:
	var before := s.coins
	var start := s.jdn
	if policy == "passage":
		var days := Life.days_to_earn(s, 1200 - s.coins) if issue == "medical" else travel.preparation_days(road, s)
		var offer := Life.day_quote(s, days)
		apply([{"op": "day_work", "value": offer}])
		if offer.is_empty() or s.jdn - start != days or s.coins - before != offer.income:
			fail("incorrect shift " + road.id)
			return false
	else:
		apply([{"op":"city_work","value":{"city":s.city, "job":Life.jobs(s)[0].id, "months":1}}])
		stats.months += 1
	if s.coins <= before:
		fail("job unavailable")
		return false
	stats.wages += s.coins - before
	stats.work_days = int(stats.get("work_days", 0)) + s.jdn - start
	stats[issue] += 1
	return true
