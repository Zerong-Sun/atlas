class_name Market
extends RefCounted

## Quotes stay fixed for a fortnight. Persistent local orders give two nearby
## towns a reason to trade without making waiting in one town profitable.
const Freight = preload("res://core/econ/freight.gd")
const QUOTE_DAYS := 14
const POSTAGE := 50
const LETTER_DELAY := 2
const Notebook = preload("res://core/world/notebook.gd")
const PRICED := ["seen", "verified", "letter"]
const GUESSES := ["guess_high", "guess_low"]
const REPORTS := ["reported_high", "reported_low"]

## Money is integer fen throughout — 1/100 of a coin. No floats touch a purse.
const Silver = preload("res://core/econ/silver.gd")
const FEN := Silver.UNIT

## Currency zones. Crossing one costs you (GDD §9.3): a merchant who trades
## across the Silk Road bleeds a few percent at every money-changer.
const CURRENCY_BY_BAND := {
	"europe": "ducat",
	"maghreb": "dinar",
	"swahili": "dinar",
	"west_asia": "dinar",
	"central_asia": "dirham",
	"steppe": "silver-ingot",
	"china": "cash",
	"india": "dinar",
	"maritime_asia": "dinar",
}
const EXCHANGE_LOSS := 0.06


var db: ContentDb
var _orders := {}
var _contracts := {}


func _init(p_db: ContentDb) -> void:
	db = p_db
	# Use the actual delivery effects, never the translated price or the
	# alternative day's wage. The floor holds across quote periods.
	for event in db.get_table("events"):
		if not event.id.begins_with("ev-order-"):
			continue
		for choice in event.choices:
			var good := str(choice.get("needs", {}).get("has_good", ""))
			if good.is_empty():
				continue
			var payment := 0
			var quantity := 0
			for effect in choice.effects:
				if effect.op == "coins":
					payment += int(effect.value)
				elif effect.op == "goods" and effect.id == good:
					quantity -= int(effect.value)
			if quantity <= 0 or payment <= 0:
				continue
			var minimum := Silver.up((payment + quantity - 1) / quantity)
			for city in event.when.cities:
				if not _contracts.has(city):
					_contracts[city] = {}
				_contracts[city][good] = maxi(minimum, order_price(city, good))


func order_price(city: String, good: String) -> int:
	return _contracts.get(city, {}).get(good, 0)


# ------------------------------------------------------------------ pricing

## How much this city wants this good: 0 = it makes the stuff, 1 = ordinary
## distance, 2 = high demand.
func demand_tier(good: Dictionary, city: Dictionary) -> int:
	var band := String(city.get("band", ""))
	var origin: Array = good.get("origin", [])
	if band in origin or String(city.get("id", "")) in origin \
			or good.id in city.get("market", {}).get("supply", []):
		return 0
	if band in (good.get("hot", {}).get("bands", []) as Array):
		return 2
	return 1


## A town pays extra for one everyday good stocked by its own region.
## Keep that order fixed across time and saves, on both sides of the spread.
func local_order(city: Dictionary) -> String:
	var id := String(city.get("id", ""))
	if not _orders.has(id):
		var candidates: Array[String] = []
		for g in stock(city):
			if int(g.base[0]) <= 4000 and demand_tier(g, city) == 0:
				candidates.append(g.id)
		candidates.sort()
		_orders[id] = "" if candidates.is_empty() else candidates[id.hash() % candidates.size()]
	return _orders[id]


## Mid price in fen, before spread. Deterministic in (city, good, day).
func mid_price(good: Dictionary, city: Dictionary, jdn: int, seed: String) -> int:
	var tier := demand_tier(good, city)
	var band_range: Array = good.get("base", [100, 200])
	match tier:
		1: band_range = good.get("far", [200, 300])
		2: band_range = good.get("hot", {}).get("range", [800, 1000])

	var lo := int(band_range[0])
	var hi := int(band_range[1])

	var period := floori(float(jdn) / QUOTE_DAYS)
	var rng := Rng.new("%s:price:%s:%s:%d" % [seed, city.id, good.id, period])
	var price := lo + int(round(float(hi - lo) * rng.next()))
	if tier == 0 and local_order(city) == good.id:
		price = roundi(price * 1.50)
	return price


