class_name JourneyGuide
extends RefCounted

const VoyageLog = preload("res://core/world/voyage_log.gd")

## A meeting belongs to the city where it happened. Older saves already
## identify local stories and the settlement where a favour was exchanged.
static func goal_for(state: WorldState, db: ContentDb) -> Dictionary:
	var archetype := db.get_record(String(state.character.get("archetype_id", "")))
	var goal: Variant = state.character.get("goal")
	return goal if goal is Dictionary and not goal.is_empty() else archetype.get("goal", {})


static func achieved(state: WorldState, goal: Dictionary) -> bool:
	var target := String(goal.get("target", ""))
	if target.is_empty():
		return false
	if goal.get("type") != "network":
		return target in state.visited
	var first := "ev-thread-" + target
	if state.once_fired.get(first, false) or state.once_fired.get(first + "-return", false) \
			or state.flags.get("fl-local-" + target, false) or state.flags.get("recruited." + target, false):
		return true
	if state.flags.get("trade.network", false):
		var role := String(state.character.get("archetype_id", ""))
		for stage in ["cash", "share"]:
			if state.once_fired.get("ev-trade:%s:%s:%s" % [role, stage, target], false):
				return true
	return false


## A small, optional objective derived from the world the player has already
## changed. It needs no separate quest state, so loading a save cannot leave a
## stale instruction on screen.
static func next_step(state: WorldState, city: Dictionary, db: ContentDb,
		conditions: ConditionEvaluator, travel: Travel, ctx: Dictionary,
		month: int) -> Dictionary:
	var active := VoyageLog.entries(state, db)
	for scene in active:
		if conditions.evaluate(scene.when, state, ctx):
			return {"kind": "explore", "site": scene.id}
	# An unfinished meeting here should not be buried by a road recommendation.
	var goal := goal_for(state, db)
	if goal.get("type") == "network" and goal.get("target") == state.city and not achieved(state, goal):
		var meeting := "ev-thread-" + state.city
		if meeting in city.get("sites", []) and conditions.evaluate(db.get_record(meeting).get("when", {}), state, ctx):
			return {"kind": "explore", "site": meeting}
	if not active.is_empty():
		var prepare := ""
		for route in travel.routes_from(state.city):
			var to := travel.other_end(route, state.city)
			if not travel.is_route_known(route, state):
				continue
			for scene in active:
				if to not in scene.when.cities:
					continue
				prepare = to
				for mode in route.modes:
					if travel.availability(route, state, month, String(mode)).get("ok", false):
						return {"kind": "depart", "destination": to}
		if not prepare.is_empty():
			return {"kind": "prepare", "destination": prepare}

	var sites: Array = (city.get("sites", []) as Array).duplicate()
	if city.has("mentorEvent"):
		sites.append(city["mentorEvent"])
	var explored_here := false
	var first_site := ""
	for site_id in sites:
		var event := db.get_record(String(site_id))
		if event.is_empty():
			continue
		var id := String(event.get("id", ""))
		if bool(state.once_fired.get(id, false)):
			explored_here = true
		elif first_site.is_empty() and conditions.evaluate(event.get("when", {}), state, ctx):
			first_site = id
	if not explored_here and not first_site.is_empty():
		return {"kind": "explore", "site": first_site}

	var goal_distances := _goal_distances(db, state)
	var current_distance := int(goal_distances.get(state.city, 9999))
	var best_ready := ""
	var best_ready_score := 1000000
	var best_prepare := ""
	var best_prepare_score := 1000000
	for route in travel.routes_from(state.city):
		if not travel.is_route_known(route, state):
			continue
		var dest := travel.other_end(route, state.city)
		if dest.is_empty():
			continue
		var visited := dest in state.visited
		var distance := int(goal_distances.get(dest, 9999))
		# A return trip is useful when it moves the traveler toward their goal.
		# Otherwise prefer a fresh place over retracing the same road.
		if visited and (distance >= current_distance or distance == 9999):
			continue
		var score := distance * 2 + (1 if visited else 0)
		if score < best_prepare_score:
			best_prepare_score = score
			best_prepare = dest
		for mode in route.get("modes", []):
			if travel.availability(route, state, month, String(mode)).get("ok", false):
				if score < best_ready_score:
					best_ready_score = score
					best_ready = dest
				break
	if not best_ready.is_empty():
		if current_distance < 9999 and best_ready_score >= current_distance * 2 \
				and best_prepare_score <= current_distance * 2 and best_prepare_score < best_ready_score:
			return {"kind": "prepare", "destination": best_prepare}
		return {"kind": "depart", "destination": best_ready}
	if not best_prepare.is_empty():
		return {"kind": "prepare", "destination": best_prepare}
	return {"kind": "explore_more"}


static func _goal_distances(db: ContentDb, state: WorldState) -> Dictionary:
	var goal := goal_for(state, db)
	var target := String(goal.get("target", ""))
	if target.is_empty() or achieved(state, goal):
		return {}
	var predecessors := {}
	for route in db.get_table("routes"):
		var origin := String(route.get("from", ""))
		var dest := String(route.get("to", ""))
		if not predecessors.has(dest):
			predecessors[dest] = []
		(predecessors[dest] as Array).append(origin)
		if bool(route.get("reverse", false)):
			if not predecessors.has(origin):
				predecessors[origin] = []
			(predecessors[origin] as Array).append(dest)
	var distances := {target: 0}
	var pending: Array[String] = [target]
	var index := 0
	while index < pending.size():
		var city := pending[index]
		index += 1
		for previous in predecessors.get(city, []):
			var previous_id := String(previous)
			if distances.has(previous_id):
				continue
			distances[previous_id] = int(distances[city]) + 1
			pending.append(previous_id)
	return distances
