extends RefCounted

## Stable directed adjacency. Only an explicit enquiry may use the complete
## graph to find the next missing link. Quotes always use the known graph.
static func graph(travel: Travel, state: WorldState, known := true) -> Dictionary:
	var edges := {}
	for road in travel.db.get_table("routes"):
		if known and not travel.is_route_known(road, state):
			continue
		for city in [road.from, road.to]:
			if travel.other_end(road, city).is_empty():
				continue
			if not edges.has(city):
				edges[city] = []
			edges[city].append(road)
	for city in edges:
		edges[city].sort_custom(func(a, b): return a.id < b.id)
	return edges


static func shortest(travel: Travel, edges: Dictionary, origin: String, dest: String,
		allow := Callable()) -> Array:
	var queue := [origin]
	var paths := {origin:[]}
	var i := 0
	while i < queue.size():
		var city: String = queue[i]
		i += 1
		for road in edges.get(city, []):
			var stop := travel.other_end(road, city)
			if paths.has(stop) or (allow.is_valid() and not allow.call(city, road)):
				continue
			paths[stop] = paths[city] + [road]
			if stop == dest:
				return paths[stop]
			queue.append(stop)
	return []


static func directions(travel: Travel, state: WorldState, dest: String) -> Dictionary:
	if not CityLife.blocked_reason(state).is_empty() or dest.is_empty() or dest == state.city:
		return {}
	var all := graph(travel, state, false)
	var path := shortest(travel, all, state.city, dest)
	if path.is_empty():
		return {}
	path = _corridor(travel, state, all, dest, path)
	var city := state.city
	for road in path:
		var stop := travel.other_end(road, city)
		if not travel.is_route_known(road, state):
			return {"road":road.id,"from":city,"to":stop}
		city = stop
	return {}


static func ask(travel: Travel, state: WorldState, dest: String) -> bool:
	var link := directions(travel, state, dest)
	if link.is_empty():
		return false
	travel.executor.execute(state, [
		{"op":"reveal_city","value":link.from,"reason":"directions"},
		{"op":"reveal_route","value":link.road,"origin":link.from,"reason":"directions"},
		{"op":"reveal_city","value":link.to,"reason":"directions"}])
	return true


static func _less(a: Dictionary, b: Dictionary) -> bool:
	for key in ["hops","days","cost"]:
		if a[key] != b[key]:
			return a[key] < b[key]
	return a.key < b.key


## Compute lower bounds on the *known* directed network. The three minima
## need not be attainable on the same itinerary. They can rule out a detour
## but never authorise a ticket. Skip paths that return to the origin.
static func _least_fare(travel: Travel, road: Dictionary, mode: String) -> int:
	# A bound must remain optimistic even if a later low tide saves a porter fee.
	if road.id == Travel.FirstFour.CROSSING and mode == "riverboat":
		return 0 # The actual quote checks direction and the unspent tally.
	return travel.total_cost(road,mode) - (Travel.Wayside.PORTER_FEE if road.id == Travel.Wayside.FERRY and mode == "ship" else 0)


static func _bounds(travel: Travel, edges: Dictionary, origin: String, dest: String, state: WorldState = null) -> Dictionary:
	var reverse := {}
	var prices := {}
	for city in edges:
		for road in edges[city]:
			var stop := travel.other_end(road, city)
			if stop == origin or road.modes.is_empty():
				continue
			if not prices.has(road.id):
				var fare := 1 << 60
				var days := 1 << 60
				for mode in road.modes:
					fare = mini(fare, _least_fare(travel,road,mode))
					days = mini(days, travel.total_days(road, mode))
				prices[road.id] = {"cost":fare,"days":days}
			if not reverse.has(stop):
				reverse[stop] = []
			reverse[stop].append({"city":city,"price":prices[road.id]})
	var result := {dest:{"cost":0,"days":0,"hops":0}}
	var queue := [dest]
	var queued := {dest:true}
	while not queue.is_empty():
		var stop: String = queue.pop_front()
		queued.erase(stop)
		for edge in reverse.get(stop, []):
			var city: String = edge.city
			var credit := Travel.Craft.CREDIT if state != null and state.flags.has("craft.ticket."+city) else 0
			var fare: int = result[stop].cost + maxi(0, edge.price.cost-credit)
			var days: int = result[stop].days + edge.price.days
			var hops: int = result[stop].hops + 1
			if result.has(city):
				var old: Dictionary = result[city]
				if old.cost <= fare and old.days <= days and old.hops <= hops:
					continue
				fare = mini(fare, old.cost)
				days = mini(days, old.days)
				hops = mini(hops, old.hops)
			result[city] = {"cost":fare,"days":days,"hops":hops}
			if not queued.has(city):
				queue.append(city)
				queued[city] = true
	return result