## What the player pays. The spread is the merchant's cut and always works
## against you in both directions.
func buy_price(good: Dictionary, city: Dictionary, jdn: int, seed: String) -> int:
	var spread := float(city.get("market", {}).get("spread", 0.2))
	var ask := Silver.price(roundi(mid_price(good, city, jdn, seed) * (1.0 + spread * 0.5)))
	return maxi(ask, order_price(city.id, good.id))


func sell_price(good: Dictionary, city: Dictionary, jdn: int, seed: String) -> int:
	var spread := float(city.get("market", {}).get("spread", 0.2))
	# When a local order lifts the ask, use the same implied midpoint
	# for the bid. Otherwise the two sides can be a factor of two apart.
	var mid := maxf(mid_price(good, city, jdn, seed), order_price(city.id, good.id) / (1.0 + spread * 0.5))
	return Silver.price(roundi(mid * (1.0 - spread * 0.5)))


## One source of truth for the market screen, route hints and sale effects.
func proceeds(good: Dictionary, city: Dictionary, jdn: int, seed: String,
		from_band: String) -> Dictionary:
	var gross := sell_price(good, city, jdn, seed)
	var cut := exchange_penalty(from_band, city.band, gross) if not from_band.is_empty() else 0
	return {"gross": gross, "cut": cut, "net": gross - cut}


## The guarantee is net of exchange. A stronger spot market still wins.
func sale_quote(good: Dictionary, city: Dictionary, jdn: int, seed: String, basis: Dictionary) -> Dictionary:
	var quote := proceeds(good, city, jdn, seed, str(basis.get("band", "")))
	var order: Dictionary = basis.get("freight", {})
	quote["delivery"] = order.get("target") == city.id and int(order.get("due", 0)) >= jdn \
		and basis.get("bought", 0) > 0 and order.get("id") == good.id
	quote["blocked"] = not quote.delivery and int(basis.get("granted", {}).get(city.id, 0)) > 0
	quote["top_up"] = maxi(0, Freight.guaranteed(order,jdn) - int(quote.net)) if quote.delivery else 0
	quote.net += quote.top_up
	return quote


## Only quote direct roads available now. Keep enough money and room for this
## lot. The buyer's price is today's, never a peek at the future random stream.
func departures(city: Dictionary, state: WorldState, jdn: int) -> Array:
	var travel := Travel.new(db, EffectExecutor.new())
	var month := WorldClock.new(jdn).month()
	var out := []
	for road in travel.routes_from(city.id):
		if not travel.is_route_known(road, state):
			continue
		var target := db.get_record(travel.other_end(road, city.id))
		if not target.has("market"):
			continue
		for mode in road.modes:
			var q := travel.availability(road, state, month, mode)
			if q.ok:
				out.append({"city": target, "fare": travel.fare(road,mode,state,true,jdn),
					"passage": travel.fare(road,mode,state,false,jdn), "room": q.cargo_capacity - q.cargo_used,
					"mode":mode, "days":q.days, "risk":q.risk, "route":road.id})
	return out


## Only a current written or firsthand quote supplies a price. Rumours and
## personal guesses can be checked at the destination but never supply numbers.
static func fresh(row: Dictionary, today: int) -> bool:
	return int(row.jdn) <= today and int(row.jdn) / QUOTE_DAYS == today / QUOTE_DAYS


static func latest(state: WorldState, target: String, good: String, media: Array = []) -> Dictionary:
	for i in range(state.notebook.size() - 1, -1, -1):
		var row: Dictionary = state.notebook[i]
		if row.kind == "quote" and row.source == target and row.id == good \
				and (media.is_empty() or row.medium in media):
			return row
	return {}


## Compare a dated bid with the marginal cost and the whole cheapest leg.
## No future price is sampled. Do not assume a free berth on a smaller cart.
func comparison(state: WorldState, good: Dictionary, row: Dictionary) -> Dictionary:
	var origin := db.get_record(state.city)
	var target := db.get_record(row.source)
	if not fresh(row,state.jdn) or row.medium not in PRICED or row.id != good.id \
			or not target.has("market") or good not in stock(origin) or cargo_free(state) < good.bulk:
		return {}
	var passage := -1
	var loaded := -1
	var cost := buy_price(good,origin,state.jdn,state.seed)
	for leg in departures(origin,state,state.jdn):
		if leg.city.id != target.id:
			continue
		if passage < 0 or leg.passage < passage:
			passage = leg.passage
		if leg.room >= good.bulk and (loaded < 0 or leg.fare < loaded):
			loaded = leg.fare
	if loaded < 0 or cost + loaded > state.coins:
		return {}
	var net: int = row.choice - exchange_penalty(origin.band,target.band,row.choice) - cost
	return {"extra":net-loaded+passage,"dedicated":net-loaded,"fare":loaded}


