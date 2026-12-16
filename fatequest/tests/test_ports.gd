extends SceneTree

var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ", message)
		failures += 1

func _init() -> void:
	if not _audit():
		quit(1)
		return
	print("PORTS checks=", checks, " failures=", failures)
	quit(1 if failures != 0 else 0)

func _audit() -> bool:
	var db := ContentDb.new()
	db.load_all()
	var executor := EffectExecutor.new()
	var travel := Travel.new(db, executor)
	var market := Market.new(db)
	var events := EventMachine.new(db, ConditionEvaluator.new(db), executor)
	var rng := Rng.new("cargo")
	var ids := {}
	I18n.load_lang("zh")
	var map := MapProjection.from_config()
	map.set_viewport(1280,720)
	for city in db.cities():
		var order := db.get_record("ev-order-" + city.id)
		if order.is_empty():
			continue
		ids[city.id] = true
		var xy := map.to_view(city.coord[0], city.coord[1])
		check(Rect2(map.origin,Vector2(map.width,map.height)).has_point(xy), city.id + " map")
		var s := WorldState.new()
		s.city = city.id
		s.seed = "market"
		s.jdn = GameDate.from_gregorian(1325,6,14).jdn
		var good := String(order.choices[0].needs.has_good)
		check(good in city.market.goods, city.id + " local supply")
		var missing: Dictionary = events.choice_states(order, s)[0]
		check(not missing.enabled, city.id + " no empty sale")
		var hint := I18n.fmt(missing.reasons[0])
		check(hint.contains(I18n.t(db.get_record(good).name)) and not hint.contains("%s"), city.id + " cargo hint")
		check(order.id in city.sites, city.id + " order reachable")
		var worker := s.duplicate_state()
		check(events.choose(order, 1, worker, rng).resolved and worker.coins == Market.FEN
			and worker.days_elapsed == 1, city.id + " one day's wages")
		var buyer := s.duplicate_state()
		buyer.coins = 100000
		executor.execute(buyer, market.buy_effects(db.get_record(good), city, buyer.jdn, buyer.seed))
		var balance := buyer.coins
		check(events.choose(order, 0, buyer, rng).resolved and buyer.coins > balance
			and not buyer.goods.has(good) and not buyer.purchases.has(good), city.id + " purchased delivery")
		executor.execute(s, [{"op":"goods", "id":good, "value":1, "reason":"local gift"}])
		var blocked: Dictionary = events.choice_states(order, s)[0]
		check(not blocked.enabled, city.id + " no grant resale")
		check(blocked.reasons != missing.reasons, city.id + " gift restriction explained")
		s.purchases[good].granted = {"other": 1}
		check(events.choice_states(order, s)[0].enabled, city.id + " gift from elsewhere")
		check(events.choose(order, 0, s, rng).resolved and not s.goods.has(good) and s.coins > 0, city.id + " delivery")
		var paid := s.coins
		check(not events.choose(order, 1, s, rng).resolved and paid == s.coins, city.id + " one receipt")
		for month in range(1,13):
			s.revealed.clear()
			var exit := travel.ensure_way_out(s, month)
			var open := not exit.is_empty() and travel._passable(db.get_record(exit), s, month)
			check(open, "%s month %s" % [city.id,month])
	check(ids.size() == 52, "all ports")
	var roads := 0
	for road in db.get_table("routes"):
		if not ids.has(road.from) and not ids.has(road.to):
			continue
		roads += 1
		for id in [road.from, road.to]:
			check(road.id in db.get_record(id).exits, road.id + " indexed")
		for point in road.get("via", []):
			check(point[0] >= map.west and point[0] <= map.east and point[1] >= map.south and point[1] <= map.north, road.id)
	check(roads == 98, "all new roads")
	var starts := 0
	for role in db.get_table("archetypes"):
		if not role.has("regionalStart"):
			continue
		starts += 1
		var start: Dictionary = role.regionalStart
		var seen := {}
		var queue := [start.start]
		while not queue.is_empty():
			var city := String(queue.pop_front())
			if seen.has(city): continue
			seen[city] = true
			for road in travel.routes_from(city):
				queue.append(travel.other_end(road, city))
		check(seen.size() == db.cities().size(), role.id + " can reach every city")
		var s := WorldState.new()
		s.city = start.start
		s.coins = role.startKit.coins - 800
		var first := db.get_record(start.knownRoutes[0])
		s.revealed[first.id] = 1
		check(travel.availability(first, s, 6, first.modes[0]).ok, role.id + " affordable start")
	check(starts == 8, "all starts")
	return true
