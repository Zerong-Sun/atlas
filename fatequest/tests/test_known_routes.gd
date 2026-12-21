extends SceneTree

const Routes = preload("res://core/world/known_routes.gd")

var db := ContentDb.new()
var travel := Travel.new(db, EffectExecutor.new())
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func fresh() -> WorldState:
	var s := WorldState.new()
	s.city = "kinsay"
	s.jdn = GameDate.from_gregorian(1292, 5, 1).jdn
	s.coins = 1000000
	return s


func benchmark() -> void:
	var s := fresh()
	for route in db.get_table("routes"):
		s.revealed[route.id] = 1
	var edges := Routes.graph(travel, s)
	for dest in ["tanpiju", "sofala", "london"]:
		var then := Time.get_ticks_msec()
		var plans := Routes.offers(travel, s, dest, edges, true)
		print("FULL MAP ", dest, " routes=", plans.size(), " ms=", Time.get_ticks_msec() - then)
		check(not plans.is_empty(), dest)
		for coins in [1000000, 0]:
			s.coins = coins
			then = Time.get_ticks_msec()
			var hint := Routes.toward(travel, s, dest)
			print("GUIDE ", dest, " purse=", coins, " kind=", hint.kind, " ms=", Time.get_ticks_msec() - then)
		s.coins = 1000000


func _road(id: String, a: String, b: String, cost: int, days: int) -> Dictionary:
	return {"id":id, "from":a, "to":b, "reverse":false, "kind":"land",
		"cost":cost, "days":days, "modes":["foot"]}


func _fixture(s: WorldState, roads: Array) -> Travel:
	var data := ContentDb.new()
	data.by_id = db.by_id.duplicate()
	data.tables.routes = roads
	for road in roads:
		data.by_id[road.id] = road
		s.revealed[road.id] = 1
	return Travel.new(data, EffectExecutor.new())


func connections() -> void:
	var s := fresh()
	var first := _road("r1", "kinsay", "fuju", 100, 10)
	first.modes = ["horse", "foot"]
	var second := _road("r2", "fuju", "zayton", 100, 10)
	var last := _road("r3", "zayton", "chamba", 100, 10)
	var net := _fixture(s, [last, second, first])
	s.coins = 700
	var edges := Routes.graph(net, s)
	var snapshot := SaveGame.serialize(s, WorldClock.new(s.jdn))
	var choices := Routes.offers(net, s, "chamba", edges, true)
	check(choices.size() == 2, "keep fast and cheap modes")
	check(choices.front().cost == 700 and choices.back().cost == 300, "three fares")
	check(choices.front().days < choices.back().days, "time tradeoff")
	check(choices == Routes.offers(net, s, "chamba", edges, true), "stable quotes")
	check(snapshot == SaveGame.serialize(s, WorldClock.new(s.jdn)), "preview changes nothing")
	s.coins -= 1
	var hint := Routes.toward(net, s, "chamba")
	check(hint.mode == "foot" and hint.options.size() == 1, "do not spend the onward fare")
	s.jdn = GameDate.from_gregorian(1292, 12, 20).jdn
	second.season = {"open":[2]}
	var plan: Dictionary = Routes.offers(net, s, "chamba", edges, true).front()
	var opening := GameDate.from_gregorian(1293, 2, 1).jdn
	check(plan.legs[1].wait == opening - s.jdn - 14 and plan.days == opening - s.jdn + 28, "season after transfer across year")
	s.city = "chamba"
	check(Routes.toward(net, s, "kinsay").kind == "blocked", "no reverse travel")
	s.city = "kinsay"
	s.revealed.clear()
	for id in ["r1", "r2", "r3"]:
		check(Routes.toward(net, s, "chamba").kind == "ask", "do not imply unknown roads")
		check(Routes.ask(net, s, "chamba") and s.revealed.get(id) == 1, "one new edge " + id)
	check(not Routes.ask(net, s, "chamba") and Routes.toward(net, s, "chamba").kind == "depart", "no repeated enquiry")