func correspondents(state: WorldState) -> Array[String]:
	var out: Array[String] = []
	var travel := Travel.new(db, EffectExecutor.new())
	for road in travel.routes_from(state.city):
		if travel.is_route_known(road, state):
			var target := travel.other_end(road, state.city)
			if target not in out and db.get_record(target).has("market"):
				out.append(target)
	return out


func _record(state: WorldState, medium: String, target: String, good: String, amount: int) -> void:
	var row := Notebook.entry("quote", good, state.city, state.jdn, amount, target)
	row["medium"] = medium
	EffectExecutor.new().remember_quote(state, row)


func inquire(state: WorldState, target: String, id: String, action: String) -> bool:
	var city := db.get_record(state.city)
	var good := db.get_record(id)
	if not CityLife.blocked_reason(state).is_empty() or not city.has("market") or not good.has("base"):
		return false
	var old := latest(state, target, id, PRICED)
	var known := not old.is_empty() and fresh(old, state.jdn)
	if action == "inspect":
		if state.city != target or (known and old.medium != "letter"):
			return false
		var earlier := latest(state, target, id, REPORTS + GUESSES + ["letter"])
		var medium := "verified" if not earlier.is_empty() else "seen"
		_record(state, medium, target, id, sell_price(good, city, state.jdn, state.seed))
		return true
	if known or target not in correspondents(state) or good not in stock(city):
		return false
	if action == "request":
		var post := latest(state, target, id, ["request", "letter"])
		if state.coins < POSTAGE or post.get("medium") == "request":
			return false
		var paid := EffectExecutor.new().execute(state, [{"op":"coins", "value":-POSTAGE, "reason":"market-letter"}])
		if not paid.rejected.is_empty():
			return false
		_record(state, action, target, id, 0)
		return true
	# Test an outside offer against the price I can buy at today. A merchant
	# quotes a direction, not a guaranteed profit after passage or exchange.
	var basis := buy_price(good, city, state.jdn, state.seed)
	var prior := latest(state, target, id, REPORTS if action == "ask" else GUESSES)
	if not prior.is_empty() and fresh(prior, state.jdn):
		return false
	if action == "ask":
		var high := sell_price(good, db.get_record(target), state.jdn, state.seed) > basis
		action = "reported_high" if high else "reported_low"
	elif action not in GUESSES:
		return false
	_record(state, action, target, id, basis)
	return true


func deliver_letters(state: WorldState) -> int:
	if not state.active_journey.is_empty() or state.life.get("deceased", false) or CityLife.retired(state):
		return 0
	var pending := {}
	for row in state.notebook:
		if row.kind != "quote":
			continue
		var key: String = row.source + "/" + row.id
		if row.medium == "request":
			pending[key] = row
		elif row.medium == "letter":
			pending.erase(key)
	var count := 0
	for row in pending.values():
		var target := db.get_record(row.source)
		var good := db.get_record(row.id)
		if not target.has("market") or not good.has("base") or state.jdn < row.jdn + LETTER_DELAY:
			continue
		_record(state, "letter", row.source, row.id, sell_price(good, target, state.jdn, state.seed))
		count += 1
	return count


func best_buyer(good: Dictionary, city: Dictionary, state: WorldState, jdn: int,
		offers: Array) -> Dictionary:
	var price := buy_price(good, city, jdn, state.seed)
	var best := {}
	for leg in offers:
		if leg.room < int(good.bulk) or price + int(leg.fare) > state.coins:
			continue
		var row := latest(state, leg.city.id, good.id, PRICED)
		if row.is_empty() or not fresh(row, jdn):
			continue
		var gross := int(row.choice)
		var net := gross - exchange_penalty(city.band, leg.city.band, gross)
		var margin := net - price - int(leg.fare)
		if margin > int(best.get("margin", 0)):
			best = {"city": leg.city.name, "fare": leg.fare, "net": net, "margin": margin}
	return best