## Breadth-first expansion visits shorter paths first. An earlier arrival
## can wait for a sailing, but must not discard a cheaper, slower ticket.
static func _keep(frontier: Array, candidate: Dictionary) -> bool:
	for old in frontier:
		if old.days <= candidate.days and old.cost <= candidate.cost:
			return false
	for i in range(frontier.size() - 1, -1, -1):
		var old: Dictionary = frontier[i]
		if candidate.hops <= old.hops and candidate.days <= old.days and candidate.cost <= old.cost:
			old.discarded = true
			frontier.remove_at(i)
	frontier.append(candidate)
	return true


static func offers(travel: Travel, state: WorldState, dest: String, edges: Dictionary,
		compare_stops := false) -> Array:
	if dest.is_empty() or state.city == dest or not CityLife.blocked_reason(state).is_empty():
		return []
	# An empty purse usually rules out every first ticket. Check local
	# fares before pricing the world, including any genuinely free road.
	var affordable := false
	for road in edges.get(state.city, []):
		for mode in road.modes:
			if Travel.Craft.credit(state) or _least_fare(travel,road,mode) <= state.coins:
				affordable = true
				break
		if affordable:
			break
	if not affordable:
		return []
	if not compare_stops:
		# A direct, open leg is already the fewest possible. No graph-wide
		# estimate is needed for the common city / road guide refresh.
		var direct_edges := []
		for road in edges.get(state.city, []):
			if travel.other_end(road, state.city) == dest:
				direct_edges.append(road)
		if not direct_edges.is_empty():
			var single := _search(travel, state, dest, {state.city:direct_edges},
				{dest:{"cost":0,"days":0,"hops":0}}, false, 1)
			if not single.is_empty():
				return single
	var bounds := _bounds(travel, edges, state.city, dest, state)
	if not bounds.has(state.city) or bounds[state.city].cost > state.coins:
		return []
	# Search the shortest directed corridor first. Restart on the whole
	# graph only for alternatives or when every short passage is blocked.
	var direct := _search(travel, state, dest, edges, bounds, false, bounds[state.city].hops)
	if not compare_stops and not direct.is_empty():
		return direct
	return _search(travel, state, dest, edges, bounds, compare_stops, edges.size(), direct)


