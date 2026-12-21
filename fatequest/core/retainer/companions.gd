extends RefCounted

## A paid service belongs to a particular road. Taking a different road
## neither uses it nor buys the same protection elsewhere.
const PRICES := {"ask": 50, "escort": 150, "supplies": 100}
const Stay = preload("res://core/city/city_life.gd")
const LEAVES := ["broken", "unpaid_or_unhappy", "contract_ended", "faith"]

## Each traveller has a specific errand at a neighbouring city. These are
## story destinations, independent of the player's goal and map knowledge.
const ERRANDS := {
	"tauris": {"guide":["ninive","well"], "interpreter":["baldacum","debt"], "porter":["ctesiphon","tools"]},
	"baldacum": {"guide":["tauris","sign"], "interpreter":["basora","letter"], "porter":["ninive","cloth"]},
	"ormus": {"guide":["kerman","well"], "interpreter":["baldacum","debt"], "porter":["camadi","cloth"], "sailor":["calatu","oar"]},
	"balc": {"guide":["sapurgan","sign"], "interpreter":["samarcanda","letter"], "porter":["taican","tools"]},
	"samarcanda": {"guide":["bochara","well"], "interpreter":["balc","debt"], "porter":["cascar","tools"]},
	"cascar": {"guide":["badashan","sign"], "interpreter":["cotan","letter"], "porter":["yarcan","cloth"]},
	"cotan": {"guide":["lop","well"], "interpreter":["yarcan","debt"], "porter":["pein","tools"]},
	"lop": {"interpreter":["cotan","letter"], "porter":["charchan","cloth"]},
	"sachiu": {"guide":["camul","well"], "interpreter":["campichu","debt"], "porter":["lop","cloth"]},
	"chandu": {"guide":["cacanfu","sign"], "interpreter":["chinangli","letter"], "porter":["cambaluc","tools"]},
	"cambaluc": {"guide":["tenduc","well"], "interpreter":["chandu","debt"], "porter":["cacanfu","cloth"]},
	"kinsay": {"guide":["suju","sign"], "interpreter":["zayton","letter"], "porter":["fuju","tools"]},
	"zayton": {"guide":["fuju","sign"], "interpreter":["kinsay","debt"], "porter":["tanpiju","cloth"], "sailor":["chamba","sail"]},
	"melibar": {"sailor":["maldive","oar"]},
}


static func errand(rec: Dictionary) -> Array:
	var home: String = rec.get("origin", {}).get("city", "")
	for role in rec.get("roles", []):
		var pair: Array = ERRANDS.get(home, {}).get(role, [])
		if not pair.is_empty() and not rec.has("teaches"):
			return pair
	return []


static func _mark(key: String, set_flag := true) -> Dictionary:
	return {"op":"flag" if set_flag else "unflag", "value":key, "reason":"company"}


static func road_key(route: Dictionary, action: String) -> String:
	return "party.road." + str(route.get("id", "")) + "." + action


static func ready(s: WorldState, route: Dictionary, action: String) -> bool:
	return bool(s.flags.get(road_key(route, action), false))


static func risk(s: WorldState, route: Dictionary, base: int) -> int:
	return maxi(0, base - int(ready(s, route, "ask")) - int(ready(s, route, "escort")))


static func consume(s: WorldState, route: Dictionary) -> Array:
	var effects := []
	for action in PRICES:
		if ready(s, route, action):
			effects.append(_mark(road_key(route, action), false))
	return effects


## A quote may go stale while another panel is open. Recheck the live
## route and leave enough money for at least one usable departure.
static func can_prepare(s: WorldState, travel, route: Dictionary, action: String) -> bool:
	if not PRICES.has(action) or not Stay.blocked_reason(s).is_empty() or ready(s, route, action):
		return false
	if action == "supplies" and s.goods.is_empty():
		return false
	var month := WorldClock.new(s.jdn).month()
	for mode in route.get("modes", []):
		var quote: Dictionary = travel.availability(route, s, month, mode)
		if quote.ok and quote.cost + int(PRICES[action]) <= s.coins:
			if action == "supplies" or int(quote.risk) > 0:
				return true
	return false