## Selling into a different currency zone from where you bought loses on the
## exchange. Tracked per lot so the loss is real rather than notional.
func exchange_penalty(from_band: String, to_band: String, amount: int) -> int:
	var a: String = CURRENCY_BY_BAND.get(from_band, "dinar")
	var b: String = CURRENCY_BY_BAND.get(to_band, "dinar")
	if a == b:
		return 0
	return Silver.nearest(roundi(amount * EXCHANGE_LOSS))


# -------------------------------------------------------------------- cargo

func cargo_used(state: WorldState) -> int:
	var used := int(Travel.Wayside.wrapped(state))
	for gid in state.goods:
		var g := db.get_record(String(gid))
		used += int(g.get("bulk", 1)) * int(state.goods[gid])
	return used


func cargo_free(state: WorldState) -> int:
	return maxi(0, state.cargo_slots - cargo_used(state))


## Everything that blocks a purchase, phrased so the UI can say WHY (GDD §7.1).
func can_buy(good: Dictionary, city: Dictionary, state: WorldState, jdn: int) -> Dictionary:
	var reasons: Array[String] = []
	var price := buy_price(good, city, jdn, state.seed)
	if state.coins < price:
		reasons.append("trade.cannot_afford:%d" % int(price - state.coins))
	var bulk := int(good.get("bulk", 1))
	if cargo_free(state) < bulk:
		reasons.append("trade.no_cargo_room:%d" % bulk)
	for n in good.get("needs", []):
		if String(n) == "guarded" and not _has_guard(state):
			reasons.append("trade.needs_guard")
	return {"ok": reasons.is_empty(), "price": price, "reasons": reasons}


func _has_guard(_state: WorldState) -> bool:
	# Retainers land in P5; until then valuables travel at the player's risk
	# rather than being unbuyable.
	return true


# ------------------------------------------------------------------- orders

## Effects for a purchase. Trade goes through the effect executor like
## everything else — no system writes WorldState directly (ARCHITECTURE §2.1).
func buy_effects(good: Dictionary, city: Dictionary, jdn: int, seed: String) -> Array:
	return _purchase(good, city, buy_price(good, city, jdn, seed))


## Buying directly from the owner skips the retail markup. An outstanding
## local order is a floor, just as it is for retail stock. Quote the whole
## lot up front, including one-off imports that the stalls do not carry.
func story_offer(lot: Dictionary, state: WorldState) -> Dictionary:
	var city := db.get_record(state.city)
	var good := db.get_record(lot.id)
	var count := int(lot.quantity)
	if count <= 0 or not good.has("base") or not city.has("band"):
		return {}
	var bid := sell_price(good, city, state.jdn, state.seed)
	var unit := maxi(bid, order_price(city.id, good.id))
	var total := unit * count
	var bulk := int(good.bulk) * count
	var ask := 0
	if good.id in city.get("market", {}).get("goods", []):
		ask = buy_price(good, city, state.jdn, state.seed) * count
	var effects := []
	for i in count:
		effects.append_array(_purchase(good, city, unit))
	return {"total":total, "ask":ask, "bid":bid * count if city.has("market") else 0,
		"bulk":bulk, "fits":cargo_free(state) >= bulk, "effects":effects}


func _purchase(good: Dictionary, city: Dictionary, price: int) -> Array:
	var gid := String(good.get("id", ""))
	var why := "bought-%s-at-%s" % [gid, city.get("id", "")]
	return [
		{"op": "coins", "value": -price, "reason": why},
		{"op": "goods", "id": gid, "value": 1, "reason": why},
		# Order matters: `bought` averages against the new holding, so it must
		# run after `goods` has counted this unit.
		{"op": "bought", "id": gid, "value": price,
			"band": String(city.get("band", "")), "reason": why},
	]