func preparation() -> void:
	var s := fresh()
	var r := _road("direct", "kinsay", "zayton", 1300, 60)
	var a := _road("short", "kinsay", "fuju", 100, 10)
	var b := _road("onward", "fuju", "zayton", 100, 10)
	var net := _fixture(s, [r, a, b])
	check(Routes.toward(net, s, "zayton").route == "direct", "fewest stops first")
	s.coins = 500
	check(Routes.toward(net, s, "zayton").route == "short", "affordable detour")
	r.season = {"open":[6]}
	var step := Routes.toward(net, s, "zayton")
	check(step.kind == "prepare" and step.gap == 800 and step.opens == 6, "closed direct passage retained")
	check(step.options.front().stop == "fuju", "offer open alternative too")
	net.executor.execute(s, [{"op":"day_work", "value":step.work, "reason":"prepare"}])
	check(net.depart(r, step.mode, s, Rng.new("known")).ok, "work then pay real fare")
	s = fresh()
	net = _fixture(s, [r])
	s.goods = {"silk":50}
	step = Routes.toward(net, s, "zayton")
	check(step.entry == "market" and step.work.is_empty(), "unload before waiting")
	s.goods.clear()
	r.modes = ["post"]
	step = Routes.toward(net, s, "zayton")
	check(step.kind == "blocked" and "travel.needs_item:it-paiza" in step.reasons, "explain missing tablet despite closed season")
	s.items.append("it-paiza")
	check(Routes.toward(net, s, "zayton").entry == "work", "permit supplied")
	s.active_event = "pending"
	check(Routes.toward(net, s, "zayton").kind == "resume", "finish pending story first")


func cargo_and_exits() -> void:
	var s := fresh()
	s.city = "fuju"
	s.revealed["rt-fuju-zayton"] = 1
	s.goods = {"silk":11}
	var hint := Routes.toward(travel, s, "zayton")
	check(hint.entry == "market" and "travel.cargo_over:1" in hint.reasons, "unload only the excess above caravan capacity")
	s.goods.silk -= 1
	hint = Routes.toward(travel, s, "zayton")
	check(hint.kind == "depart" and hint.mode == "caravan", "ten bales can leave on the caravan")
	var before := SaveGame.serialize(s, WorldClock.new(s.jdn))
	for target in ["", "invalid", s.city]:
		hint = Routes.toward(travel, s, target)
		check(hint.kind == "blocked" and hint.entry == "bag", "no departure for invalid or local target")
		check(not Routes.ask(travel, s, target), "no dead-end enquiry")
	check(before == SaveGame.serialize(s, WorldClock.new(s.jdn)), "blocked exits do not change progress")
	s = fresh()
	s.coins = 0
	var net := _fixture(s, [_road("free", "kinsay", "fuju", 0, 1)])
	check(Routes.toward(net, s, "fuju").kind == "depart", "free ticket remains valid at zero coins")


func seasonal_connections() -> void:
	# Both ports can reach Champa in October. Recommending the other port
	# while the shipping lanes are closed makes the next guide send us back.
	for port in ["fuju", "zayton"]:
		var s := fresh()
		s.city = port
		for id in ["rt-fuju-zayton", "rt-chamba-fuju", "rt-chamba-zayton", "rt-mien-chamba"]:
			s.revealed[id] = 1
		var step := Routes.toward(travel, s, "mien")
		check(step.kind == "prepare" and step.destination == "chamba" and step.opens == 10, port + " waits locally")
		check(not step.options.is_empty() and step.options.front().legs[1].wait > 0, port + " alternate crossing still visible")
		if step.kind != "prepare":
			continue
		travel.executor.execute(s, [{"op":"day_work", "value":step.work, "reason":"prepare"}])
		step = Routes.toward(travel, s, "mien")
		check(step.kind == "depart" and step.destination == "chamba", port + " departs after waiting")
		var plan: Dictionary = step.options.front()
		var leg: Dictionary = plan.legs.front()
		travel.executor.project_stop(s, step.destination, s.coins - leg.quote.cost, s.jdn + leg.quote.days)
		step = Routes.toward(travel, s, "mien")
		check(step.kind == "depart" and step.destination == "mien", port + " onward from Champa")

	# A shorter trip isn't a reason to wait if the transfer needs a permit.
	var s := fresh()
	var closed := _road("a", "kinsay", "fuju", 100, 10)
	closed.season = {"open":[10]}
	var transfer := _road("b", "fuju", "mien", 100, 10)
	transfer.modes = ["post"]
	var other := _road("c", "kinsay", "zayton", 100, 10)
	var onward := _road("d", "zayton", "chamba", 100, 10)
	var last := _road("e", "chamba", "mien", 100, 10)
	var net := _fixture(s, [closed, transfer, other, onward, last])
	var hint := Routes.toward(net, s, "mien")
	check(hint.kind == "depart" and hint.route == "c", "avoid a closed passage with a hard gate downstream")
	transfer.modes = ["foot"]
	onward.to = "mien"
	hint = Routes.toward(net, s, "mien")
	check(hint.kind == "depart" and hint.route == "c", "open passage wins on equal stops")


func _init() -> void:
	db.load_all()
	connections()
	preparation()
	cargo_and_exits()
	seasonal_connections()
	benchmark()
	print("KNOWN ROUTES failures=", failures)
	quit(int(failures > 0))
