extends RefCounted

## Work is quoted from a frozen local scene. Only a completed, still current
## commission spends a day. An apprentice travels on the actual next leg.
const ROLES := ["cartographer","steppe","merchant","polo","scribe","healer","translator","pilgrim-scholar","battuta"]
const STEPS := ["paid","teach","meet","credit","spent","gift"]
const CREDIT := 300

static func role(s: WorldState) -> String:
	return str(s.character.get("archetype_id", ""))

static func helper_key(db: ContentDb, city: String) -> String:
	var band: String = db.get_record(city).get("band","china")
	return "craft.helper.%s.%d" % [band,absi(city.hash())%4]


static func kind(job: String) -> String:
	if job in ["cartographer","steppe"]:
		return "chart"
	if job in ["merchant","polo"]:
		return "trade"
	return "order"

static func valid(id: String) -> bool:
	var p := id.split(".")
	return p.size() == 4 and p[0] == "craft" and p[1] in ROLES and p[2] in STEPS and not p[3].is_empty()

static func key(job: String, step: String, origin: String) -> String:
	return "craft.%s.%s.%s" % [job,step,origin]

static func finished(s: WorldState) -> bool:
	for step in ["paid","teach"]:
		if s.flags.has("field." + key(role(s),step,s.city)):
			return true
	return false

static func waiting(s: WorldState) -> String:
	var prefix := "craft.wait." + s.city + "."
	for id in s.flags:
		if str(id).begins_with(prefix):
			return str(id).trim_prefix(prefix)
	return ""

static func credit(s: WorldState) -> bool:
	return s.flags.has("craft.ticket." + s.city)

static func _note(job: String, step: String, origin: String, source := "") -> Dictionary:
	return {"op":"field_note","id":key(job,step,origin),"receipt":step != "spent","source":source,"reason":"craft-"+step}

static func _flag(id: String, set_it := true) -> Dictionary:
	return {"op":"flag" if set_it else "unflag","value":id,"reason":"craft-arrangement"}

static func departure(s: WorldState, dest: String, used: int) -> Array:
	var fx := []
	var follow := "craft.follow." + s.city
	if s.flags.has(follow):
		fx.append(_flag(follow,false))
		fx.append(_flag("craft.wait."+dest+"."+s.city))
	if used > 0:
		var prefix := "craft.payer."+s.city+"."
		for id in s.flags:
			if str(id).begins_with(prefix):
				fx.append(_note(role(s),"spent",str(id).trim_prefix(prefix),dest))
				fx.append(_flag(id,false))
				break
		fx.append(_flag("craft.ticket."+s.city,false))
	return fx

static func redeem(s: WorldState, executor: EffectExecutor, origin: String, ticket: bool) -> bool:
	if origin.is_empty() or not CityLife.blocked_reason(s).is_empty() or waiting(s) != origin or role(s) not in ROLES:
		return false
	if ticket and credit(s):
		return false
	var fx := [_flag("craft.wait."+s.city+"."+origin,false), _note(role(s),"credit" if ticket else "gift",origin)]
	if ticket:
		fx.append(_flag("craft.ticket."+s.city))
		fx.append(_flag("craft.payer."+s.city+"."+origin))
	else:
		fx.append({"op":"coins","value":150,"reason":"craft-apprentice"})
	return executor.execute(s,fx).rejected.is_empty()

## The chart uses compass bearings, not screen coordinates or the order of
## route records. Zero means north. Longitude shrinks at higher latitudes.
static func bearing(a: Array, b: Array) -> int:
	var x := wrapf(float(b[0])-float(a[0]),-180.0,180.0) * cos(deg_to_rad((float(a[1])+float(b[1]))*.5))
	return posmod(roundi(atan2(x,float(b[1])-float(a[1])) / (PI/4)),8)

static func destinations(net: Travel, s: WorldState) -> Array:
	var out := []
	for road in net.routes_from(s.city):
		var stop := net.other_end(road,s.city)
		if not stop.is_empty():
			out.append({"route":road.id,"city":stop,"known":net.is_route_known(road,s)})
	out.sort_custom(func(a,b): return not a.known and b.known)
	return out