## `basis` is this good's purchase record — `state.purchases[gid]`, shaped
## `{band, unit}`, plus `granted: {city_id -> count}` when any of the held
## units came from an event grant rather than a market buy. Pass it and the
## sale knows where the silver came from, what the lot cost, and whether the
## travel brake (GDD §9.2) gates the sale here.
##
## It used to be a bare `bought_band` supplied by the caller, and the one caller
## passed the band of the city doing the *selling* — so the comparison below was
## always band-against-itself and the money-changer never took a cut. A cost
## basis that the kernel records at purchase cannot be got wrong that way.
##
## An empty basis is legitimate: goods also arrive as event rewards. Such a sale
## pays no exchange penalty and is not a candidate for the epilogue's
## {richestTrade} — an assumed cost would put a number in the player's closing
## paragraph that no transaction ever produced.
func sell_effects(good: Dictionary, city: Dictionary, jdn: int, seed: String,
		basis: Dictionary = {}) -> Array:
	# The travel brake (GDD §9.2): units granted in this very city cannot be
	# flipped back to it at market price — free goods cost nothing, and
	# an ungated same-city resale turns every such bargain into a money mint.
	# Granted counts are per-city and survive market buys and other-city
	# grants (the scalar mark they replaced was laundered by one purchase);
	# pure market lots carry no grant and stay liquidatable at a spread loss.
	var quote := sale_quote(good, city, jdn, seed, basis)
	if quote.blocked:
		return []
	var net := int(quote.net)
	var loss := int(quote.cut)
	var gid := String(good.id)
	var why := "sold-%s-at-%s" % [gid, city.get("id", "")]
	var out: Array = [
		{"op": "goods", "id": gid, "value": -1, "reason": why, "delivered":quote.delivery},
		{"op": "coins", "value": net, "reason": why},
	]
	if quote.delivery and basis.freight.get("sample",false) and gid == "glass-bead" and city.id == "genoa":
		if basis.freight.has("fitting_due"):
			var result := "accepted" if jdn <= basis.freight.fitting_due else "borrowed"
			out.append({"op":"field_note","id":"visit.coast1."+result,"remember":true,"reason":"trial-sleeve"})
		out.append({"op":"field_note","id":"visit.coast1.delivered","remember":true,"receipt":true,"reason":"genoa-sample"})
	if loss > 0:
		out.append({"op": "flag", "value": "fl-paid-exchange", "reason": "money-changer-took-a-cut"})
	if basis.has("unit") and (quote.delivery or basis.get("granted", {}).is_empty()):
		out.append({"op": "trade", "id": gid, "value": net - int(basis["unit"]),
			"reason": why})
	return out


## Hazards of carrying goods, resolved once per leg of travel. This is half of
## the arbitrage brake: the other half is fares.
func travel_losses(state: WorldState, route: Dictionary, days: int, rng: Rng) -> Array:
	var effects: Array = []
	var risk := int(route.get("risk", 0))
	for gid in state.goods.keys():
		var g := db.get_record(String(gid))
		if g.is_empty():
			continue
		var r: Dictionary = g.get("risk", {})
		var spoil := float(r.get("spoil", 0.0)) * (float(days) / 30.0)
		if state.flags.has("trade.skill.merchant"):
			spoil *= 0.5
		var theft := float(r.get("theft", 0.0)) * (1.0 + 0.25 * float(risk))
		var lot := int(state.goods[gid])
		for i in lot:
			var f := rng.fork("loss:%s:%s:%d" % [route.get("id", "?"), gid, i])
			if spoil > 0.0 and f.next() < spoil:
				effects.append({"op": "goods", "id": String(gid), "value": -1,
					"reason": "spoiled-on-the-road", "chance": 1.0})
			elif theft > 0.0 and f.next() < theft:
				effects.append({"op": "goods", "id": String(gid), "value": -1,
					"reason": "stolen-on-the-road", "chance": 1.0})
	# A paid bundle belongs to this leg only. Preserve every loss roll so
	# packing one lot does not change which other lots would have been lost.
	var journey := state.active_journey
	if journey.get("tea_wrap",false) and journey.get("route") == route.get("id"):
		for i in effects.size():
			if effects[i].id == "tea" and effects[i].reason == "spoiled-on-the-road":
				effects.remove_at(i)
				break
	if journey.get("supplies", false) and journey.get("route") == route.get("id") and not effects.is_empty():
		effects.pop_front()
	return effects


## Goods this city trades, as records.
func stock(city: Dictionary) -> Array:
	var out: Array = []
	for gid in city.get("market", {}).get("goods", []):
		var g := db.get_record(String(gid))
		if not g.is_empty():
			out.append(g)
	# Present everyday lots before luxuries to all trade clients.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.base[0] < b.base[0])
	return out
