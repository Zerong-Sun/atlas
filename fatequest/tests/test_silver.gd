extends SceneTree

var failures := 0
var checks := 0
var db := ContentDb.new()
var executor := EffectExecutor.new()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	db.load_all()
	for test in [markets, travel_and_work, receipts, events]:
		check(test.call() == true, "completed " + test.get_method())
	print("SILVER checks=", checks, " failures=", failures)
	quit(int(failures > 0))


func markets() -> bool:
	var market := Market.new(db)
	var machine := EventMachine.new(db, ConditionEvaluator.new(db), executor)
	var orders := 0
	var periods := 0
	for city in db.cities():
		var order := db.get_record("ev-order-" + city.id)
		var stock := market.stock(city)
		for good in stock:
			for period in 26:
				var day := 2193000 + 14 * period
				var ask := market.buy_price(good, city, day, "p1")
				var sale := market.proceeds(good, city, day, "p1", "china")
				check(ask > 0 and ask % 50 == 0 and sale.gross <= ask, "spread " + city.id)
				check(sale.gross * 4 >= ask * 3, "no half-price buyback " + city.id + "/" + good.id)
				check(sale.net % 50 == 0 and sale.net + sale.cut == sale.gross and sale.cut % 50 == 0, "exchange")
		if order.is_empty():
			continue
		orders += 1
		var good := db.get_record(order.choices[0].needs.has_good)
		for period in 26:
			var s := WorldState.new()
			s.city = city.id
			s.seed = "p1"
			s.jdn = 2193000 + 14 * period
			s.coins = 100000
			s.cargo_slots = 100
			var quote := market.can_buy(good, city, s, s.jdn)
			var purchase := market.buy_effects(good, city, s.jdn, s.seed)
			check(quote.ok and executor.execute(s, purchase).rejected.is_empty() and s.coins == 100000 - quote.price, "paid quote")
			check(machine.choose(order, 0, s, Rng.new("p1")).resolved and not s.goods.has(good.id), "delivery " + city.id)
			check(s.coins <= 100000 and s.coins == 100000 - quote.price + market.order_price(city.id, good.id), "no local profit " + city.id)
			periods += 1
	check(orders == 52 and periods == 1352, "all ports and periods")
	print("ORDERS cities=", orders, " deliveries=", periods)
	return true


func travel_and_work() -> bool:
	var travel := Travel.new(db, executor)
	for road in db.get_table("routes"):
		for mode in road.modes:
			check(travel.total_cost(road, mode) % 50 == 0, "ticket " + road.id)
	for role in db.get_table("archetypes"):
		for team in [true, false]:
			var s := WorldState.new()
			s.city = role.start
			s.seed = "daily-" + role.id
			s.jdn = 2193000
			s.character.archetype_id = role.id
			var month := CityLife.day_quote(s, 30, team)
			for day in 30:
				var shift := CityLife.day_quote(s, 1, team)
				check(shift.income % 50 == 0 and shift.income >= 50, "half-silver wages")
				check(executor.execute(s, [{"op":"day_work", "value":shift, "reason":"daily"}]).rejected.is_empty(), "valid work")
				if day == 8:
					s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
				var days := CityLife.days_to_earn(s, 350, team)
				check(CityLife.day_quote(s, days, team).income >= 350 and CityLife.day_quote(s, days - 1, team).income < 350, "minimum shifts")
			check(s.coins == month.income and s.city_life.work_credit == 0, "one month equals daily work")
	return true


func receipts() -> bool:
	check(Panels.money(150) == "1.5" and Panels.money(100) == "1" and Panels.money(-50) == "-0.5", "money format")
	var s := WorldState.new()
	s.city = "kinsay"
	s.coins = 16235
	EffectExecutor.restore_purse(s)
	EffectExecutor.restore_purse(s)
	check(s.coins == 16250, "one legacy upgrade")
	for cost in [100, 150, 150]:
		executor.execute(s, [{"op":"goods","id":"silk","value":1,"reason":"buy"},
			{"op":"bought","id":"silk","value":cost,"band":"china","reason":"buy"}])
	var accounted := 0
	for i in 3:
		var lot: Dictionary = s.purchases.silk
		check(lot.unit % 50 == 0 and lot.total == 400 - accounted, "mixed lot unit")
		accounted += lot.unit
		executor.execute(s, [{"op":"goods","id":"silk","value":-1,"reason":"sell"}])
	check(accounted == 400 and not s.purchases.has("silk"), "mixed lot total")
	return true


func events() -> bool:
	for event in db.get_table("events"):
		for choice in event.choices:
			for outcome in [choice, choice.get("pass", {}), choice.get("fail", {})]:
				for effect in outcome.get("effects", []):
					if effect.op == "coins":
						check(effect.value % 50 == 0, event.id + " payment")
			var coins: Dictionary = choice.get("needs", {}).get("coins", {})
			check(int(coins.get("min", 0)) % 50 == 0, event.id + " threshold")
	return true