static func offer(net: Travel, s: WorldState, route := "") -> Dictionary:
	var job := role(s)
	if job not in ROLES or not CityLife.blocked_reason(s).is_empty() or finished(s):
		return {}
	var city := net.db.get_record(s.city)
	if not city.has("coord"):
		return {}
	var seed_number := absi((s.seed+"|"+s.city+"|"+job).hash())
	var q := {"city":s.city,"job":job,"kind":kind(job),"date":s.jdn,"seed":seed_number,"route":""}
	match q.kind:
		"chart":
			var links := destinations(net,s)
			if links.is_empty(): return {}
			var road := net.db.get_record(links[0].route if route.is_empty() else route)
			var stop := net.other_end(road,s.city)
			if stop.is_empty(): return {}
			q.route = road.id
			q.stop = stop
			q.direction = bearing(city.coord, net.db.get_record(stop).coord)
			q.turns = 1 + seed_number % 3
		"trade":
			var goods: Array = city.get("market",{}).get("goods",[])
			if goods.is_empty():
				# A passing trader can still offer a consignment in a town
				# without a permanent market.
				goods = ["silk","tea","porcelain"]
			q.good = goods[seed_number % goods.size()]
			var market := Market.new(net.db)
			var price := market.buy_price(net.db.get_record(q.good),city,s.jdn,s.seed)
			q.ask = maxi(200,price + (-100 if job == "polo" else 100))
			q.limit = 50 * (1 + (seed_number/7)%3)
			q.sign = 1 if job == "polo" else -1
			q.weight = 8 + seed_number%5
			q.seal = (seed_number/13)%3
			q.sound = (seed_number/5)%3
		"order":
			q.order = [0,1,2]
			q.order = Rng.new(str(seed_number)).shuffle(q.order)
			if q.order == [0,1,2]:
				q.order.reverse()
	return q

static func lot(q: Dictionary, index: int) -> Dictionary:
	var type := posmod(index-int(q.sound),3)
	return {"weight":q.weight-int(type==1), "seal":(q.seal+int(type==2))%3}

static func pay(q: Dictionary, work: Dictionary) -> int:
	match q.kind:
		"chart":
			if work.get("turns") != 0 or work.get("direction") != q.direction or work.get("pins") != [0,1,2]:
				return 0
		"trade":
			var rounds: Variant = work.get("round",0)
			var margin: Variant = work.get("margin",-1)
			if not (rounds is int and rounds in [0,1,2] and margin is int):
				return 0
			# A second refusal settles at the original asking price.
			if rounds == 2 and margin != 0:
				return 0
			if work.get("selected") != q.sound or work.get("weights") != q.weight \
					or not work.get("inspected") is Array or q.sound not in work.inspected \
					or margin < 0 or margin > q.limit or margin%50 != 0:
				return 0
			return 150 + maxi(0,margin-50*rounds)
		"order":
			if work.get("order") != [0,1,2]: return 0
		_: return 0
	return 250

static func settle(net: Travel, s: WorldState, q: Dictionary, work: Dictionary, teach: bool) -> bool:
	if q.is_empty() or not q.get("route") is String or offer(net,s,q.route) != q:
		return false
	var fee := pay(q,work)
	if fee <= 0: return false
	var receipt := _note(q.job,"teach" if teach else "paid",s.city,q.get("stop",q.get("good","")))
	if q.kind == "trade":
		receipt["deal"] = q.ask + q.sign * work.margin
	var fx := [
		{"op":"days","value":1,"reason":"craft-work"},
		{"op":"coins","value":fee-(100 if teach else 0),"reason":"craft-fee"},
		receipt,
		{"op":"reputation","value":2 if teach else 1,"reason":"craft-reputation"}]
	if teach:
		fx.append(_flag("craft.follow."+s.city))
	if q.kind == "chart":
		fx.append({"op":"reveal_route","value":q.route,"level":3,"reason":"craft-chart"})
		fx.append({"op":"reveal_city","value":q.stop,"level":2,"reason":"craft-chart"})
	var city := net.db.get_record(s.city)
	match q.job:
		"steppe":
			var mark := Travel.Company.road_key(net.db.get_record(q.route),"ask")
			if not s.flags.has(mark): fx.append(_flag(mark))
		"healer":
			fx.append({"op":"vitality","value":3,"reason":"craft-rest"})
		"translator","pilgrim-scholar":
			fx.append({"op":"etiquette","scope":city.culture,"value":1,"reason":"craft-custom"})
		"scribe","battuta":
			fx.append({"op":"reputation","scope":"band","id":city.band,"value":1,"reason":"craft-account"})
	var result := net.executor.execute(s,fx)
	if not result.rejected.is_empty(): return false
	if q.kind == "trade" and city.has("market"):
		Market.new(net.db).inquire(s,s.city,q.good,"inspect")
	return true
