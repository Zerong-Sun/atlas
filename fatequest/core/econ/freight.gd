extends RefCounted

## One buyer guarantees the net proceeds of ONE paid unit, across quote
## periods. The lot remains ordinary cargo subject to theft and spoilage.
const FITTING := 550
const GRACE := 7
const EXPRESS_GRACE := 1
const EXPRESS_PREMIUM := 300
const LETTER_PREMIUM := 200


# A bad or obsolete contract must not hide the rest of the cargo on load.
# Keep expired slips for the market's late notice. Only one can be live.
static func restore(state: WorldState, db: ContentDb) -> void:
	var live := false
	for gid in state.purchases.keys():
		if not state.purchases[gid] is Dictionary:
			state.purchases.erase(gid)
			continue
		var basis: Dictionary = state.purchases[gid]
		if not basis.has("freight"):
			continue
		var order: Variant = basis.freight
		# Losing a damaged optional rider must not void a valid ordinary contract.
		if order is Dictionary and order.has("fitting_due") and not valid_terms(order,gid,state.jdn):
			order.erase("fitting_due")
		if not valid_terms(order, gid, state.jdn) or not _backed(state, gid, basis, db):
			basis.erase("freight")
		elif order.due >= state.jdn:
			if live:
				basis.erase("freight")
			live = true


static func _backed(state: WorldState, gid: String, basis: Dictionary, db: ContentDb) -> bool:
	if not basis.get("bought") is int or basis.bought < 1 or not basis.get("unit") is int:
		return false
	if basis.bought > state.goods.get(gid, 0):
		return false
	if db == null:
		return true
	var order: Dictionary = basis.freight
	return db.get_record(gid).has("bulk") and db.get_record(order.origin).has("market") \
		and db.get_record(order.target).has("market")


static func valid_terms(order: Variant, gid: String, today: int) -> bool:
	if not order is Dictionary or order.get("id") != gid:
		return false
	if order.has("fitting_due") and (order.get("sample") != true or not order.fitting_due is int \
			or not order.get("issued") is int or order.fitting_due <= order.issued \
			or order.fitting_due > order.issued + 9 or not order.get("due") is int or order.fitting_due > order.due):
		return false
	for place in ["origin", "target"]:
		if not order.get(place) is String or order[place].is_empty():
			return false
	if order.has("sample") and (order.sample != true or gid != "glass-bead" \
			or order.origin != "milan" or order.target != "genoa"):
		return false
	for key in ["issued", "due", "net", "days"]:
		if not order.get(key) is int:
			return false
	return order.origin != order.target and order.issued > 0 and order.issued <= today \
		and order.days > 0 and (order.due - order.issued - order.days) in [GRACE, EXPRESS_GRACE] \
		and order.net > 0 and order.net % Market.Silver.STEP == 0


static func guaranteed(order: Dictionary, arrival: int) -> int:
	if arrival > order.due:
		return 0
	return int(order.net) + (FITTING if arrival <= order.get("fitting_due",-1) else 0)


static func active(state: WorldState) -> Dictionary:
	for basis in state.purchases.values():
		var order: Dictionary = basis.get("freight", {})
		if not order.is_empty() and int(order.due) >= state.jdn:
			return order
	return {}


## Price a direct run by the cheapest open passage. Picking a more expensive
## transport or making detours does not increase the buyer's payment.
static func offers(market: Market, state: WorldState) -> Array:
	if not active(state).is_empty() or not CityLife.blocked_reason(state).is_empty():
		return []
	var city := market.db.get_record(state.city)
	if not city.has("market"):
		return []
	var legs := {}
	for leg in market.departures(city, state, state.jdn):
		var prior: Dictionary = legs.get(leg.city.id, {})
		if prior.is_empty() or leg.fare < prior.fare or (leg.fare == prior.fare and leg.days < prior.days):
			legs[leg.city.id] = leg
	var stock := market.stock(city)
	stock.sort_custom(func(a, b):
		return market.buy_price(a, city, state.jdn, state.seed) < market.buy_price(b, city, state.jdn, state.seed))
	var held := []
	for gid in state.goods:
		var basis: Dictionary = state.purchases.get(gid, {})
		if basis.get("origin") == state.city and basis.get("bought", 0) > 0 and not basis.has("granted"):
			held.append(market.db.get_record(gid))
	var rows := []
	for leg in legs.values():
		for good in held:
			var cost := int(state.purchases[good.id].unit)
			var row := offer(market, state, city, leg, good, cost, true)
			if row.margin > 0:
				rows.append(row)
		# Rotate among affordable staples. A fresh written bid also opens
		# its particular lot, even if it isn't on this fortnight's shortlist.
		var pool := []
		for good in stock:
			if state.goods.has(good.id) or leg.room < good.bulk:
				continue
			var check := market.can_buy(good, city, state, state.jdn)
			if not check.ok or check.price + leg.fare > state.coins:
				continue
			var row := offer(market, state, city, leg, good, check.price, false)
			if row.letter:
				rows.append(row)
			elif pool.size() < 3:
				pool.append(row)
		if not pool.is_empty():
			var rotation := ("%s/%s/%s" % [state.seed, city.id, leg.city.id]).hash() + state.jdn / Market.QUOTE_DAYS
			rows.append(pool[rotation % pool.size()])
	rows.sort_custom(func(a, b): return a.margin > b.margin)
	return rows


static func offer(market: Market, state: WorldState, city: Dictionary, leg: Dictionary,
		good: Dictionary, cost: int, held: bool) -> Dictionary:
	var ask := market.buy_price(good, city, state.jdn, state.seed)
	var mail := Market.latest(state, leg.city.id, good.id, ["letter"])
	var letter := not mail.is_empty() and Market.fresh(mail, state.jdn)
	var premium := 150 + 50 * clampi(int(leg.days) / 5 + int(leg.risk), 0, 15)
	var floor_net := ask + int(leg.fare) + premium + (LETTER_PREMIUM if letter else 0)
	return {"id":good.id, "origin":city.id, "target":leg.city.id, "issued":state.jdn,
		"due":state.jdn + int(leg.days) + GRACE, "net":floor_net, "held":held, "letter":letter,
		"cost":cost, "fare":leg.fare, "mode":leg.mode, "route":leg.route, "days":leg.days, "risk":leg.risk,
		"margin":floor_net - cost - int(leg.fare)}


static func express(row: Dictionary) -> Dictionary:
	var urgent := row.duplicate()
	urgent.due = row.issued + row.days + EXPRESS_GRACE
	urgent.net += EXPRESS_PREMIUM
	urgent.margin += EXPRESS_PREMIUM
	return urgent


## Revalidate the complete quote on press, including purse and road access.
static func sign(market: Market, state: WorldState, row: Dictionary, urgent := false) -> Array:
	if row not in offers(market, state):
		return []
	var out := []
	if not row.held:
		out = market.buy_effects(market.db.get_record(row.id), market.db.get_record(state.city), state.jdn, state.seed)
	out.append({"op":"freight", "id":row.id, "value":express(row) if urgent else row.duplicate(), "reason":"signed-freight"})
	return out