static func prepare(s: WorldState, executor: EffectExecutor, travel, route: Dictionary, action: String) -> bool:
	if not can_prepare(s, travel, route, action):
		return false
	return executor.execute(s, [
		{"op":"coins", "value":-int(PRICES[action]), "reason":"road-" + action},
		_mark(road_key(route, action)),
	]).rejected.is_empty()


static func status(s: WorldState, rid: String) -> String:
	for stage in ["done", "declined", "warned", "promised"]:
		if s.flags.has("party." + stage + "." + rid):
			return stage
	return "offered"


static func leaving_reason(s: WorldState, rid: String) -> String:
	for reason in LEAVES:
		if s.flags.has("party.left." + rid + "." + reason):
			return reason
	return ""


## An offer can remain open while the party travels elsewhere. Only
## promise a deadline if the destination is still within two legs.
static func within_reach(travel, origin: String, destination: String) -> bool:
	if origin == destination:
		return false
	for route in travel.routes_from(origin):
		var via: String = travel.other_end(route, origin)
		if via == destination:
			return true
		for second in travel.routes_from(via):
			if travel.other_end(second, via) == destination:
				return true
	return false


static func answer(s: WorldState, executor: EffectExecutor, roster: Roster, travel, rid: String, accept: bool) -> bool:
	var pair := errand(roster.record(rid))
	if pair.is_empty() or not roster.has(s, rid) or not Stay.blocked_reason(s).is_empty() \
			or status(s, rid) != "offered" or s.city == pair[0]:
		return false
	if accept and not within_reach(travel, s.city, pair[0]):
		return false
	var effects := [_mark("party." + ("promised." if accept else "declined.") + rid)]
	if accept:
		effects.append({"op":"reveal_city", "value":pair[0], "reason":"companion-request"})
		for route in travel.routes_from(s.city):
			if travel.other_end(route, s.city) == pair[0] and not travel.is_route_known(route, s):
				effects.append({"op":"reveal_route", "value":route.id, "origin":s.city, "reason":"companion-directions"})
				break
	return executor.execute(s, effects).rejected.is_empty()


## Called only for a completed leg. A second callback for the same leg
## must not count as two broken promises. No state is stored for lone trips.
static func arrive(s: WorldState, executor: EffectExecutor, roster: Roster) -> Array:
	var notices := []
	if s.retainers.is_empty() or not s.active_journey.is_empty() or s.journey_legs.is_empty():
		return notices
	var leg := s.journey_legs.back() as Dictionary
	if leg.get("to") != s.city:
		return notices
	var stamp := "party.arrival." + str(s.journey_legs.size())
	if s.flags.has(stamp):
		return notices
	var effects := [_mark(stamp)]
	var departures := {}
	for entry in roster.departures(s):
		departures[entry.id] = str(entry.reason).trim_prefix("leave.")
	for member in s.retainers:
		if not member.get("present", true):
			continue
		var rid: String = member.id
		var pair := errand(roster.record(rid))
		var stage := status(s, rid)
		if not pair.is_empty() and stage in ["promised", "warned"]:
			if s.city == pair[0]:
				effects.append_array([
					_mark("party.done." + rid),
					{"op":"retainer_mood", "id":rid, "value":4, "reason":"promise-kept"},
					{"op":"reveal_birth", "id":rid, "value":1, "reason":"companion-confidence"},
					{"op":"reputation", "scope":"city", "id":s.city, "value":1, "reason":"local-introduction"},
				])
				notices.append({"id":rid, "kind":"done"})
			elif stage == "warned":
				departures[rid] = "broken"
			elif not departures.has(rid):
				effects.append(_mark("party.warned." + rid))
				notices.append({"id":rid, "kind":"warned"})
		if departures.has(rid):
			var reason := str(departures[rid])
			effects.append_array([_mark("party.out." + rid), _mark("party.left." + rid + "." + reason),
				{"op":"dismiss", "value":rid, "reason":"companion-" + reason}])
			notices.append({"id":rid, "kind":reason})
	# Excess cargo stays in town. Travel.availability already requires
	# finding another carrier or reducing the load before the next trip.
	executor.execute(s, effects)
	return notices
