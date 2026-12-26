extends SceneTree

const Freight = Market.Freight
var db := ContentDb.new()
var executor := EffectExecutor.new()
var market: Market
var machine: EventMachine
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	machine = EventMachine.new(db, ConditionEvaluator.new(db), executor)
	check(stories(), "story audit completed")
	check(contracts(), "contracts completed")
	check(coverage(), "freight network completed")
	print("TRADE checks=", checks, " failures=", failures)
	quit(int(failures > 0))


func world(city: String) -> WorldState:
	var s := WorldState.new()
	s.city = city
	s.jdn = GameDate.from_gregorian(1292, 4, 11).jdn
	s.seed = "sea"
	s.coins = 100000
	s.cargo_slots = 8
	return s


func stories() -> bool:
	var lots := 0
	var prices := 0
	for event in db.get_table("events"):
		for i in event.choices.size():
			var ch: Dictionary = event.choices[i]
			if not ch.has("purchase"):
				continue
			lots += 1
			var good := db.get_record(ch.purchase.id)
			var count := int(ch.purchase.quantity)
			var city := db.get_record(event.when.cities[0])
			for period in 26:
				var s := world(city.id)
				s.seed += str(period % 3)
				s.jdn += Market.QUOTE_DAYS * period
				var q := market.story_offer(ch.purchase, s)
				var retail := market.buy_price(good, city, s.jdn, s.seed)
				var bid := market.sell_price(good, city, s.jdn, s.seed)
				check(q.total > 0 and q.total % 50 == 0 and q.total <= retail * count, "retail " + event.id)
				check(q.total >= maxi(bid, market.order_price(city.id, good.id)) * count, "no flip " + event.id)
				check(q.total == bid * count, "no same-quote loss " + event.id)
				prices += 1
			var s := world(city.id)
			var q := market.story_offer(ch.purchase, s)
			s.coins = q.total - 50
			var rng := Rng.new(s.seed)
			check(not machine.choice_states(event, s)[i].enabled, "short " + event.id)
			check(not machine.choose(event, i, s, rng).resolved and s.goods.is_empty(), "no free goods " + event.id)
			s.coins = q.total
			s.cargo_slots = q.bulk - 1
			check(not machine.choice_states(event, s)[i].enabled and not machine.choose(event, i, s, rng).resolved, "full " + event.id)
			check(s.coins == q.total and s.notebook.is_empty() and s.once_fired.is_empty(), "no side effects " + event.id)
			s.cargo_slots = q.bulk
			var option: Dictionary = machine.choice_states(event, s)[i]
			check(option.enabled and option.choice.offer.total == q.total, "exact funds " + event.id)
			var result := machine.choose(event, i, s, rng)
			check(result.resolved and s.coins == 0 and s.goods.get(good.id) == count, "charged " + event.id)
			check(s.notebook[0].coin_delta == -q.total and not ch.has("offer"), "receipt " + event.id)
			check(s.purchases[good.id].total == q.total and not s.purchases[good.id].has("granted"), "paid " + event.id)
			if city.has("market"):
				for unit in count:
					var sale := market.sell_effects(good, city, s.jdn, s.seed, s.purchases[good.id])
					check(not sale.is_empty() and executor.execute(s, sale).rejected.is_empty(), "sell " + event.id)
				check(s.coins == q.total and s.goods.is_empty(), "round trip " + event.id)
			if event.id == "ev-aden-a":
				print("ADEN pepper direct=", q.total, " retail=", q.ask, " bid=", q.bid)
	print("STORY PURCHASES lots=", lots, " quotes=", prices)
	return lots == 103 + 61 + 57  # Existing lots, town sites and paid followups.