static func _search(travel: Travel, state: WorldState, dest: String, edges: Dictionary,
		bounds: Dictionary, compare_stops: bool, limit: int, baseline: Array = [],
		allow_first_wait := false) -> Array:
	var queue := [{"city":state.city,"hops":0,"days":0,"cost":0,"key":"","legs":[],"cities":[state.city]}]
	var frontier := {}
	var results := []
	var fastest := 1 << 60
	var cheapest := 1 << 60
	for plan in baseline:
		fastest = mini(fastest, plan.days)
		cheapest = mini(cheapest, plan.cost)
	var shortest_hops := limit if baseline.is_empty() else int(baseline[0].hops)
	var i := 0
	var preview := state.duplicate_state()
	while i < queue.size():
		var current: Dictionary = queue[i]
		i += 1
		if current.get("discarded", false):
			continue
		if not compare_stops and not results.is_empty() and current.hops >= results[0].hops:
			break
		travel.executor.project_stop(preview, current.city, state.coins - current.cost, state.jdn + current.days)
		var month := WorldClock.new(preview.jdn).month()
		for road in edges.get(current.city, []):
			var stop := travel.other_end(road, current.city)
			if stop in current.cities or not bounds.has(stop):
				continue
			var rest: Dictionary = bounds[stop]
			if rest.cost > preview.coins:
				continue
			# Keep one-change comparisons for direct destinations, as
			# well as any longer journey that could save money or time.
			var hops: int = current.hops + 1 + rest.hops
			if not compare_stops and hops > shortest_hops:
				continue
			var detour := hops > maxi(2, shortest_hops)
			if detour and current.days + rest.days >= fastest and current.cost + rest.cost >= cheapest:
				continue
			var first: String = stop if current.hops == 0 else current.stop
			var bucket := stop + ("/" + first if stop == dest and compare_stops else "")
			if not frontier.has(bucket):
				frontier[bucket] = []
			for mode in road.modes:
				if detour \
						and current.days + travel.total_days(road, mode) + rest.days >= fastest \
						and not Travel.Craft.credit(preview) and current.cost + _least_fare(travel,road,mode) + rest.cost >= cheapest:
					continue
				var q := travel.availability(road, preview, month, mode)
				var wait := 0
				if preview.coins < q.cost + rest.cost:
					continue
				if not q.ok:
					if (current.hops == 0 and not allow_first_wait) or q.reasons.size() != 1 or not "travel.closed_season" in q.reasons:
						continue
					wait = travel.preparation_days(road, preview)
					if wait <= 0:
						continue
					travel.executor.project_stop(preview, current.city, preview.coins, preview.jdn + wait)
					q = travel.availability(road, preview, WorldClock.new(preview.jdn).month(), mode)
					travel.executor.project_stop(preview, current.city, preview.coins, preview.jdn - wait)
					if not q.ok:
						continue
				var row := {"city":stop,"stop":first,"hops":current.hops+1,
					"days":current.days+q.days+wait,"cost":current.cost+q.cost}
				if not _keep(frontier[bucket], row):
					continue
				row.key = current.key+"/"+road.id+":"+mode
				row.cities = current.cities+[stop]
				row.legs = current.legs+[{"route":road,"mode":mode,"quote":q,"wait":wait}]
				if stop == dest:
					results.append(row)
					shortest_hops = mini(shortest_hops, row.hops)
					fastest = mini(fastest, row.days)
					cheapest = mini(cheapest, row.cost)
				else:
					queue.append(row)
	var kept := results.filter(func(row): return not row.get("discarded", false))
	kept.sort_custom(_less)
	return kept


## Distinguish a passage whose fare or season can be remedied from a hard
## gate. This filter is only for finding an alternate corridor. Tickets and
## dates are always obtained from availability on the selected leg.
static func _passage(travel: Travel, road: Dictionary, preview: WorldState, month: int,
		allow_unloading: bool, blockers: Array = []) -> bool:
	for mode in road.modes:
		var quote := travel.availability(road, preview, month, mode)
		var possible := true
		for reason in quote.reasons:
			if reason in ["travel.unknown_route", "travel.closed_season"] or reason.begins_with("travel.cannot_afford:"):
				continue
			if allow_unloading and reason.begins_with("travel.cargo_over:"):
				continue
			if allow_unloading and reason not in blockers:
				blockers.append(reason)
			possible = false
			break
		if possible:
			return true
	return false


## Do not send someone to a dead end just because the first leg works.
## Only re-search when the fewest-leg path has an actual obstruction.
static func _corridor(travel: Travel, state: WorldState, edges: Dictionary, dest: String,
		path: Array, blockers: Array = []) -> Array:
	var preview := state.duplicate_state()
	var month := WorldClock.new(state.jdn).month()
	for allow_unloading in [false, true]:
		var city := state.city
		var clear := true
		for road in path:
			travel.executor.project_stop(preview, city, state.coins, state.jdn)
			if not _passage(travel, road, preview, month, allow_unloading, blockers):
				clear = false
				break
			blockers.clear()
			city = travel.other_end(road, city)
		if clear:
			return path
		var allow := func(origin: String, road: Dictionary) -> bool:
			travel.executor.project_stop(preview, origin, state.coins, state.jdn)
			return _passage(travel, road, preview, month, allow_unloading)
		var alternative := shortest(travel, edges, state.city, dest, allow)
		if not alternative.is_empty():
			return alternative
	return []