func coverage() -> bool:
	var travel := Travel.new(db, executor)
	var cities := 0
	var connected := 0
	var offers := 0
	for city in db.cities():
		if not city.has("market"):
			continue
		cities += 1
		var s := world(city.id)
		s.coins = 10000
		for road in travel.routes_from(city.id):
			s.revealed[road.id] = 1
		var rows := Freight.offers(market, s)
		if not rows.is_empty():
			connected += 1
		for row in rows:
			offers += 1
			var leg := travel.availability(db.get_record(row.route), s, WorldClock.new(s.jdn).month(), row.mode)
			check(leg.ok and leg.cost == row.fare and leg.days == row.days and row.target != city.id, "available " + row.route)
			check(row.cost + row.fare <= s.coins and row.margin == row.net - row.cost - row.fare, "budget " + row.route)
			check(row.margin > 0 and row.net % 50 == 0 and row.due == s.jdn + row.days + 7, "terms " + row.route)
	print("FREIGHT markets=", cities, " with offers=", connected, " offers=", offers)
	return connected > cities / 2 and offers > connected


func contracts() -> bool:
	var travel := Travel.new(db, executor)
	var s := world("kinsay")
	check(Freight.offers(market, s).is_empty(), "no unknown routes")
	for road in travel.routes_from(s.city):
		s.revealed[road.id] = 1
	var rows := Freight.offers(market, s)
	if rows.is_empty():
		return false
	var row: Dictionary = rows.front()
	var city := db.get_record(s.city)
	var good := db.get_record(row.id)
	var target := db.get_record(row.target)
	var low := s.duplicate_state()
	low.coins = row.cost + row.fare - 50
	check(Freight.sign(market, low, row).is_empty(), "fare reserved")
	low = s.duplicate_state()
	low.cargo_slots = 0
	check(Freight.sign(market, low, row).is_empty(), "room required")
	var mailed := s.duplicate_state()
	mailed.jdn -= mailed.jdn % 14
	check(market.inquire(mailed, row.target, row.id, "request"), "letter sent")
	mailed.jdn += Market.LETTER_DELAY
	check(market.deliver_letters(mailed) == 1, "letter arrived")
	var plus := Freight.offers(market, mailed).filter(func(x): return x.id == row.id and x.target == row.target)
	check(plus.size() == 1 and plus[0].letter and plus[0].margin == row.margin + Freight.LETTER_PREMIUM, "letter premium")
	var quick := s.duplicate_state()
	executor.execute(quick, Freight.sign(market, quick, row, true))
	var rush := Freight.active(quick)
	check(rush.net == row.net + Freight.EXPRESS_PREMIUM and rush.due == s.jdn + row.days + 1, "rush terms")
	var quick_basis: Dictionary = quick.purchases[row.id]
	check(market.sale_quote(good, target, rush.due, s.seed, quick_basis).net >= rush.net, "rush deadline")
	check(not market.sale_quote(good, target, rush.due + 1, s.seed, quick_basis).delivery, "missed rush")
	var start := s.coins
	check(executor.execute(s, Freight.sign(market, s, row)).rejected.is_empty(), "signed")
	check(s.coins == start - row.cost and not Freight.active(s).is_empty(), "paid once")
	check(Freight.sign(market, s, row).is_empty(), "no duplicate contract")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	check(Freight.active(s) == row, "saved terms")
	_check_restored_orders(s, row)
	var lost := s.duplicate_state()
	executor.execute(lost, [{"op":"goods","id":row.id,"value":-1,"reason":"spoiled-on-the-road"}])
	check(Freight.active(lost).is_empty(), "loss ends contract")
	var cancelled := s.duplicate_state()
	executor.execute(cancelled, [{"op":"freight","id":row.id,"value":null,"reason":"test"}])
	check(Freight.active(cancelled).is_empty() and cancelled.goods == s.goods and cancelled.coins == s.coins, "cancel")
	check(not market.sale_quote(good, city, s.jdn, s.seed, s.purchases[row.id]).delivery, "no local delivery")
	var trip := travel.depart(db.get_record(row.route), row.mode, s, Rng.new("journey"))
	check(trip.ok and trip.cost == row.fare and trip.days == row.days and s.city == row.target, "real fare")
	var basis: Dictionary = s.purchases[row.id]
	var mixed := s.duplicate_state()
	executor.execute(mixed, [{"op":"goods","id":row.id,"value":1,"reason":"gift-after-signing"}])
	var paid := market.sell_effects(good, target, mixed.jdn, mixed.seed, mixed.purchases[row.id])
	check(not paid.is_empty() and paid[0].delivered, "local gift cannot block a paid delivery")
	executor.execute(mixed, paid)
	check(mixed.goods.get(row.id) == 1 and mixed.purchases[row.id].bought == 0 and Freight.active(mixed).is_empty(), "only paid cargo delivered")
	check(mixed.purchases[row.id].granted.get(target.id) == 1 and market.sell_effects(good, target, mixed.jdn, mixed.seed, mixed.purchases[row.id]).is_empty(), "local gift remains locked")
	var expired := market.sale_quote(good, target, row.due + 1, s.seed, basis)
	check(not expired.delivery and expired.net == market.proceeds(good, target, row.due + 1, s.seed, basis.band).net, "expiry")
	var high := basis.duplicate(true)
	high.freight.net = 50
	var better := market.sale_quote(good, target, row.due, s.seed, high)
	check(better.delivery and better.top_up == 0 and better.net == better.gross - better.cut, "higher spot")
	var quote := market.sale_quote(good, target, row.due, s.seed, basis)
	check(quote.delivery and quote.net == maxi(quote.gross - quote.cut, row.net), "deadline inclusive")
	executor.execute(s, market.sell_effects(good, target, row.due, s.seed, basis))
	check(s.coins >= start + row.margin and s.coins == start + quote.net - row.cost - row.fare, "profit")
	check(Freight.active(s).is_empty() and s.goods.is_empty(), "settled")
	var story := world("kinsay")
	story.revealed = s.revealed.duplicate()
	check(machine.choose(db.get_record("ev-kinsay-b"), 0, story, Rng.new("s")).resolved, "two pepper")
	var held := Freight.offers(market, story).filter(func(x): return x.held and x.id == "pepper")
	if held.is_empty():
		return false
	var pepper := db.get_record("pepper")
	var balance := story.coins
	executor.execute(story, Freight.sign(market, story, held[0]))
	check(story.coins == balance and story.goods.pepper == 2, "no second purchase")
	story.city = held[0].target
	target = db.get_record(story.city)
	executor.execute(story, market.sell_effects(pepper, target, story.jdn, story.seed, story.purchases.pepper))
	check(story.goods.pepper == 1 and Freight.active(story).is_empty(), "one guarantee per lot")
	return true


func _check_restored_orders(s: WorldState, row: Dictionary) -> void:
	for invalid in [null, "not an order", {"due":null}, {"net":101}, {"target":"unknown-town"},
			{"target":row.origin}, {"due":row.issued - 1}, {"id":"another-good"}]:
		var damaged := s.duplicate_state()
		var bad: Variant = invalid
		if invalid is Dictionary:
			bad = row.merged(invalid, true)
		damaged.purchases[row.id].freight = bad
		var restored: WorldState = SaveGame.deserialize(SaveGame.serialize(damaged, WorldClock.new(s.jdn)), db).state
		check(not restored.purchases[row.id].has("freight") and restored.goods == s.goods and restored.coins == s.coins, "invalid terms discarded")
	var missing := s.duplicate_state()
	missing.goods.erase(row.id)
	var back: WorldState = SaveGame.deserialize(SaveGame.serialize(missing, WorldClock.new(s.jdn)), db).state
	check(Freight.active(back).is_empty(), "a missing lot cannot reserve a contract")
	var duplicate := s.duplicate_state()
	var other := "silk" if row.id != "silk" else "pepper"
	duplicate.goods[other] = 1
	duplicate.purchases[other] = s.purchases[row.id].duplicate(true)
	duplicate.purchases[other].freight.id = other
	back = SaveGame.deserialize(SaveGame.serialize(duplicate, WorldClock.new(s.jdn)), db).state
	var live := back.purchases.values().filter(func(lot): return lot.has("freight"))
	check(live.size() == 1 and back.goods == duplicate.goods, "one live order without deleting cargo")