static func toward(travel: Travel, state: WorldState, dest: String) -> Dictionary:
	if not CityLife.blocked_reason(state).is_empty():
		return {"kind":"resume","entry":"resume","target":dest,"reasons":[CityLife.blocked_reason(state)]}
	if dest.is_empty() or dest == state.city:
		return {"kind":"blocked","target":dest,"entry":"bag","reasons":["ui.track.unreachable"]}
	var edges := graph(travel, state)
	var path := shortest(travel, edges, state.city, dest)
	var plans := []
	var blockers := []
	if not path.is_empty():
		plans = offers(travel, state, dest, edges)
		if plans.is_empty():
			path = _corridor(travel, state, edges, dest, path, blockers)
	if path.is_empty():
		if directions(travel, state, dest).is_empty():
			if blockers.is_empty():
				blockers.append("ui.track.unreachable")
			return {"kind":"blocked","target":dest,"entry":"bag","reasons":blockers}
		return {"kind":"ask","entry":"ask","target":dest,"reasons":["travel.unknown_route"]}
	var road: Dictionary = path[0]
	var mode := ""
	var q := {}
	# Ticket offers must depart now. The guide may also wait here, just as
	# it can at a transfer. Otherwise two closed ports can recommend each
	# other indefinitely. Prefer an open trip on a tie and keep all tickets.
	var wait_here := false
	if not plans.is_empty() and plans[0].hops > path.size():
		var month := WorldClock.new(state.jdn).month()
		if path.size() == 1:
			# A direct passage can combine earning the fare and waiting.
			wait_here = Travel.next_open_month(road, month) > 0 and travel.preparation_days(road, state) > 0
		if not wait_here and edges[state.city].any(func(r): return Travel.next_open_month(r, month) > 0):
			var bounds := _bounds(travel, edges, state.city, dest, state)
			var shorter := _search(travel, state, dest, edges, bounds, false, plans[0].hops - 1, [], true)
			if not shorter.is_empty():
				road = shorter[0].legs[0].route
				wait_here = true
	if not plans.is_empty() and not wait_here:
		var leg: Dictionary = plans[0].legs[0]
		road = leg.route
		mode = leg.mode
		q = leg.quote
	else:
		# The complete journey may be unaffordable. Promise only this leg.
		var best_rank := 4
		var best_excess := 0
		for transport in road.modes:
			var quote := travel.availability(road, state, WorldClock.new(state.jdn).month(), transport)
			var rank := 0 if quote.ok else 1
			for reason in quote.reasons:
				if reason.begins_with("travel.cargo_over"):
					rank = maxi(rank, 2)
				elif reason != "travel.closed_season" and not reason.begins_with("travel.cannot_afford"):
					rank = 3
			# If no transport fits, suggest the least unloading that makes
			# a passage possible. Walking can be cheap but needlessly costly
			# in goods sold compared with joining a caravan.
			var excess := maxi(0, quote.cargo_used - quote.cargo_capacity)
			if rank < best_rank or (rank == best_rank and (excess < best_excess \
					or (excess == best_excess and quote.cost < q.cost))):
				q = quote
				mode = transport
				best_rank = rank
				best_excess = excess
	var work := travel.preparation_days(road, state)
	var entry := "roads"
	if work > 0:
		entry = "work"
	elif not q.ok:
		if q.cargo_used <= q.cargo_capacity:
			return {"kind":"blocked","target":dest,"entry":"bag","reasons":q.reasons}
		entry = "market"
	return {"kind":"depart" if q.ok else "prepare","entry":entry,"target":dest,
		"route":road.id,"mode":mode,"destination":q.destination,"reasons":q.reasons,
		"gap":maxi(0, q.cost-state.coins),"work":CityLife.day_quote(state, work),
		"opens":Travel.next_open_month(road, WorldClock.new(state.jdn).month()),"options":plans}
